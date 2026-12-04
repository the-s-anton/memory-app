class MemoriesController < ApplicationController
  include AccountScoped

  PAGE_SIZE = 25
  SOURCE_LIMIT = 20

  before_action :set_memory, only: :show
  # A full search makes model calls (an embedding and the reranker); people never need more.
  rate_limit to: 30, within: 1.minute, only: :index, by: -> { Current.user.id },
    if: -> { params[:q].present? },
    with: -> { redirect_to account_memories_path(Current.account), alert: "Try again in a minute." }
  rate_limit to: Account::UsageDay::DAILY_LIMITS.fetch(:searches), within: 1.day, name: "daily", only: :index,
    by: -> { Current.user.id }, if: -> { params[:q].present? },
    with: -> { redirect_to account_memories_path(Current.account), alert: "Try again tomorrow." }

  def index
    if params[:q].present?
      # The reranker shares the person's daily allowance with their assistants.
      rerank = !Account::UsageDay.limit_reached?(Current.user.id, :searches)
      search = Current.account.memories.search(params[:q], rerank:)
      render inertia: "memories/index",
        props: index_props.merge(search: helpers.search_props(search))
    else
      kind = params[:kind].presence_in(Memory.kinds.keys)
      memories = Current.account.memories.active.recently_updated
      memories = memories.where(kind: kind) if kind
      pagy, memories = pagy(memories, limit: PAGE_SIZE, count: page_count(kind))

      render inertia: "memories/index", props: index_props(kind).merge(
        memories: memories.map { |memory| helpers.memory_item_props(memory) },
        pagination: helpers.pagination_props(pagy)
      )
    end
  end

  # The history loads only when the page asks for it (opening the History dialog), or at once
  # when a link names the version to show.
  def show
    history = -> { helpers.memory_history_props(@memory, open_version: params[:version]) }
    respond_to do |format|
      format.html do
        render inertia: "memories/show", props: {
          memory: helpers.memory_page_props(@memory, **links),
          history: params[:version] ? history : InertiaRails.optional(&history)
        }
      end
    end
  end

  private
  def set_memory
    @memory = Current.account.memories.find_by!(slug: params[:id])
  end

  def links
    {
      links: @memory.links.resolved.includes(:target).order(:relation, :target_slug),
      unresolved_links: @memory.links.unresolved.order(:target_slug),
      backlinks: @memory.backlinks.includes(:source).order(:relation),
      sources: @memory.memory_changes.applied.with_source.distinct.limit(SOURCE_LIMIT)
        .pluck(:source_url)
    }
  end

  # From the account's counts, so neither the filters nor the pagination count pages.
  def page_count(kind)
    kind ? Current.account.memory_kind_counts.fetch(kind, 0) : Current.account.memories_count
  end

  def index_props(kind = nil)
    account = Current.account
    {
      kind_filters: [ nil, *Memory.kinds.keys ].map do |value|
        {
          value: value,
          label: value ? value.humanize.pluralize : "All",
          current: kind == value,
          count: page_count(value),
          path: account_memories_path(account, kind: value)
        }
      end
    }
  end
end
