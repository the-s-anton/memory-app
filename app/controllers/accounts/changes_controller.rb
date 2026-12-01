class Accounts::ChangesController < ApplicationController
  include AccountScoped

  def index
    @status = params[:status].presence_in(Memory::Change.statuses.keys)
    @origin = params[:origin].presence_in(Memory::Change.origins.keys)
    @page = [ params[:page].to_i, 1 ].max

    changes = Current.account.memory_changes
    changes = changes.where(status: @status) if @status
    changes = changes.where(origin: @origin) if @origin
    @changes = changes.page(@page).includes(:memory, :version).to_a
    @older = changes.page(@page + 1).exists?
  end
end
