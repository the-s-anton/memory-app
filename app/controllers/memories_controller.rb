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
    @links = @memory.links.resolved.includes(:target).order(:relation, :target_slug)
    @unresolved_links = @memory.links.unresolved.order(:target_slug)
    @backlinks = @memory.backlinks.includes(:source).order(:relation)
  end

  def new
    @memory = Current.account.memories.build(body: Memory::TEMPLATE)
  end

  def create
    @memory = Current.account.memories.build(memory_params.merge(creator: Current.membership))

    if @memory.save
      redirect_to account_memory_path(Current.account, @memory)
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @memory.update(memory_params)
      redirect_to account_memory_path(Current.account, @memory)
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private
  def set_memory
    @memory = Current.account.memories.find_by!(slug: params[:id])
  end

  def memory_params
    params.expect(memory: [ :body ])
  end
end
