require "test_helper"

# Error pages in the app's own design, rendered by config.exceptions_app without the database.
class ErrorsControllerTest < ActionDispatch::IntegrationTest
  test "a missing page says so and leads home" do
    get "/404"

    assert_response :not_found
    assert_select "h1", "This page doesn't exist"
    assert_select "a[href=?]", root_path
  end

  test "a server error apologises without details" do
    get "/500"

    assert_response :internal_server_error
    assert_select "h1", "Something went wrong"
  end

  test "an assistant asking for JSON gets JSON" do
    get "/404", headers: { "Accept" => "application/json" }

    assert_response :not_found
    assert_equal({ "error" => "Not Found" }, response.parsed_body)
  end
end
