class DevelopmentMailer < ApplicationMailer
  def check
    raise "Development mail is only available locally" unless Rails.env.development?

    mail(to: "developer@example.com", subject: "Your development email is working")
  end
end
