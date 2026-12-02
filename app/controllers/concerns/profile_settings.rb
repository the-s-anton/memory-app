# A person's sign-in addresses belong to them, not to an account: Settings > Profile shows them in
# whichever account it's opened in, and without a page to return to, in the personal account.
module ProfileSettings
  extend ActiveSupport::Concern

  included do
    helper_method :profile_path
  end

  private
  def profile_path
    account_settings_profile_path(Current.user.personal_account)
  end

  def redirect_back_to_profile(**options)
    redirect_back_or_to profile_path, **options
  end
end
