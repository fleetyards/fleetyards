# frozen_string_literal: true

require "test_helper"

class Oauth::ConfidentialClientTest < ActionDispatch::IntegrationTest
  REDIRECT_URI = "https://client.example/callback"
  OOB_REDIRECT_URI = "urn:ietf:wg:oauth:2.0:oob"
  CODE_VERIFIER = "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"
  CODE_CHALLENGE = Base64.urlsafe_encode64(Digest::SHA256.digest(CODE_VERIFIER), padding: false)

  setup do
    @user = create(:user)
    @application = create(:oauth_application, confidential: true, redirect_uri: REDIRECT_URI)
  end

  def authorize(redirect_uri: REDIRECT_URI, **pkce)
    sign_in @user
    post "#{FRONTEND_ENDPOINT}/oauth/authorize", as: :json, params: {
      clientId: @application.uid,
      redirectUri: redirect_uri,
      responseType: "code",
      scope: "public",
      state: "state",
      **pkce
    }
    assert_response :ok
    Oauth::AccessGrant.where(application_id: @application.id).sole.token
  end

  def exchange(code, **params)
    post "#{FRONTEND_ENDPOINT}/oauth/token", params: {
      grant_type: "authorization_code",
      client_id: @application.uid,
      client_secret: @application.secret,
      code:,
      redirect_uri: REDIRECT_URI,
      **params
    }
  end

  test "signs in without PKCE" do
    exchange(authorize)

    assert_response :ok
    assert_predicate response.parsed_body["access_token"], :present?
  end

  test "signs in with an out-of-band redirect" do
    @application = create(:oauth_application, confidential: true, redirect_uri: OOB_REDIRECT_URI)

    exchange(authorize(redirect_uri: OOB_REDIRECT_URI), redirect_uri: OOB_REDIRECT_URI)

    assert_response :ok
    assert_predicate response.parsed_body["access_token"], :present?
  end

  test "needs its secret to exchange a code issued without PKCE" do
    exchange(authorize, client_secret: "wrong")

    assert_response :unauthorized
    assert_equal "invalid_client", response.parsed_body["error"]
  end

  test "has to present the verifier once it sent a challenge" do
    code = authorize(codeChallenge: CODE_CHALLENGE, codeChallengeMethod: "S256")

    exchange(code)
    assert_response :bad_request
    assert_equal "invalid_request", response.parsed_body["error"]

    exchange(code, code_verifier: "not-the-verifier-that-made-the-challenge-at-all")
    assert_response :bad_request
    assert_equal "invalid_grant", response.parsed_body["error"]

    exchange(code, code_verifier: CODE_VERIFIER)
    assert_response :ok
  end

  test "has to repeat the redirect it was authorized with" do
    exchange(authorize, redirect_uri: "")

    assert_response :bad_request
    assert_equal "invalid_request", response.parsed_body["error"]
  end
end
