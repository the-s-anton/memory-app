class AddOnboardedAtToAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :accounts, :onboarded_at, :datetime

    up_only do
      execute <<~SQL
        UPDATE accounts SET onboarded_at = first_pages.created_at
        FROM (SELECT account_id, MIN(created_at) AS created_at FROM memories GROUP BY account_id) first_pages
        WHERE first_pages.account_id = accounts.id
      SQL
    end
  end
end
