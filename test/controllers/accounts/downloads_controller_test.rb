require "test_helper"

class Accounts::DownloadsControllerTest < ActionDispatch::IntegrationTest
  setup do
    sign_in_as users(:ada)
    @account = accounts(:ada_personal)
  end

  test "all of an account's memories download as Markdown files in a zip, archived ones apart" do
    old = @account.memories.create!(creator: memberships(:ada_personal), status: :archived,
      body: "---\ntitle: Old plan\nkind: note\n---\nSuperseded.\n"
    )

    get account_download_path(@account)

    assert_response :success
    assert_equal "application/zip", response.media_type
    assert_match(/attachment; filename="personal-memories-\d{4}-\d{2}-\d{2}\.zip"/,
      response.headers["Content-Disposition"]
    )
    entries = zip_entries(response.body)
    assert_equal({ "acme.md" => memories(:acme).body, "archived/old-plan.md" => old.body }, entries)
  end

  test "another account's memories can't be downloaded" do
    get account_download_path(accounts(:grace_personal))

    assert_response :not_found
  end

  private
  def zip_entries(data)
    Zip::File.open_buffer(StringIO.new(data)).entries.to_h do |entry|
      [ entry.name, entry.get_input_stream.read.force_encoding(Encoding::UTF_8) ]
    end
  end
end
