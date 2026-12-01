class Accounts::DownloadsController < ApplicationController
  include AccountScoped

  def show
    send_data Current.account.memories_zip, type: Mime[:zip],
      filename: "#{Current.account.name.parameterize}-memories-#{Date.current.iso8601}.zip"
  end
end
