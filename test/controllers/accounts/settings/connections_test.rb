require "test_helper"

class Accounts::Settings::ConnectionsTest < ActionDispatch::IntegrationTest
  setup do
    @account = accounts(:analytical_engine)
    @token = connector_token(users(:ada))
    @bound_token = connector_token(memberships(:ada_analytical_engine))
  end

  test "the assistants section lists each connected assistant with when it was last used" do
    mcp_call(nil, @token, "tools/list")
    sign_in_as users(:ada)

    get account_settings_assistants_path(@account)

    connections = inertia.props[:connections]
    assert_equal 2, connections.size
    person_wide = connections.find { |connection| connection[:reach] == "All your accounts" }
    assert_equal "Claude", person_wide[:name]
    assert_equal "Used less than a minute ago", person_wide[:last_used]
    bound = connections.find { |connection| connection[:reach] == "Analytical Engine" }
    assert_equal "Not used yet", bound[:last_used]
    assert_equal account_settings_connection_path(@account, bound[:id]), bound[:revoke_path]
  end

  test "revoking an assistant cuts its access at once" do
    application_id = Doorkeeper::AccessToken.find_by!(account_id: nil,
      resource_owner_id: users(:ada).id
    ).application_id
    sign_in_as users(:ada)

    delete account_settings_connection_path(@account, application_id)

    assert_redirected_to account_settings_assistants_path(@account)
    assert_equal "Claude was disconnected.", flash[:notice]
    mcp_call(nil, @token, "tools/list")
    assert_response :unauthorized
    get account_settings_assistants_path(@account)
    assert_equal [ "Analytical Engine" ], inertia.props[:connections].map { |connection|
      connection[:reach]
    }
  end

  test "someone else's assistant can't be revoked" do
    application_id = Doorkeeper::AccessToken.find_by!(account_id: nil).application_id
    sign_in_as users(:grace)

    delete account_settings_connection_path(accounts(:grace_personal), application_id)

    assert_response :not_found
    mcp_call(nil, @token, "tools/list")
    assert_response :success
  end

  test "an assistant connected at the person-wide URL can be narrowed to some accounts" do
    sign_in_as users(:ada)
    application_id = Doorkeeper::AccessToken.find_by!(account_id: nil).application_id

    get account_settings_assistants_path(@account)
    person_wide = inertia.props[:connections].find do |connection|
      connection[:id] == application_id
    end
    assert_equal [ accounts(:analytical_engine).id, accounts(:ada_personal).id ].sort,
      person_wide[:chosen_account_ids].sort
    assert_equal account_settings_connection_path(@account, application_id),
      person_wide[:update_path]

    patch account_settings_connection_path(@account, application_id),
      params: { account_ids: [ "", @account.id ] }

    assert_redirected_to account_settings_assistants_path(@account)
    assert_equal "Claude now reaches Analytical Engine.", flash[:notice]
    names = call_tool(nil, @token, "memories_index").dig("result", "structuredContent", "accounts")
      .pluck("name")
    assert_equal [ "Analytical Engine" ], names
    get account_settings_assistants_path(@account)
    person_wide = inertia.props[:connections].find do |connection|
      connection[:id] == application_id
    end
    assert_equal "Analytical Engine", person_wide[:reach]
  end

  test "an assistant connected to one account's URL keeps that one account" do
    sign_in_as users(:ada)

    get account_settings_assistants_path(@account)

    bound = inertia.props[:connections].find do |connection|
      connection[:reach] == "Analytical Engine"
    end
    assert_nil bound[:update_path]
  end
end
