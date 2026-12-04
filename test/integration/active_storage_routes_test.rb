require "test_helper"

# The app takes no uploads, so Active Storage's unauthenticated endpoints aren't routed.
class ActiveStorageRoutesTest < ActionDispatch::IntegrationTest
  test "direct uploads are not routed" do
    assert_not Rails.application.routes.named_routes.key?(:rails_direct_uploads)
  end
end
