# frozen_string_literal: true

require "openapi_helper"

class Admin::Api::V1::ApiTokensTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"admin/v1/schema"

  api_path "/api-tokens" do
    get("Your API tokens") do
      operationId "apiTokens"
      tags "ApiTokens"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::AdminApiTokenList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Create an API token") do
      operationId "createApiToken"
      tags "ApiTokens"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::AdminApiTokenInput

      response(201, "created") do
        schema ::Admin::V1::Schemas::AdminApiTokenCreated
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/api-tokens/{id}" do
    parameter name: "id", in: :path, description: "API token id", schema: {type: :string, format: :uuid}

    delete("Revoke an API token") do
      operationId "revokeApiToken"
      tags "ApiTokens"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::AdminApiToken
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/admin_users/{id}/api-tokens" do
    parameter name: "id", in: :path, description: "Admin user id", schema: {type: :string, format: :uuid}

    get("An admin's API tokens") do
      operationId "adminUserApiTokens"
      tags "ApiTokens"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::AdminApiTokenList
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @admin = create(:admin_user, resource_access: %w[feedback users])
  end

  def valid_body(**overrides)
    {name: "Dashboard", resourceAccess: %w[feedback], accessLevel: "read", expiresInDays: 90}.merge(overrides)
  end

  test "POST /api-tokens returns the secret once and stores the token" do
    sign_in @admin

    assert_api_response :post, 201, body: valid_body do
      secret = parsed_body["secret"]
      assert secret.start_with?("fya_")
      assert_equal %w[feedback], parsed_body.dig("token", "resourceAccess")
      assert_equal secret.first(10), parsed_body.dig("token", "tokenPrefix")

      token = AdminApiToken.find_by!(admin_user_id: @admin.id)
      assert_in_delta 90.days.from_now, token.expires_at, 1.minute
      assert_equal token, AdminApiToken.authenticate(secret)
    end
  end

  test "POST /api-tokens creates a token without expiry" do
    sign_in @admin

    assert_api_response :post, 201, body: valid_body(expiresInDays: nil) do
      assert_nil parsed_body.dig("token", "expiresAt")
    end
  end

  test "POST /api-tokens refuses resources the admin does not hold" do
    sign_in @admin

    assert_api_response :post, 400, body: valid_body(resourceAccess: %w[feedback admins])

    assert_not AdminApiToken.exists?(admin_user_id: @admin.id)
  end

  test "POST /api-tokens returns 401 when not signed in" do
    assert_api_response :post, 401, body: valid_body
  end

  test "GET /api-tokens lists only your own tokens, newest first" do
    older = create(:admin_api_token, admin_user: @admin, created_at: 2.days.ago)
    newer = create(:admin_api_token, admin_user: @admin)
    create(:admin_api_token)
    sign_in @admin

    assert_api_response :get, 200 do
      assert_equal [newer.id, older.id], parsed_body.pluck("id")
      assert(parsed_body.none? { |token| token.key?("secret") || token.key?("tokenDigest") })
    end
  end

  test "DELETE /api-tokens/:id revokes your own token" do
    token = create(:admin_api_token, admin_user: @admin)
    sign_in @admin

    assert_api_response :delete, 200, path_params: {id: token.id} do
      assert parsed_body["revoked"]
    end

    assert_nil AdminApiToken.authenticate(token.secret)
  end

  test "DELETE /api-tokens/:id refuses another admin's token" do
    token = create(:admin_api_token)
    sign_in @admin

    assert_api_response :delete, 403, path_params: {id: token.id}

    assert_not token.reload.revoked?
  end

  test "a super admin lists and revokes any admin's tokens" do
    token = create(:admin_api_token, admin_user: @admin)
    sign_in create(:admin_user, :super_admin)

    assert_api_response :get, 200, path_params: {id: @admin.id} do
      assert_equal [token.id], parsed_body.pluck("id")
    end

    assert_api_response :delete, 200, path_params: {id: token.id}
  end

  test "GET /admin_users/:id/api-tokens is refused for another admin's tokens" do
    sign_in @admin

    assert_api_response :get, 403, path_params: {id: create(:admin_user).id}
  end

  test "token endpoints refuse token requests" do
    token = create(:admin_api_token, :read_write, admin_user: @admin)

    post "/admin/api/v1/api-tokens", params: valid_body, as: :json, headers: {"Authorization" => "Bearer #{token.secret}"}

    assert_response :forbidden
    assert_equal "api_token.not_allowed", response.parsed_body["code"]
  end
end
