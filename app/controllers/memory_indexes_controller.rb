class MemoryIndexesController < ApplicationController
  include AccountScoped

  def show
    render inertia: "memories/index_text", props: helpers.prompt_props(Current.account).merge(
      index: Memory.index_for(Current.account), limit: Memory::INDEX_LIMIT
    )
  end
end
