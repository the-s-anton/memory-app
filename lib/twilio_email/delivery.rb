require "net/http"

# Action Mailer delivery through the Twilio Email API (comms.twilio.com), which has no SMTP
# relay. Authenticates with a Twilio API key (SID and secret) over HTTP Basic auth.
module TwilioEmail
  class Delivery
    ENDPOINT = URI("https://comms.twilio.com/v1/Emails")
    Error = Class.new(StandardError)

    attr_accessor :settings

    def initialize(settings)
      @settings = settings
    end

    def deliver!(mail)
      response = Net::HTTP.start(ENDPOINT.host, ENDPOINT.port, use_ssl: true) do |http|
        request = Net::HTTP::Post.new(ENDPOINT, "Content-Type" => "application/json")
        request.basic_auth(settings.fetch(:api_key_sid), settings.fetch(:api_key_secret))
        request.body = payload(mail).to_json
        http.request(request)
      end
      unless response.is_a?(Net::HTTPSuccess)
        raise Error,
          "Twilio Email refused the message: #{response.code} #{response.body.to_s.first(300)}"
      end

      response
    end

    private
    def payload(mail)
      sender = mail[:from].addrs.first
      {
        from: {
          address: sender.address,
          name: sender.display_name || Rails.configuration.x.product_name
        },
        to: mail.to.map { |address| { address: address } },
        content: {
          subject: mail.subject,
          html: part(mail, :html_part),
          text: part(mail, :text_part)
        }.compact
      }
    end

    def part(mail, name)
      (mail.public_send(name) || (mail if name == :html_part && !mail.multipart?))&.decoded
    end
  end
end
