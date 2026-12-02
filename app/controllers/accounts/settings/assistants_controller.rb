class Accounts::Settings::AssistantsController < ApplicationController
  include SettingsPage

  def show
    render_settings "assistants", helpers.setup_props(Current.account).merge(
      connections: connection_props
    )
  end

  private
  def connection_props
    connections = Current.user.connections
    names = Account.where(id: connections.flat_map(&:account_ids).compact).pluck(:id, :name).to_h
    connections.map do |connection|
      {
        id: connection.application.id,
        name: connection.application.name,
        reach: reach(connection.account_ids, names),
        last_used: last_used(connection.last_used_at),
        revoke_path: account_settings_connection_path(Current.account, connection.application)
      }
    end
  end

  # A connection made at the person-wide MCP URL reaches every account they belong to.
  def reach(account_ids, names)
    if account_ids.include?(nil)
      "All your accounts"
    else
      account_ids.map { |account_id| names.fetch(account_id, "A deleted account") }.to_sentence
    end
  end

  def last_used(time)
    time ? "Used #{helpers.time_ago_in_words(time)} ago" : "Not used yet"
  end
end
