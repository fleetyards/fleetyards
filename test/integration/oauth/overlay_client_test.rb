# frozen_string_literal: true

require "test_helper"

# A native app receives the code on a loopback listener with a port picked at
# runtime, and proves it started the flow with a PKCE verifier.
class Oauth::OverlayClientTest < ActionDispatch::IntegrationTest
  CODE_VERIFIER = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
  CODE_CHALLENGE = Base64.urlsafe_encode64(Digest::SHA256.digest(CODE_VERIFIER), padding: false)

  setup do
    @user = create(:user)
    @application = Oauth::Application.ensure_overlay!
  end

  def authorize(redirect_uri:, scope: "public game:write", **pkce)
    sign_in @user
    post "#{FRONTEND_ENDPOINT}/oauth/authorize", as: :json, params: {
      clientId: @application.uid,
      redirectUri: redirect_uri,
      responseType: "code",
      scope:,
      state: "state",
      **pkce
    }
  end

  def code_from(redirect_uri)
    Rack::Utils.parse_query(URI(redirect_uri).query)["code"]
  end

  test "exchanges a code from a loopback redirect on any port with its PKCE verifier" do
    redirect_uri = "http://127.0.0.1:49152/callback"
    authorize(redirect_uri:, codeChallenge: CODE_CHALLENGE, codeChallengeMethod: "S256")

    assert_response :ok
    assert_match %r{\Ahttp://127\.0\.0\.1:49152/callback\?}, response.parsed_body["redirect_uri"]

    post "#{FRONTEND_ENDPOINT}/oauth/token", params: {
      grant_type: "authorization_code",
      client_id: @application.uid,
      code: code_from(response.parsed_body["redirect_uri"]),
      redirect_uri:,
      code_verifier: CODE_VERIFIER
    }

    assert_response :ok
    assert_predicate response.parsed_body["access_token"], :present?
    assert_predicate response.parsed_body["refresh_token"], :present?
    assert_equal "public game:write", response.parsed_body["scope"]
  end

  def tokens_for(scope:)
    redirect_uri = "http://127.0.0.1:47615/callback"
    authorize(redirect_uri:, scope:, codeChallenge: CODE_CHALLENGE, codeChallengeMethod: "S256")

    post "#{FRONTEND_ENDPOINT}/oauth/token", params: {
      grant_type: "authorization_code",
      client_id: @application.uid,
      code: code_from(response.parsed_body["redirect_uri"]),
      redirect_uri:,
      code_verifier: CODE_VERIFIER
    }
    assert_response :ok
    response.parsed_body
  end

  def refresh(refresh_token)
    post "#{FRONTEND_ENDPOINT}/oauth/token", params: {
      grant_type: "refresh_token",
      client_id: @application.uid,
      refresh_token:
    }
  end

  test "grants every scope the overlay asks for" do
    tokens = tokens_for(scope: Oauth::Application::OVERLAY_SCOPES)

    assert_equal Oauth::Application::OVERLAY_SCOPES.split.sort, tokens["scope"].split.sort
  end

  test "access tokens last two hours and refresh tokens do not expire" do
    tokens = tokens_for(scope: "public game:write")

    assert_equal 2.hours.to_i, tokens["expires_in"]
    assert_nil tokens["refresh_token_expires_in"]
  end

  # The old refresh token keeps working until the new access token is used, so
  # a client that loses the refresh response can still retry.
  test "refreshing without a secret hands out a new refresh token and retires the old one once the new one is used" do
    tokens = tokens_for(scope: "public profile:read game:write")

    refresh(tokens["refresh_token"])
    assert_response :ok
    refreshed = response.parsed_body
    assert_not_equal tokens["refresh_token"], refreshed["refresh_token"]

    get "/api/v1/users/me", headers: {"Authorization" => "Bearer #{refreshed["access_token"]}"}
    assert_response :ok

    refresh(tokens["refresh_token"])
    assert_response :bad_request
    assert_equal "invalid_grant", response.parsed_body["error"]

    refresh(refreshed["refresh_token"])
    assert_response :ok
  end

  test "revoking with only the client id ends the session" do
    tokens = tokens_for(scope: "public game:write")

    post "#{FRONTEND_ENDPOINT}/oauth/revoke", params: {token: tokens["refresh_token"], client_id: @application.uid}
    assert_response :ok

    token = Oauth::AccessToken.find_by(refresh_token: tokens["refresh_token"])
    assert_predicate token, :revoked?

    refresh(tokens["refresh_token"])
    assert_response :bad_request
  end

  test "refuses a code exchanged with the wrong verifier" do
    redirect_uri = "http://127.0.0.1:49152/callback"
    authorize(redirect_uri:, codeChallenge: CODE_CHALLENGE, codeChallengeMethod: "S256")

    post "#{FRONTEND_ENDPOINT}/oauth/token", params: {
      grant_type: "authorization_code",
      client_id: @application.uid,
      code: code_from(response.parsed_body["redirect_uri"]),
      redirect_uri:,
      code_verifier: "not-the-verifier-that-made-the-challenge-at-all"
    }

    assert_response :bad_request
    assert_equal "invalid_grant", response.parsed_body["error"]
  end

  test "refuses to authorize a public client without a code challenge" do
    authorize(redirect_uri: "http://127.0.0.1:49152/callback")

    assert_response :bad_request
    query = Rack::Utils.parse_query(URI(response.parsed_body["redirect_uri"]).query)

    assert_equal "invalid_request", query["error"]
    assert_nil query["code"]
  end

  test "production accepts http only for loopback redirects" do
    Rails.env.stubs(:development?).returns(false)
    Rails.env.stubs(:test?).returns(false)
    force_ssl = Doorkeeper.config.force_ssl_in_redirect_uri

    assert_not force_ssl.call(URI("http://127.0.0.1/callback"))
    assert_not force_ssl.call(URI("http://[::1]/callback"))
    assert_not force_ssl.call(URI("http://localhost/callback"))
    assert force_ssl.call(URI("http://example.com/callback"))
  end
end
