require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  setup { sign_in_as users(:grace) }

  test "creating an account makes the creator its owner and leads to inviting people" do
    assert_difference -> { users(:grace).memberships.owner.count } => 1 do
      post accounts_path, params: { account: { name: "Compilers" } }
    end

    account = Account.find_by!(name: "Compilers")
    assert_not account.personal?
    assert_redirected_to account_settings_members_path(account)
  end

  test "a new account can say what it's for, so assistants know what to save there" do
    post accounts_path,
      params: { account: { name: "Compilers", purpose: "The COBOL compiler team" } }

    assert_equal "The COBOL compiler team", Account.find_by!(name: "Compilers").purpose
  end

  test "an account needs a name" do
    assert_no_difference -> { Account.count } do
      post accounts_path, params: { account: { name: " " } }
    end

    assert_redirected_to new_account_path
    follow_redirect!
    assert_inertia_component "accounts/new"
    assert_equal [ "Name can't be blank" ], inertia.props[:errors][:name]
  end

  test "a new account is never personal" do
    post accounts_path, params: { account: { name: "Sneaky", personal: "1" } }

    assert_not Account.find_by!(name: "Sneaky").personal?
  end
end
