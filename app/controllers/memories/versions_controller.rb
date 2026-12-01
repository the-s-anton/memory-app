class Memories::VersionsController < ApplicationController
  include MemoryScoped

  def index
    changes = @memory.memory_changes.applied.newest_first.includes(:version)
    render inertia: "memories/history", props: {
      memory: helpers.memory_link_props(@memory),
      changes: changes.map do |change|
        {
          id: change.id,
          kind_label: change.kind.humanize,
          origin_label: MemoriesHelper::CHANGE_ORIGIN_LABELS.fetch(change.origin),
          created_ago: helpers.time_ago(change.created_at),
          created_at: change.created_at.iso8601,
          reason: change.decision_reason,
          version_path: (if change.version
                           account_memory_version_path(Current.account, @memory,
                             change.version
                           )
                         end)
        }
      end
    }
  end

  def show
    version = @memory.versions.find(params[:id])
    render inertia: "memories/version", props: {
      memory: helpers.memory_link_props(@memory),
      history_path: account_memory_versions_path(Current.account, @memory),
      version: {
        id: version.id,
        title: version.title,
        created_label: l(version.created_at, format: :long),
        diff: version.diff.map { |change, line| { change: change, line: line } }
      },
      restore_path: account_memory_restorations_path(Current.account, @memory)
    }
  end
end
