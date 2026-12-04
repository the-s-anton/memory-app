require "test_helper"

class OAuth::ApplicationTest < ActiveSupport::TestCase
  test "a registration nobody connected with is unused after a day; one with a token is kept" do
    abandoned = OAuth::Application.create!(name: "Script", redirect_uri: "https://a.example/cb",
      created_at: 2.days.ago
    )
    fresh = OAuth::Application.create!(name: "New", redirect_uri: "https://a.example/cb")
    connected = OAuth::Application.create!(name: "Claude", redirect_uri: "https://a.example/cb",
      created_at: 2.days.ago
    )
    Doorkeeper::AccessToken.create!(application: connected, resource_owner_id: users(:ada).id,
      expires_in: 1.hour
    )

    assert_equal [ abandoned ],
      OAuth::Application.unused.where(id: [ abandoned, fresh, connected ]).to_a
  end
end
