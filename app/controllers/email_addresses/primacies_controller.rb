class EmailAddresses::PrimaciesController < ApplicationController
  include ProfileSettings

  def create
    email_address = Current.user.email_addresses.find(params[:email_address_id])
    unless Current.session.proves?(Current.user.email_address)
      return redirect_back_to_profile \
        alert: "To change where emails go, sign in again with #{Current.user.email_address} first."
    end

    email_address.make_primary
    redirect_back_to_profile notice: "Emails now go to #{email_address.email_address}."
  end
end
