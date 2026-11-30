class Memories::RestorationsController < ApplicationController
  include MemoryScoped

  def create
    @memory.restore(@memory.versions.find(params.expect(:version_id)))
    redirect_to account_memory_path(Current.account, @memory), notice: "Version restored."
  end
end
