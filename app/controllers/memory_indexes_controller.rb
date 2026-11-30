class MemoryIndexesController < ApplicationController
  include AccountScoped

  def show
    @index = Memory.index_for(Current.account)
  end
end
