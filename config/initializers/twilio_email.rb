require Rails.root.join("lib/twilio_email/delivery").to_s

ActiveSupport.on_load(:action_mailer) do
  add_delivery_method :twilio_email, TwilioEmail::Delivery
end
