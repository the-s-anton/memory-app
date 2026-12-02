require "rubygems/package"

# One repository the skills library syncs from (config/skill_sources.yml). It reads the
# repository's newest commit, downloads that commit's archive once, and keeps each
# self-contained skill: a SKILL.md with only its licence beside it, under a licence that lets
# us redistribute it, in a folder that maps to a category.
class LibrarySkill::Source
  CONFIG = Rails.root.join("config/skill_sources.yml")
  WEB_URL = Rails.configuration.x.skill_source_hosts.fetch(:web)
  ARCHIVE_URL = Rails.configuration.x.skill_source_hosts.fetch(:archive)
  # Git's ref advertisement names the default branch's commit; unlike the REST API it has no
  # per-address rate limit.
  HEAD_REF = /(\h{40}) HEAD\b/
  SKILL_FILE = "SKILL.md"
  LICENSE_FILE = /\ALICEN[CS]E(\.\w+)?\z/i
  LICENSES = { "Apache-2.0" => /Apache License\s+Version 2\.0/, "MIT" => /\A\s*MIT License/ }.freeze
  # Larger files are neither skills nor licences and are never read.
  FILE_SIZE_LIMIT = 1.megabyte

  Failed = Class.new(StandardError)

  attr_reader :key, :repository, :pattern, :categories

  def self.all
    YAML.load_file(CONFIG).map { |attributes| new(**attributes.symbolize_keys) }
  end

  def initialize(key:, repository:, skills:, categories:)
    @key, @repository, @pattern, @categories = key, repository, skills, categories
  end

  # Idempotent: a commit already synced downloads nothing.
  def sync
    commit = latest_commit
    return if synced?(commit)

    files = archive(commit)
    names = skills_in(files, commit).filter_map { |attributes| save(attributes) }
    LibrarySkill.where(source: key).where.not(name: names).delete_all
  end

  private
  def synced?(commit)
    rows = LibrarySkill.where(source: key)
    rows.exists? && !rows.where.not(upstream_commit: commit).exists?
  end

  def latest_commit
    refs = get("#{WEB_URL}/#{repository}.git/info/refs?service=git-upload-pack")
    refs[HEAD_REF, 1] || raise(Failed, "#{repository} advertised no HEAD")
  end

  # The commit's files by path: the text of skills and licences, nil for every other file.
  def archive(commit)
    tarball = get("#{ARCHIVE_URL}/#{repository}/tar.gz/#{commit}")
    files = {}
    Gem::Package::TarReader.new(Zlib::GzipReader.new(StringIO.new(tarball))) do |tar|
      tar.each do |entry|
        next unless entry.file?

        path = entry.full_name.split("/", 2).last
        files[path] = (entry.read.force_encoding(Encoding::UTF_8) if readable?(path, entry.size))
      end
    end
    files
  end

  def readable?(path, size)
    name = File.basename(path)
    (name == SKILL_FILE || name.match?(LICENSE_FILE)) && size <= FILE_SIZE_LIMIT
  end

  def skills_in(files, commit)
    files.keys.filter_map do |path|
      directory = File.dirname(path)
      next unless File.basename(path) == SKILL_FILE &&
        File.fnmatch(pattern, directory, File::FNM_PATHNAME)

      skill_attributes(files, directory, commit)
    end
  end

  def skill_attributes(files, directory, commit)
    beside = files.keys.select { |path| path.start_with?("#{directory}/") }
    return unless beside.all? { |path| own_file?(path, directory) }

    license = license_for(files, beside)
    category = category_for(directory)
    markdown = files.fetch("#{directory}/#{SKILL_FILE}")
    frontmatter = Memory.frontmatter_of(markdown) || {}
    return unless license && category && frontmatter["description"].present?

    {
      name: Skill.normalize_value_for(:name,
        frontmatter["name"].presence || File.basename(directory)
      ),
      description: frontmatter["description"].to_s.squish,
      category: category,
      body: Memory.content_of(markdown).strip,
      license: license,
      upstream_url: "#{WEB_URL}/#{repository}/blob/#{commit}/#{directory}/#{SKILL_FILE}",
      upstream_commit: commit
    }
  end

  def own_file?(path, directory)
    name = path.delete_prefix("#{directory}/")
    name == SKILL_FILE || name.match?(LICENSE_FILE)
  end

  # The skill's own licence file, else the repository's.
  def license_for(files, beside)
    path = beside.find { |candidate| File.basename(candidate).match?(LICENSE_FILE) } ||
      files.keys.find { |candidate| !candidate.include?("/") && candidate.match?(LICENSE_FILE) }
    LICENSES.find { |_, text| files[path].to_s.match?(text) }&.first if path
  end

  def category_for(directory)
    segment = directory.split("/").find { |part| categories.key?(part) }
    categories[segment] || categories["default"]
  end

  # Saves a skill this source owns and returns its name; a name an earlier source holds stays
  # with it, and a skill too long for an account is left out.
  def save(attributes)
    skill = LibrarySkill.find_or_initialize_by(name: attributes[:name])
    return if skill.persisted? && skill.source != key

    previous_digest = skill.digest if skill.persisted?
    skill.assign_attributes(attributes.merge(source: key))
    return unless skill.valid?

    if skill.changed?
      skill.save!
      skill.update_copies(previous_digest) if previous_digest && previous_digest != skill.digest
    end
    skill.name
  end

  def get(url)
    response = Net::HTTP.get_response(URI(url), "User-Agent" => "skills-sync")
    raise Failed, "GET #{url} answered #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    response.body
  end
end
