module MemoryScoped
  extend ActiveSupport::Concern

  included do
    include AccountScoped

    before_action :set_memory
  end

  private
  def set_memory
    @memory = Current.account.memories.find_by!(slug: params[:memory_id])
  end
end
