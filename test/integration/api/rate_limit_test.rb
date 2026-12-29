# frozen_string_literal: true

require "test_helper"
require "support/oauth_test_helpers"

class Api::RateLimitTest < ActionDispatch::IntegrationTest
  include OauthTestHelpers

  setup do
    @original_store = Rack::Attack.cache.store
    Rack::Attack.cache.store = ActiveSupport::Cache::MemoryStore.new
    Rack::Attack.throttles["api"].stubs(:limit).returns(1)
    host! "api.fleetyards.test"
  end

  teardown do
    Rack::Attack.cache.store = @original_store
  end

  test "anonymous API traffic is throttled per IP once the limit is exceeded" do
    get "/api/v1/models"
    assert_response :success

    get "/api/v1/models"
    assert_response :too_many_requests
  end

  test "a 429 says how many seconds are left until the window resets" do
    freeze_time do
      get "/api/v1/models"
      get "/api/v1/models"

      assert_response :too_many_requests
      retry_after = Integer(response.headers["Retry-After"])

      assert_includes 1..3600, retry_after
      assert_equal (Time.zone.now + retry_after).iso8601, response.headers["X-RateLimit-Reset"]
    end
  end

  test "a spoofed fleetyards.net referer no longer bypasses the throttle" do
    referer = {"HTTP_REFERER" => "https://fleetyards.net/"}

    get "/api/v1/models", headers: referer
    assert_response :success

    get "/api/v1/models", headers: referer
    assert_response :too_many_requests
  end

  test "the throttle keys on the proxy-resolved client, not the proxy" do
    # 10.0.0.254 is a trusted proxy by default, so RemoteIp walks past it to the
    # real client. Two clients behind the same proxy must be throttled apart.
    client_a = {"HTTP_X_FORWARDED_FOR" => "1.2.3.4, 10.0.0.254"}
    client_b = {"HTTP_X_FORWARDED_FOR" => "5.6.7.8, 10.0.0.254"}

    get "/api/v1/models", headers: client_a
    assert_response :success

    get "/api/v1/models", headers: client_a
    assert_response :too_many_requests

    get "/api/v1/models", headers: client_b
    assert_response :success
  end

  test "a signed-in user is counted apart from the address they share" do
    get "/api/v1/models"
    assert_response :success

    get "/api/v1/models"
    assert_response :too_many_requests

    sign_in create(:user)

    get "/api/v1/models"
    assert_response :success

    get "/api/v1/models"
    assert_response :too_many_requests
  end

  test "reading the session for the rate limit does not write it back" do
    sign_in create(:user)
    get "/api/v1/models"

    get "/api/v1/models"
    assert_response :too_many_requests
    assert_nil response.headers["Set-Cookie"]
  end

  test "an OAuth client is counted apart from its user's own session" do
    user = create(:user)
    headers = oauth_headers_for(user, scopes: "public")

    sign_in user
    get "/api/v1/models"
    get "/api/v1/models"
    assert_response :too_many_requests

    get "/api/v1/models", headers: headers
    assert_response :success

    get "/api/v1/models", headers: headers
    assert_response :too_many_requests
  end

  test "an account's 429 does not name its user id" do
    user = create(:user)
    sign_in user
    get "/api/v1/models"
    get "/api/v1/models"

    assert_response :too_many_requests
    assert_equal "API rate limit exceeded for this account", JSON.parse(response.body)["message"]
    assert_not_includes response.body, user.id.to_s
  end

  test "a signed-in user gets the larger limit" do
    Rack::Attack.throttles["api"].unstub(:limit)

    get "/api/v1/models"
    assert_equal "5000", response.headers["X-RateLimit-Limit"]

    sign_in create(:user)

    get "/api/v1/models"
    assert_equal "10000", response.headers["X-RateLimit-Limit"]
  end

  test "image redirects do not spend the API budget" do
    Rack::Attack.throttles["files"].stubs(:limit).returns(1)
    blob_path = "#{ActiveStorage.routes_prefix}/blobs/redirect/missing/image.jpg"

    get blob_path
    get "/api/v1/models"
    assert_response :success

    get blob_path
    assert_response :too_many_requests
  end

  test "feedback has a budget of its own per account" do
    Rack::Attack.throttles["feedback"].stubs(:limit).returns(1)
    Rack::Attack.throttles["api"].stubs(:limit).returns(100)
    sign_in create(:user)

    post "/api/v1/feedback", params: {message: "One"}, as: :json
    assert_response :created

    post "/api/v1/feedback", params: {message: "Two"}, as: :json
    assert_response :too_many_requests
  end

  test "the game sync has a budget of its own per OAuth client" do
    Rack::Attack.throttles["game-sync"].stubs(:limit).returns(1)
    Rack::Attack.throttles["api"].stubs(:limit).returns(100)
    headers = oauth_headers_for(create(:user), scopes: "game:write")

    post "/api/v1/hangar/game-sync", params: {channel: "live", sessions: []}, headers:, as: :json
    assert_response :success

    post "/api/v1/hangar/game-sync", params: {channel: "live", sessions: []}, headers:, as: :json
    assert_response :too_many_requests
    assert_includes 1..1.hour.to_i, Integer(response.headers["Retry-After"])
  end

  test "beacons and the answers to them are throttled whatever the format in the path" do
    Rack::Attack.throttles["api"].stubs(:limit).returns(100)
    {"beacon-create" => "/api/v1/beacons", "beacon-response" => "/api/v1/beacons/#{SecureRandom.uuid}/response"}.each do |throttle, path|
      Rack::Attack.throttles[throttle].stubs(:limit).returns(1)

      post path, as: :json
      assert_not_equal 429, response.status, throttle

      post "#{path}.json", as: :json
      assert_response :too_many_requests, throttle
    end
  end

  test "joining squads is throttled per user, not per OAuth client" do
    Rack::Attack.throttles["squad-join"].stubs(:limit).returns(1)
    Rack::Attack.throttles["api"].stubs(:limit).returns(100)
    user = create(:user)
    first_client = oauth_headers_for(user, scopes: "game:live")
    second_client = {"Authorization" => "Bearer #{create(:oauth_access_token, resource_owner_id: user.id, scopes: "game:live").token}"}

    post "/api/v1/squads/ZZZZZZ/members", headers: first_client, as: :json
    assert_response :not_found

    post "/api/v1/squads/ZZZZZZ/members", headers: second_client, as: :json
    assert_response :too_many_requests
  end
end
