namespace :dev do
  desc "Open a sample development email in your browser"
  task email: :environment do
    abort "This task runs only in development" unless Rails.env.development?

    DevelopmentMailer.check.deliver_now
  end
end
