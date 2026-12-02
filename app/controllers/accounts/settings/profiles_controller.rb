class Accounts::Settings::ProfilesController < ApplicationController
  include SettingsPage

  def show
    user = Current.user
    render_settings "profile",
      email_addresses: user.email_addresses.primary_first.map { |email_address|
        email_address_props(email_address)
      },
      pending_email_addresses: user.email_verifications.active
        .where.not(email_address: user.email_addresses.select(:email_address))
        .order(:created_at).pluck(:email_address).uniq,
      create_email_address_path: email_addresses_path,
      expires_in: helpers.distance_of_time_in_words(User::EmailVerification::EXPIRES_IN)
  end

  private
  def email_address_props(email_address)
    primary = email_address.primary?
    {
      id: email_address.id,
      email_address: email_address.email_address,
      primary: primary,
      make_primary_path: (email_address_primacy_path(email_address) unless primary),
      remove_path: (email_address_path(email_address) unless primary)
    }
  end
end
