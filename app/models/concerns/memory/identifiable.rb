# The identifiers that tell two people or two companies with the same name apart: email
# addresses, a company's domain and profile URLs, found in aliases and page text. Who reported a
# fact is not an identifier of its subject, so `[Source: ...]` notes and `([source](url))` links
# are left out.
#
# The role mailbox and free mail lists come from GBrain (MIT, github.com/garrytan/gbrain,
# src/core/entities/duplicates.ts).
module Memory::Identifiable
  extend ActiveSupport::Concern

  # Kinds merged only on a shared identifier, never on a name alone.
  IDENTIFIED_KINDS = %w[ person company ].freeze
  EMAIL = /\b[a-z0-9._%+-]+@[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,}\b/i
  PROFILE_URL = %r{
    \bhttps?://(?:www\.)?
    (linkedin\.com/(?:in|company)/[^/\s?#()\[\]]+ | github\.com/[^/\s?#()\[\]]+ |
     (?:x|twitter)\.com/[^/\s?#()\[\]]+)
  }xi
  DOMAIN_ALIAS = %r{\A(?:https?://)?(?:www\.)?([a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z]{2,})/?\z}i
  SOURCES = Regexp.union(/\[Source:[^\]\n]+\]/i, %r{\(\[[^\]\n]*\]\(https?://[^\s)]+\)\)}i)
  # A person page names their employer's page and a company page its people's: neither identifies.
  OTHER_KIND_PROFILE = {
    "person" => %r{\Alinkedin\.com/company/},
    "company" => %r{\Alinkedin\.com/in/}
  }.freeze
  # Shared inboxes say nothing about which person a page is about.
  ROLE_MAILBOXES = %w[
    team
    support
    info
    hello
    contact
    office
    admin
    sales
    help
    hr
    billing
    accounts
    family
    home
    household
    reception
    frontdesk
    enquiries
    inquiries
    press
    jobs
    careers
    ops
    noreply
    mail
  ].to_set.freeze
  # Anyone can have an address here, so it never identifies a company.
  FREE_MAIL_DOMAINS = %w[
    gmail.com
    googlemail.com
    outlook.com
    hotmail.com
    live.com
    msn.com
    yahoo.com
    ymail.com
    icloud.com
    me.com
    mac.com
    aol.com
    proton.me
    protonmail.com
    gmx.com
    gmx.de
    web.de
    mail.com
    yandex.com
    yandex.ru
    qq.com
    163.com
    126.com
    zoho.com
    fastmail.com
    hey.com
  ].to_set.freeze

  # Typed identifiers such as "email:jane@acme.example"; empty for kinds merged without them.
  def identifiers
    return Set.new if IDENTIFIED_KINDS.exclude?(kind)

    text = [ *aliases, content.gsub(SOURCES, "") ].join("\n")
    emails = text.scan(EMAIL).map(&:downcase).uniq
    profiles = text.scan(PROFILE_URL).flatten.map(&:downcase)
      .grep_v(OTHER_KIND_PROFILE.fetch(kind)).map { |url| "profile:#{url}" }

    (profiles + (company? ? company_domains(emails) : person_emails(emails))).to_set
  end

  # People and companies merge only when they share an identifier; other kinds need none.
  def mergeable_with?(other)
    IDENTIFIED_KINDS.exclude?(kind) || identifiers.intersect?(other.identifiers)
  end

  private
  def person_emails(emails)
    emails.reject { |email| ROLE_MAILBOXES.include?(email.split("@").first) }
      .map { |email| "email:#{email}" }
  end

  # Colleagues share a company's domain, so domains identify companies, never people.
  def company_domains(emails)
    domains = aliases.filter_map { |name| name[DOMAIN_ALIAS, 1] }.map(&:downcase) +
      emails.map { |email| email.split("@").last }
    domains.uniq.reject { |domain| FREE_MAIL_DOMAINS.include?(domain) }
      .map { |domain| "domain:#{domain}" }
  end
end
