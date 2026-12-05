# frozen_string_literal: true

require "test_helper"

# Browsers asking for the consent page never reach the JSON endpoint: the route
# hands HTML requests to the frontend. Anything else that lands here, including
# a client that accepts any type, gets JSON.
class Oauth::PreAuthorizationTest < ActionDispatch::IntegrationTest
  setup do
    @user = create(:user)
    @application = Oauth::Application.ensure_overlay!
    sign_in @user
  end

  def pre_authorize(**params)
    get "#{FRONTEND_ENDPOINT}/oauth/authorize", headers: {"Accept" => "*/*"}, params: {
      client_id: @application.uid,
      redirect_uri: "http://127.0.0.1/callback",
      response_type: "code",
      scope: "public",
      code_challenge: "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
      code_challenge_method: "S256",
      **params
    }
  end

  test "describes the consent as JSON to a client that accepts any type" do
    pre_authorize

    assert_response :ok
    assert_equal "application/json", response.media_type
  end

  test "reports an unknown client as JSON to a client that accepts any type" do
    pre_authorize(client_id: "unknown")

    assert_response :bad_request
    assert_equal "application/json", response.media_type
  end
end
