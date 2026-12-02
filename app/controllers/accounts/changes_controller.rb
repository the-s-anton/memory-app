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
    pagy, changes = pagy(changes, limit: PAGE_SIZE, count:)

    render inertia: "accounts/activity", props: {
      changes: changes.map { |change| helpers.change_props(change) },
      pagination: helpers.pagination_props(pagy),
      status_filters: filters(:status, [ nil, *Memory::Change.statuses.keys ]) do |status|
        status ? MemoriesHelper::CHANGE_STATUS_LABELS.fetch(status) : "All"
      end,
      origin_filters: filters(:origin, [ nil, *Memory::Change::SUBMITTING_ORIGINS ]) do |origin|
        origin ? MemoriesHelper::CHANGE_ORIGIN_NAMES.fetch(origin) : "All sources"
      end
    }
  end

  private
  def filters(name, values)
    selected = { status: @status, origin: @origin }
    values.map do |value|
      {
        value: value,
        label: yield(value),
        current: selected[name] == value,
        path: account_changes_path(Current.account, **selected, name => value)
      }
    end
  end
end
