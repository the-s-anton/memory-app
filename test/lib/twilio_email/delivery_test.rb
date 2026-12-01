require "test_helper"

class TwilioEmail::DeliveryTest < ActiveSupport::TestCase
  ENDPOINT = "https://comms.twilio.com/v1/Emails"

  setup do
    @delivery = TwilioEmail::Delivery.new(api_key_sid: "SKtest",
      api_key_secret: "not-a-real-secret"
    )
    @mail = Mail.new do
      from "Memory <memory@example.com>"
      to "ada@example.com"
      subject "Sign in to Memory"
      text_part { body "Open this link" }
      html_part { content_type "text/html; charset=UTF-8"; body "<p>Open this link</p>" }
    end
  end

  test "a message goes to Twilio Email as JSON, signed with the API key" do
    stub_request(:post, ENDPOINT).to_return(status: 202,
      body: { operationId: "comms_operation_1" }.to_json
    )

    @delivery.deliver!(@mail)

    assert_requested(:post, ENDPOINT, basic_auth: %w[SKtest not-a-real-secret]) do |request|
      JSON.parse(request.body) == {
        "from" => { "address" => "memory@example.com", "name" => "Memory" },
        "to" => [ { "address" => "ada@example.com" } ],
        "content" => {
          "subject" => "Sign in to Memory",
          "html" => "<p>Open this link</p>",
          "text" => "Open this link"
        }
      }
    end
  end

  test "a refused send raises so the mail job fails visibly" do
    stub_request(:post, ENDPOINT).to_return(status: 401, body: { message: "Unauthorized" }.to_json)

    error = assert_raises(TwilioEmail::Delivery::Error) { @delivery.deliver!(@mail) }
    assert_match "401", error.message
    assert_no_match "not-a-real-secret", error.message
  end
end
