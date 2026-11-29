# frozen_string_literal: true

require "test_helper"

class Oauth::RevokeTest < ActionDispatch::IntegrationTest
  setup do
    @application = create(:oauth_application)
    @token = create(:oauth_access_token, application: @application, resource_owner_id: create(:user).id)
  end

  test "POST /oauth/revoke revokes the token for its client" do
    post "#{FRONTEND_ENDPOINT}/oauth/revoke", params: {
      token: @token.token,
      client_id: @application.uid,
      client_secret: @application.secret
    }

    assert_response :ok
    assert @token.reload.revoked?
  end

  test "POST /api/oauth/revoke revokes the token for its client" do
    post "/api/oauth/revoke", params: {
      token: @token.token,
      client_id: @application.uid,
      client_secret: @application.secret
    }

    assert_response :ok
    assert @token.reload.revoked?
  end
end
