require "test_helper"

class TermsOfServicesControllerTest < ActionDispatch::IntegrationTest
  test "anyone can read the terms, including the daily limits" do
    get terms_of_service_path

    assert_response :success
    assert_select "h1", "Terms"
    assert_select "li", /#{Account::UsageDay::DAILY_LIMITS.fetch(:saves)} saves/
  end

  test "the sign-in page links to them" do
    get new_magic_link_path

    assert_select "a[href=?]", terms_of_service_path
  end
end
