class MemoriesController < ApplicationController
  include AccountScoped

  PAGE_SIZE = 25
  SOURCE_LIMIT = 20

  before_action :set_memory, only: %i[ show edit update ]

  def index
    if params[:q].present?
      search = Current.account.memories.search(params[:q])
      render inertia: "memories/index",
        props: index_props.merge(search: helpers.search_props(search))
    else
      kind = params[:kind].presence_in(Memory.kinds.keys)
      memories = Current.account.memories.active.recently_updated
      memories = memories.where(kind: kind) if kind
      count = kind ? Current.account.memory_kind_counts.fetch(kind,
        0
      ) : Current.account.memories_count
      pagy, memories = pagy(memories, limit: PAGE_SIZE, count:)

      render inertia: "memories/index", props: index_props(kind).merge(
        memories: memories.map { |memory| helpers.memory_item_props(memory) },
        pagination: helpers.pagination_props(pagy)
      )
    end
  end

  def show
    respond_to do |format|
      format.html do
        render inertia: "memories/show",
          props: { memory: helpers.memory_page_props(@memory, **links) }
      end
      format.md { send_data @memory.body, filename: @memory.filename, type: Mime[:md] }
    end
  end

  def new
    render inertia: "memories/editor", props: editor_props(Current.account.memories.build(body: Memory::TEMPLATE))
  end

  def create
    change = submit_change(kind: :create)

    if change.applied?
      redirect_to account_memory_path(Current.account, change.memory)
    else
      redirect_to new_account_memory_path(Current.account),
        inertia: { errors: { body: change.decision_reason } }
    end
  end

  def edit
    render inertia: "memories/editor", props: editor_props(@memory)
  end

  def update
    change = submit_change(kind: :edit, target_slug: @memory.slug)

    if change.applied?
      redirect_to account_memory_path(Current.account, @memory)
    else
      redirect_to edit_account_memory_path(Current.account, @memory),
        inertia: { errors: { body: change.decision_reason } }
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

  def index_props(kind = nil)
    account = Current.account
    {
      query: params[:q].to_s,
      query_limit: Memory::QUERY_LENGTH_LIMIT,
      kind_filters: [ nil, *Memory.kinds.keys ].map do |value|
        {
          value: value,
          label: value ? value.humanize.pluralize : "All",
          current: kind == value,
          count: value ? account.memory_kind_counts.fetch(value, 0) : account.memories_count,
          path: account_memories_path(account, kind: value)
        }
      end
    }
  end

  def editor_props(memory)
    {
      memory: (helpers.memory_link_props(memory) if memory.persisted?),
      body: memory.body,
      kinds: Memory::KINDS.keys.map(&:to_s),
      action: memory.persisted? ? account_memory_path(Current.account,
        memory
      ) : account_memories_path(Current.account),
      method: memory.persisted? ? "patch" : "post",
      cancel_path: memory.persisted? ? account_memory_path(Current.account,
        memory
      ) : account_memories_path(Current.account)
    }
  end

  def memory_params
    params.expect(memory: [ :body ])
  end

  def submit_change(**attributes)
    Current.account.memory_changes.submit(origin: :web, submitted_by: Current.membership,
      markdown: memory_params[:body], **attributes
    )
  end
end
