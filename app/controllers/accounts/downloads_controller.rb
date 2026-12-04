class Accounts::DownloadsController < ApplicationController
  include AccountScoped

  # Each export is built whole in memory (Account::Exportable), so a person gets a few at a time.
  LIMIT = 5

  rate_limit to: LIMIT, within: 10.minutes, by: -> { Current.user.id }

  def show
    send_data Current.account.export_zip, type: Mime[:zip],
      filename: "#{Current.account.name.parameterize}-memories-#{Date.current.iso8601}.zip"
  end
end
