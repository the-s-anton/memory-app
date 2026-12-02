require "test_helper"

class Accounts::MembershipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:analytical_engine)
    @member = @account.memberships.create!(user: users(:grace), role: :member)
  end

  test "an owner removes a member, who loses the web app and MCP at once" do
    account_token = connector_token(@member)
    person_token = connector_token(users(:grace))
    sign_in_as users(:ada)

    get account_settings_members_path(@account)
    assert_equal [ nil, account_membership_path(@account, @member) ],
      inertia.props[:members].map { |member| member[:remove_path] }

    delete account_membership_path(@account, @member)
    assert_redirected_to account_settings_members_path(@account)
    assert_equal "grace@example.com was removed.", flash[:notice]
    sign_out

    mcp_call(@account, account_token, "tools/list")
    assert_response :unauthorized
    accounts = call_tool(nil, person_token, "memories_index").dig("result", "structuredContent",
      "accounts"
    )
    assert_equal [ "Personal" ], accounts.map { |account| account["name"] }

    sign_in_as users(:grace)
    get account_root_path(@account)
    assert_response :not_found
  end

  test "only owners remove people, and never themselves" do
    sign_in_as users(:grace)
    delete account_membership_path(@account, memberships(:ada_analytical_engine))
    assert_response :forbidden

    sign_out
    sign_in_as users(:ada)
    delete account_membership_path(@account, memberships(:ada_analytical_engine))
    assert_response :forbidden
    assert_not memberships(:ada_analytical_engine).reload.removed?
  end
end
