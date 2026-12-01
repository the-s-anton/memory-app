class MemoriesController < ApplicationController
  include AccountScoped

  before_action :set_memory, only: %i[ show edit update ]

  def index
    if params[:q].present?
      @search = Current.account.memories.search(params[:q])
    else
      @memories = Current.account.memories.indexed
    end
  end

  def show
    respond_to do |format|
      format.html { set_links }
      format.md { send_data @memory.body, filename: @memory.filename, type: Mime[:md] }
    end
  end

  def new
    @memory = Current.account.memories.build(body: Memory::TEMPLATE)
  end

  def create
    change = submit_change(kind: :create)

    if change.applied?
      redirect_to account_memory_path(Current.account, change.memory)
    else
      @memory = Current.account.memories.build(memory_params)
      @memory.errors.add(:base, change.decision_reason)
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    change = submit_change(kind: :edit, target_slug: @memory.slug)

    if change.applied?
      redirect_to account_memory_path(Current.account, @memory)
    else
      @memory.body = memory_params[:body]
      @memory.errors.add(:base, change.decision_reason)
      render :edit, status: :unprocessable_entity
    end
  end

  private
  def set_memory
    @memory = Current.account.memories.find_by!(slug: params[:id])
  end

  def set_links
    @links = @memory.links.resolved.includes(:target).order(:relation, :target_slug)
    @unresolved_links = @memory.links.unresolved.order(:target_slug)
    @backlinks = @memory.backlinks.includes(:source).order(:relation)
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
