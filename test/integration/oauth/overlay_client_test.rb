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

  def authorize(redirect_uri:, **pkce)
    sign_in @user
    post "#{FRONTEND_ENDPOINT}/oauth/authorize", as: :json, params: {
      clientId: @application.uid,
      redirectUri: redirect_uri,
      responseType: "code",
      scope: "public game:write",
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
