# The synced skills library is gone: skills are the account's own, or imported from a link. A
# copy added from the library keeps where it came from as its source and licence. Accounts
# count their skills, for the per-account cap.
class RemoveSkillsLibrary < ActiveRecord::Migration[8.1]
  def up
    add_column :skills, :source_url, :string
    add_column :skills, :license, :string
    execute <<~SQL
      UPDATE skills SET source_url = library_skills.upstream_url, license = library_skills.license
      FROM library_skills WHERE library_skills.name = skills.library_name
    SQL
    remove_column :skills, :library_name
    remove_column :skills, :library_digest
    drop_table :library_skills

    add_column :accounts, :skills_count, :integer, default: 0, null: false
    execute <<~SQL
      UPDATE accounts SET skills_count = (SELECT count(*) FROM skills WHERE skills.account_id = accounts.id)
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
