class EmailAddresses::PrimaciesController < ApplicationController
  include ProfileSettings

  def create
    email_address = Current.user.email_addresses.find(params[:email_address_id])
    email_address.make_primary
    redirect_back_to_profile notice: "Emails now go to #{email_address.email_address}."
  end
end
