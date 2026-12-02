# Deleting a shared account takes it from everyone at once (a soft delete); Account::PurgeJob then
# removes its memories, members and connector tokens.
module Account::Deletable
  extend ActiveSupport::Concern

  included do
    scope :active, -> { where(deleted_at: nil) }
  end

  def deleted?
    deleted_at?
  end

  def purge_later
    transaction do
      update!(deleted_at: Time.current)
      memberships.update_all(removed_at: Time.current)
      invitations.delete_all
    end
    Account::PurgeJob.perform_later(self)
  end

  def purge
    transaction do
      Doorkeeper::AccessGrant.where(account_id: id).delete_all
      Doorkeeper::AccessToken.where(account_id: id).delete_all
      destroy!
    end
  end
end
