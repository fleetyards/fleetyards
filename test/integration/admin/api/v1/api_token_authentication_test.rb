# frozen_string_literal: true

require "test_helper"

class Admin::Api::V1::ApiTokenAuthenticationTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create(:admin_user, resource_access: %w[feedback users])
    @original_store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
  end

  teardown do
    Rack::Attack.cache.store = @original_store
  end

  def bearer(token)
    {"Authorization" => "Bearer #{token.is_a?(String) ? token : token.secret}"}
  end

  def token(**attrs)
    create(:admin_api_token, admin_user: @admin, resource_access: %w[feedback], **attrs)
  end

  test "a token reads the resources it lists and records its use" do
    api_token = token

    get "/admin/api/v1/feedback", headers: bearer(api_token)

    assert_response :success
    assert_not_nil api_token.reload.last_used_at
    assert_equal "127.0.0.1", api_token.last_used_ip
  end

  test "a token is refused on a resource it does not list, even when its admin holds it" do
    get "/admin/api/v1/users", headers: bearer(token)

    assert_response :forbidden
  end

  test "dropping a privilege from the admin narrows the token at once" do
    api_token = token
    @admin.update!(resource_access: %w[users])

    get "/admin/api/v1/feedback", headers: bearer(api_token)

    assert_response :forbidden
  end

  test "unknown, expired and revoked tokens are refused with 401" do
    [
      "fya_#{SecureRandom.base58(40)}",
      create(:admin_api_token, :expired, admin_user: @admin).secret,
      create(:admin_api_token, :revoked, admin_user: @admin).secret
    ].each do |secret|
      get "/admin/api/v1/feedback", headers: bearer(secret)

      assert_response :unauthorized
      assert_equal "api_token.invalid", response.parsed_body["code"]
    end
  end

  test "a read-only token cannot write" do
    feedback = create(:feedback)

    put "/admin/api/v1/feedback/#{feedback.id}/resolve", headers: bearer(token)

    assert_response :forbidden
    assert_equal "api_token.read_only", response.parsed_body["code"]
    assert_not feedback.reload.resolved?
  end

  test "a read-write token writes as its admin" do
    feedback = create(:feedback)

    put "/admin/api/v1/feedback/#{feedback.id}/resolve", headers: bearer(token(access_level: "read_write"))

    assert_response :success
    assert feedback.reload.resolved?
    assert_equal @admin, feedback.resolved_by
  end

  test "escalation endpoints refuse every token" do
    super_token = create(:admin_api_token, :read_write, admin_user: create(:admin_user, :super_admin),
      resource_access: AdminUser::AVAILABLE_PRIVILEGES)
    user = create(:user)

    [
      [:get, "/admin/api/v1/admin_users/me"],
      [:get, "/admin/api/v1/admin_users"],
      [:get, "/admin/api/v1/users/#{user.id}/login-as"],
      [:get, "/admin/api/v1/oauth-applications"],
      [:delete, "/admin/api/v1/sessions"]
    ].each do |verb, path|
      send(verb, path, headers: bearer(super_token))

      assert_response :forbidden, "#{verb.upcase} #{path}"
      assert_equal "api_token.not_allowed", response.parsed_body["code"], "#{verb.upcase} #{path}"
    end
  end

  test "a super admin's token reaches only what it lists" do
    super_admin = create(:admin_user, :super_admin)
    api_token = create(:admin_api_token, admin_user: super_admin, resource_access: %w[feedback])

    get "/admin/api/v1/feedback", headers: bearer(api_token)
    assert_response :success

    get "/admin/api/v1/users", headers: bearer(api_token)
    assert_response :forbidden
  end

  test "a token sent beside a session decides the request alone" do
    sign_in create(:admin_user, :super_admin)

    get "/admin/api/v1/users", headers: bearer(token)
    assert_response :forbidden

    get "/admin/api/v1/users", headers: bearer("fya_unknown")
    assert_response :unauthorized
  end

  test "the session still works without a token" do
    sign_in @admin

    get "/admin/api/v1/feedback"

    assert_response :success
  end

  test "a retired token still polling does not get its address banned" do
    expired = create(:admin_api_token, :expired, admin_user: @admin)
    limit = AdminApiToken::FAILED_ATTEMPT_BAN[:maxretry]

    (limit + 2).times do
      get "/admin/api/v1/feedback", headers: bearer(expired)
      assert_response :unauthorized
    end

    get "/admin/api/v1/feedback", headers: bearer(token)
    assert_response :success
  end

  test "an address that keeps failing is banned, valid tokens included" do
    api_token = token
    limit = AdminApiToken::FAILED_ATTEMPT_BAN[:maxretry]

    limit.times do
      get "/admin/api/v1/feedback", headers: bearer("fya_guess")
      assert_response :unauthorized
    end

    get "/admin/api/v1/feedback", headers: bearer(api_token)
    assert_response :too_many_requests
    assert_equal "rate_limit.api_token_guessing", response.parsed_body["code"]

    sign_in @admin
    get "/admin/api/v1/feedback"
    assert_response :success
  end
end
