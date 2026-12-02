require "rubygems/package"

# The skills library without GitHub: library rows made in place, and repositories served as
# synthetic archives at the network boundary.
module SkillLibraryTestHelper
  APACHE_LICENSE = "                                 Apache License\n" \
    "                           Version 2.0, January 2004\n"

  def create_library_skill(
    name,
    category: "coding",
    description: "Does #{name}.",
    body: "1. Check memory first.\n2. Do #{name}."
  )
    LibrarySkill.create!(name:, description:, category:, body:, source: "test",
      license: "Apache-2.0", upstream_url: "https://github.com/example/skills/#{name}",
      upstream_commit: "c0ffee"
    )
  end

  # Serves `files` (path => text) as the repository's newest commit.
  def stub_skill_repository(repository, commit, files)
    stub_request(:get, refs_url(repository))
      .to_return(body: "001e# service=git-upload-pack\n0000015a#{commit} HEAD\0multi_ack\n")
    stub_request(:get, "#{LibrarySkill::Source::ARCHIVE_URL}/#{repository}/tar.gz/#{commit}")
      .to_return(body: tarball("#{repository.split("/").last}-#{commit}", files))
  end

  def skill_markdown(name, description, body)
    "---\nname: #{name}\ndescription: #{description}\n---\n\n#{body}\n"
  end

  def refs_url(repository)
    "#{LibrarySkill::Source::WEB_URL}/#{repository}.git/info/refs?service=git-upload-pack"
  end

  private
  def tarball(root, files)
    tar = StringIO.new
    Gem::Package::TarWriter.new(tar) do |writer|
      files.each do |path, text|
        writer.add_file_simple("#{root}/#{path}", 0o644, text.bytesize) { |io| io.write(text) }
      end
    end
    gzipped = StringIO.new
    gzip = Zlib::GzipWriter.new(gzipped)
    gzip.write(tar.string)
    gzip.close
    gzipped.string
  end
end

ActiveSupport.on_load(:active_support_test_case) do
  include SkillLibraryTestHelper
end
