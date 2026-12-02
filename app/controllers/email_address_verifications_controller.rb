# The emailed link that adds an address. It works only in the browser session that asked for it,
# so neither a forwarded link nor a sign-in link someone else sent can attach an address to
# another login. An address another login signs in with offers a merge, which needs a second
# click.
class EmailAddressVerificationsController < ApplicationController
  include ProfileSettings

  before_action :set_verification
  before_action :set_holder

  def show
  end

  def create
    if @holder && !(params[:merge] && @merge_blockers.none?)
      redirect_to email_address_verification_path(token: @verification.token)
    else
      @verification.confirm(merge: @holder.present?)
      redirect_after_confirming
    end
  end

  private
  def set_verification
    @verification = Current.session.email_verifications.active.find_by(token: params[:token])
    render :unavailable, status: :not_found unless @verification
  end

  def set_holder
    @holder = @verification.holder
    @merge_blockers = @holder ? Current.user.accounts_shared_with(@holder) : []
  end

  # An address added to accept an invitation goes straight back to it.
  def redirect_after_confirming
    if invitation = Account::Invitation.pending.find_by(email_address: @verification.email_address)
      redirect_to invitation_acceptance_path(token: invitation.token)
    elsif @holder
      redirect_to profile_path, notice: "Your logins were merged. Sign in with either address."
    else
      redirect_to profile_path,
        notice: "#{@verification.email_address} was added. You can sign in with it now."
    end
  end
end
