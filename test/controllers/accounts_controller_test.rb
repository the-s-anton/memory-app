require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:grace) }

  test "creating an account makes the creator its owner" do
    assert_difference -> { users(:grace).memberships.owner.count } => 1 do
      post accounts_path, params: { account: { name: "Compilers" } }
    end

    account = Account.find_by!(name: "Compilers")
    assert_not account.personal?
    assert_redirected_to account_root_path(account)
  end

  test "an account needs a name" do
    assert_no_difference -> { Account.count } do
      post accounts_path, params: { account: { name: " " } }
    end

    assert_response :unprocessable_entity
    assert_select "[role=alert]", /can't be blank/
  end

  test "a new account is never personal" do
    post accounts_path, params: { account: { name: "Sneaky", personal: "1" } }

    assert_not Account.find_by!(name: "Sneaky").personal?
  end
end
