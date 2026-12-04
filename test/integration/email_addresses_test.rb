require "test_helper"

# A person adds a second address in Settings > Profile, proves it by the emailed link from the
# browser they're signed in on, then signs in with either address.
class EmailAddressesTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @ada = users(:ada)
  end

  test "an added address, once verified, signs in to the same person" do
    sign_in_as @ada
    get account_settings_profile_path(accounts(:ada_personal))
    assert_equal [ "ada@example.com" ], inertia.props[:email_addresses].pluck(:email_address)

    assert_enqueued_emails 1 do
      post email_addresses_path, params: { email_address: { email_address: "ada@engines.example" } }
    end
    assert_redirected_to account_settings_profile_path(accounts(:ada_personal))
    assert_equal "Check ada@engines.example for a link to confirm it.", flash[:notice]
    verification =
      Current.session.email_verifications.find_by!(email_address: "ada@engines.example")

    get email_address_verification_path(token: verification.token)
    assert_select "h1", "Add ada@engines.example"
    post email_address_verification_path, params: { token: verification.token }
    assert_redirected_to account_settings_profile_path(accounts(:ada_personal))
    assert_equal "ada@engines.example was added. You can sign in with it now.", flash[:notice]

    sign_out
    post session_path, params: { magic_link: { email_address: "ada@engines.example" } }
    post session_magic_link_path,
      params: { token: MagicLink.find_by!(email_address: "ada@engines.example").token }
    get account_settings_profile_path(accounts(:ada_personal))
    assert_response :success
    assert_equal %w[ ada@example.com ada@engines.example ],
      inertia.props[:email_addresses].pluck(:email_address)
  end

  test "the link only works in the browser of the person who asked for it" do
    verification = user_email_verifications(:ada_work)
    sign_in_as users(:grace)

    get email_address_verification_path(token: verification.token)
    assert_select "h1", "This link can't be used here"
    post email_address_verification_path, params: { token: verification.token }

    assert_response :not_found
    assert_empty User.with_email_address("ada@engines.example")
  end

  # A sign-in link someone else sent puts their login in the victim's browser; the victim's
  # address must not get added (or merged) into it there.
  test "the same login signed in on another browser can't use the link" do
    verification = user_email_verifications(:ada_work)
    sign_in_as @ada

    get email_address_verification_path(token: verification.token)
    assert_select "h1", "This link can't be used here"
    post email_address_verification_path, params: { token: verification.token }

    assert_response :not_found
    assert_empty User.with_email_address("ada@engines.example")
  end

  test "signed out, the link asks to sign in first and adds nothing" do
    verification = user_email_verifications(:ada_work)

    get email_address_verification_path(token: verification.token)

    assert_redirected_to new_session_path
    assert_empty User.with_email_address("ada@engines.example")
  end

  test "an address of another login offers a merge, and merges only when confirmed" do
    other = User.create!(email_address: "ada@engines.example")
    verification = user_email_verifications(:ada_work)
    sign_in_as @ada, session: sessions(:ada_browser)

    get email_address_verification_path(token: verification.token)
    assert_select "h1", "Merge your two logins?"
    assert_select "li", /personal account is empty and will be removed/
    post email_address_verification_path, params: { token: verification.token }
    assert_redirected_to email_address_verification_path(token: verification.token)
    assert User.exists?(other.id)

    post email_address_verification_path, params: { token: verification.token, merge: true }
    assert_redirected_to account_settings_profile_path(accounts(:ada_personal))
    assert_equal "Your logins were merged. Sign in with either address.", flash[:notice]
    assert_not User.exists?(other.id)
  end

  test "logins that share an account are not merged" do
    other = User.create!(email_address: "ada@engines.example")
    accounts(:analytical_engine).memberships.create!(user: other)
    sign_in_as @ada, session: sessions(:ada_browser)

    get email_address_verification_path(token: user_email_verifications(:ada_work).token)

    assert_select "h1", "These logins can't be merged yet"
    assert_select "p", /Analytical Engine/
    assert_select "form[action=?]", email_address_verification_path, count: 0
  end

  test "verifying the address of a pending invitation goes straight to it" do
    invitation = accounts(:analytical_engine).invitations.create!(
      inviter: memberships(:ada_analytical_engine), email_address: "grace@navy.example"
    )
    grace = users(:grace)
    session = grace.sessions.create!
    verification = grace.email_verifications.create!(email_address: "grace@navy.example", session:)
    sign_in_as grace, session: session

    post email_address_verification_path, params: { token: verification.token }

    assert_redirected_to invitation_acceptance_path(token: invitation.token)
  end

  test "another address becomes primary, and a secondary one is removed" do
    work = @ada.email_addresses.create!(email_address: "ada@engines.example")
    sign_in_as @ada, session: @ada.sessions.create!(email_address: @ada.email_address)

    post email_address_primacy_path(work)
    assert_equal "ada@engines.example", @ada.reload.email_address

    delete email_address_path(user_email_addresses(:ada))
    assert_equal [ "ada@engines.example" ], @ada.email_addresses.pluck(:email_address)
  end

  test "changing the primary address needs a fresh sign-in through the current primary one" do
    work = @ada.email_addresses.create!(email_address: "ada@engines.example")

    [
      @ada.sessions.create!(email_address: "ada@engines.example"),
      @ada.sessions.create!(email_address: @ada.email_address, created_at: 2.hours.ago),
      @ada.sessions.create!
    ].each do |session|
      sign_in_as @ada, session: session
      post email_address_primacy_path(work)

      assert_equal "ada@example.com", @ada.reload.email_address
      assert_equal "To change where emails go, sign in again with ada@example.com first.",
        flash[:alert]
    end
  end

  test "removing an address ends the sessions signed in through it" do
    work = @ada.email_addresses.create!(email_address: "ada@engines.example")
    through_work = @ada.sessions.create!(email_address: "ada@engines.example")
    sign_in_as @ada, session: @ada.sessions.create!(email_address: @ada.email_address)

    delete email_address_path(work)

    assert_not Session.exists?(through_work.id)
    assert Session.exists?(Current.session.id)
  end

  test "the primary address can't be removed, and nobody else's at all" do
    sign_in_as @ada

    delete email_address_path(user_email_addresses(:ada))
    assert_equal "Make another address primary before removing this one", flash[:alert]
    assert User::EmailAddress.exists?(user_email_addresses(:ada).id)

    delete email_address_path(user_email_addresses(:grace))
    assert_response :not_found
  end

  test "an invalid address shows why" do
    sign_in_as @ada

    post email_addresses_path, params: { email_address: { email_address: "nope" } },
      headers: { "Referer" => account_settings_profile_url(accounts(:ada_personal)) }

    assert_redirected_to account_settings_profile_url(accounts(:ada_personal))
    follow_redirect!
    assert_equal [ "Email address is invalid" ], inertia.props[:errors][:email_address]
  end

  test "one inbox gets a few confirmation links an hour, whoever asks and from wherever" do
    sign_in_as @ada
    User::EmailAddress::LINKS_PER_HOUR.times do |attempt|
      post email_addresses_path,
        params: { email_address: { email_address: "target+#{attempt}@example.com" } },
        env: { "REMOTE_ADDR" => "203.0.113.#{attempt}" }
    end

    assert_no_enqueued_emails do
      post email_addresses_path, params: { email_address: { email_address: "target@example.com" } },
        env: { "REMOTE_ADDR" => "198.51.100.7" }
    end
  end
end
