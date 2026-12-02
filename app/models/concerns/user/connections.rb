# The assistants a person has connected over OAuth: one per client with a token that still works
# (an unexpired access token, or a refresh token), and a way to cut one off.
module User::Connections
  Connection = Data.define(:application, :account_ids, :last_used_at)

  def connections
    pairs = live_tokens.distinct.pluck(:application_id, :account_id)
    last_used = tokens.group(:application_id).maximum(:last_used_at)
    applications = OAuth::Application.where(id: pairs.map(&:first)).order(:name).to_a
    applications.map do |application|
      account_ids = pairs.select do |application_id, _|
        application_id == application.id
      end.map(&:last)
      Connection.new(application:, account_ids:, last_used_at: last_used[application.id])
    end
  end

  def connected_applications
    OAuth::Application.where(id: live_tokens.select(:application_id))
  end

  # Revokes every token and grant the client holds for this person, so its next call fails.
  def disconnect(application)
    Doorkeeper::AccessToken.revoke_all_for(application.id, self)
    Doorkeeper::AccessGrant.revoke_all_for(application.id, self)
  end

  private
  def tokens
    Doorkeeper::AccessToken.where(resource_owner_id: id)
  end

  def live_tokens
    tokens.where(revoked_at: nil).where("refresh_token IS NOT NULL OR expires_in IS NULL OR " \
      "created_at + expires_in * interval '1 second' > ?", Time.current
    )
  end
end
