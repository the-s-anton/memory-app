class Memories::VersionsController < ApplicationController
  include MemoryScoped

  def index
    @changes = @memory.memory_changes.applied.newest_first.includes(:version)
  end

  def show
    @version = @memory.versions.find(params[:id])
  end
end
