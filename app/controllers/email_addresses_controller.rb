class EmailAddressesController < ApplicationController
  include ProfileSettings

  # Each request emails an address the person names, so it is limited like sign-in links.
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> {
    redirect_back_to_profile alert: "Try again later."
  }
  rate_limit to: User::EmailAddress::LINKS_PER_HOUR, within: 1.hour, only: :create, scope: "inbox",
    by: -> { User::EmailAddress.inbox(email_address_params[:email_address]) },
    with: -> { redirect_back_to_profile alert: "Try again later." }
  rate_limit to: 20, within: 1.day, only: :create, name: "person", by: -> { Current.user.id },
    with: -> { redirect_back_to_profile alert: "Try again tomorrow." }

  def create
    verification = Current.user.email_verifications.build(session: Current.session,
      **email_address_params
    )

    if verification.save
      redirect_back_to_profile \
        notice: "Check #{verification.email_address} for a link to confirm it."
    else
      redirect_back_to_profile inertia: { errors: verification.errors.to_hash(true) }
    end
  end

  def destroy
    email_address = Current.user.email_addresses.find(params[:id])

    if email_address.remove
      redirect_back_to_profile notice: "#{email_address.email_address} was removed."
    else
      redirect_back_to_profile alert: email_address.errors.full_messages.to_sentence
    end
  end

  private
  def email_address_params
    params.expect(email_address: [ :email_address ])
  end
end
