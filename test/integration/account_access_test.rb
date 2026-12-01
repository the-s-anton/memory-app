require "test_helper"

class AccountAccessTest < ActionDispatch::IntegrationTest
  test "a member sees their account" do
    sign_in_as users(:ada)

    get account_root_path(accounts(:analytical_engine))

    assert_response :success
    assert_equal "Analytical Engine", inertia.props[:shell][:account][:name]
  end

  test "another account's pages are not found" do
    sign_in_as users(:grace)

    get account_root_path(accounts(:analytical_engine))
    assert_response :not_found

    get account_root_path(accounts(:ada_personal))
    assert_response :not_found
  end

  test "an unknown account id is not found" do
    sign_in_as users(:grace)

    get account_root_path("not-a-uuid")

    assert_response :not_found
  end

  test "signed-out visitors are sent to sign in" do
    get account_root_path(accounts(:analytical_engine))

    assert_redirected_to new_magic_link_path
  end

  test "the home page sends a signed-in user to their personal account" do
    sign_in_as users(:ada)

    get root_path

    assert_redirected_to account_root_path(accounts(:ada_personal))
  end
end
