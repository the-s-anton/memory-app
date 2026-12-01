require Rails.root.join("lib/twilio_email/delivery").to_s

# Settings go here, not in config.action_mailer: Rails applies those before this
# initializer registers the method, when `twilio_email_settings=` doesn't exist yet.
ActiveSupport.on_load(:action_mailer) do
  add_delivery_method :twilio_email, TwilioEmail::Delivery,
    api_key_sid: ENV["TWILIO_API_KEY_SID"], api_key_secret: ENV["TWILIO_API_KEY_SECRET"]
end
