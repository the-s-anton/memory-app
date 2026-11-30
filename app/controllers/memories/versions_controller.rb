class Memories::VersionsController < ApplicationController
  include MemoryScoped

  def index
    @versions = @memory.versions
  end

  def show
    @version = @memory.versions.find(params[:id])
  end
end
