class Accounts::Settings::AssistantsController < ApplicationController
  include SettingsPage

  def show
    render_settings "assistants", helpers.setup_props(Current.account).merge(
      connections: connection_props,
      accounts: memberships.map { |membership|
        { id: membership.account_id, name: membership.account.name }
      }
    )
  end

  private
  def memberships
    @memberships ||= Current.user.memberships.alphabetically.to_a
  end

  def connection_props
    connections = Current.user.connections
    choices = Current.user.account_choices.pluck(:application_id, :account_ids).to_h
    names = Account.where(id: connections.flat_map(&:account_ids).compact).pluck(:id, :name).to_h
    connections.map do |connection|
      person_wide = connection.account_ids.include?(nil)
      chosen = choices[connection.application.id]
      {
        id: connection.application.id,
        name: connection.application.name,
        reach: person_wide ? person_wide_reach(chosen) : bound_reach(connection.account_ids, names),
        chosen_account_ids: (chosen_account_ids(chosen) if person_wide),
        last_used: last_used(connection.last_used_at),
        update_path: (if person_wide
                        account_settings_connection_path(Current.account,
                          connection.application
                        )
                      end),
        revoke_path: account_settings_connection_path(Current.account, connection.application)
      }
    end
  end

  # A connection made at the person-wide MCP URL reaches every account they belong to, unless
  # they chose some.
  def person_wide_reach(chosen)
    chosen ? chosen_memberships(chosen).map { it.account.name }.to_sentence : "All your accounts"
  end

  def chosen_account_ids(chosen)
    (chosen ? chosen_memberships(chosen) : memberships).map(&:account_id)
  end

  def chosen_memberships(chosen)
    memberships.select { |membership| membership.account_id.in?(chosen) }
  end

  def bound_reach(account_ids, names)
    account_ids.map { |account_id| names.fetch(account_id, "A deleted account") }.to_sentence
  end

  def last_used(time)
    time ? "Used #{helpers.time_ago_in_words(time)} ago" : "Not used yet"
  end
end
