class AddLibraryDigestToSkills < ActiveRecord::Migration[8.1]
  def change
    add_column :skills, :library_digest, :string
  end
end
