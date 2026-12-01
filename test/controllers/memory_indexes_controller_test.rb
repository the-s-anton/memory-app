require "test_helper"

class MemoryIndexesControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
  end

  test "the index shows the account's pages exactly as assistants receive them" do
    get account_memory_index_path(accounts(:ada_personal))

    assert_response :success
    assert_inertia_props index: "acme · company · Acme · Acme builds analytical engines."
  end

  test "the index shows the person-wide connector URL and this account's own" do
    get account_memory_index_path(accounts(:analytical_engine))

    assert_equal [ mcp_url, account_mcp_url(accounts(:analytical_engine)) ],
      inertia.props[:prompt].values_at(:mcp_url, :account_mcp_url)
  end

  test "another person's account index is not found" do
    get account_memory_index_path(accounts(:grace_personal))

    assert_response :not_found
  end
end
