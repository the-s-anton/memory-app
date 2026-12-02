# The accounts a person chose for an assistant connected at the person-wide MCP URL. Without
# one, the assistant reaches every account they belong to, including ones they join later.
class OAuth::AccountChoice < ApplicationRecord
  belongs_to :user
  belongs_to :application
end
