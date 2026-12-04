# The account's page-refresh signals (Account#refresh_open_pages), for its current members only:
# a signed stream name alone would keep working for someone removed from the account.
class Accounts::MemoryStreamChannel < Turbo::StreamsChannel
  def subscribed
    if (membership = current_user.memberships.find_by(account_id: params[:account_id]))
      stream_from self.class.verified_stream_name(
        self.class.signed_stream_name([ membership.account, :memory ])
      )
    else
      reject
    end
  end
end
