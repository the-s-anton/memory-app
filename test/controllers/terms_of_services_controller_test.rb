require "test_helper"

class TermsOfServicesControllerTest < ActionDispatch::IntegrationTest
  test "anyone can read the terms, including the daily limits" do
    get terms_of_service_path

    assert_response :success
    assert_select "h1", "Terms of Service"
    assert_select "#use p", /#{Account::UsageDay::DAILY_LIMITS.fetch(:saves)} saves/
  end

  test "the sign-in page links to them" do
    get new_session_path

    assert_select "a[href=?]", terms_of_service_path
  end

  test "both legal pages name the contact address when one is configured" do
    previous = Rails.configuration.x.support_email
    Rails.configuration.x.support_email = "help@example.com"

    [ terms_of_service_path, privacy_policy_path ].each do |path|
      get path
      assert_select "a[href=?]", "mailto:help@example.com"
    end
  ensure
    Rails.configuration.x.support_email = previous
  end
end
