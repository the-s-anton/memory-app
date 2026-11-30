class Memories::RestorationsController < ApplicationController
  include MemoryScoped

  def create
    change = @memory.restore(@memory.versions.find(params.expect(:version_id)),
      submitted_by: Current.membership
    )

    if change.applied?
      redirect_to account_memory_path(Current.account, @memory), notice: "Version restored."
    else
      redirect_to account_memory_versions_path(Current.account, @memory),
        alert: "The version wasn't restored: #{change.decision_reason}"
    end
  end
end
