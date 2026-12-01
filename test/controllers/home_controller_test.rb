require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  test "a newcomer can start from their assistant with the copied prompt" do
    get root_path

    assert_response :success
    assert_select "#assistant-prompt", text: /#{Regexp.escape(setup_url)}/
    assert_select "button[data-action='clipboard#copy']", "Copy prompt"
  end
end
