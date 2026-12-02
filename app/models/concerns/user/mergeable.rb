# Two logins of one person become one. The survivor takes the other's addresses and accounts;
# the other login, its sessions and its assistants' tokens are deleted. Callers merge only after
# the person proved, signed in as the survivor, that they control an address of the other login:
# with sign-in by emailed link, that address alone already opens the other login.
module User::Mergeable
  extend ActiveSupport::Concern

  SharedAccounts = Class.new(StandardError)

  # Both logins in one account would leave two memberships for one person, and each keeps the
  # memories and changes it wrote, so such logins stay apart until an owner removes one.
  def accounts_shared_with(other)
    Account.where(id: all_memberships.select(:account_id))
      .where(id: other.all_memberships.select(:account_id)).order(:name).to_a
  end

  # What becomes of the other login's personal account, for the confirmation page.
  def personal_account_after_merging(other)
    account = other.personal_account
    account.unused? ? nil : kept_personal_account_name(account, other)
  end

  def mergeable_with?(other)
    accounts_shared_with(other).none?
  end

  def merge(other)
    transaction do
      User.where(id: [ id, other.id ]).order(:id).lock.load
      raise SharedAccounts unless mergeable_with?(other)

      adopt_personal_account(other.personal_account, other)
      other.all_memberships.update_all(user_id: id, updated_at: Time.current)
      other.email_addresses.update_all(user_id: id, updated_at: Time.current)
      Doorkeeper::AccessToken.where(resource_owner_id: other.id).delete_all
      Doorkeeper::AccessGrant.where(resource_owner_id: other.id).delete_all
      adopt_assistant_connection(other)
      other.reload.destroy!
    end
  end

  private
  # A person has one personal account. The other login's stays, renamed, as an ordinary account
  # when it holds anything; an empty one is deleted.
  def adopt_personal_account(account, other)
    if account.unused?
      account.purge_later
    else
      account.update!(personal: false, name: kept_personal_account_name(account, other))
    end
  end

  def kept_personal_account_name(account, other)
    "#{account.name} (#{other.email_address})"
  end

  def adopt_assistant_connection(other)
    if other.assistant_connected? && !assistant_connected?
      update!(assistant_connected_at: other.assistant_connected_at,
        assistant_name: other.assistant_name
      )
    end
  end
end
