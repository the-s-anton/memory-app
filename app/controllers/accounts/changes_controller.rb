class Accounts::ChangesController < ApplicationController
  include AccountScoped

  PAGE_SIZE = 50

  def index
    @status = params[:status].presence_in(Memory::Change.statuses.keys)
    @origin = params[:origin].presence_in(Memory::Change.origins.keys)

    changes = Current.account.memory_changes.newest_first.includes(:memory, :version)
    changes = changes.where(status: @status) if @status
    changes = changes.where(origin: @origin) if @origin
    # Unfiltered, the account's counter cache saves counting every change.
    count = Current.account.memory_changes_count unless @status || @origin
    @pagy, @changes = pagy(changes, limit: PAGE_SIZE, count:)
  end
end
