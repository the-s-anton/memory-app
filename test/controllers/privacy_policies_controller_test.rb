require "test_helper"

class PrivacyPoliciesControllerTest < ActionDispatch::IntegrationTest
  test "anyone can read what is stored and who processes it" do
    get privacy_policy_path

    assert_response :success
    assert_select "h1", "Privacy Policy"
    assert_select "#stored li", minimum: 5
    Rails.configuration.x.subprocessors.each do |subprocessor|
      assert_select "#subprocessors li",
        /#{subprocessor.fetch(:name)}.*#{subprocessor.fetch(:purpose)}/m
    end
  end

  test "the sign-in page links to it" do
    get new_session_path

    assert_select "a[href=?]", privacy_policy_path
  end
end
