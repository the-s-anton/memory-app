class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # An absolute http or https address that URI can parse, for links people and assistants give.
  WEB_LINK = /\A#{URI::DEFAULT_PARSER.make_regexp(%w[ http https ])}\z/
end
