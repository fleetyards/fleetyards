# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsNotificationsUpdateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/notifications" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}

    patch("Update fleet notification settings") do
      operationId "updateFleetNotificationSetting"
      tags "Fleet Notification Settings"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetNotificationSettingUpdateInput

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::FleetNotificationSetting
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    # Linking a server is checked against Discord; GuildManagerCheckTest covers that.
    ::Discord::GuildManagerCheck.any_instance.stubs(:manager?).returns(true)
    @admin = create(:user)
    @fleet = create(:fleet, admins: [@admin])
    @request_body = {
      discordGuildId: "123456789012345678",
      discordChannelId: "234567890123456789",
      enabledInAppEvents: ["fleet_event.published"]
    }
  end

  test "PATCH /fleets/:slug/notifications updates the settings" do
    sign_in @admin

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: @request_body do
      assert_equal "123456789012345678", parsed_body["discordGuildId"]
      assert_includes parsed_body["enabledInAppEvents"], "fleet_event.published"
    end
  end

  test "PATCH /fleets/:slug/notifications sets and clears the announcement channel" do
    sign_in @admin

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: {discordAnnouncementChannelId: "345678901234567890"} do
      assert_equal "345678901234567890", parsed_body["discordAnnouncementChannelId"]
    end

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: {discordAnnouncementChannelId: ""} do
      assert_nil parsed_body["discordAnnouncementChannelId"]
    end
  end

  test "PATCH /fleets/:slug/notifications sets the officers' channel" do
    sign_in @admin

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: {discordOfficersChannelId: "456789012345678901"} do
      assert_equal "456789012345678901", parsed_body["discordOfficersChannelId"]
    end
  end

  test "PATCH /fleets/:slug/notifications schedules and clears the weekly digest" do
    sign_in @admin

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: {discordDigestWeekday: 1, discordDigestTime: "18:30"} do
      assert_equal 1, parsed_body["discordDigestWeekday"]
      assert_equal "18:30", parsed_body["discordDigestTime"]
    end

    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      body: {discordDigestWeekday: nil, discordDigestTime: ""} do
      assert_nil parsed_body["discordDigestWeekday"]
      assert_nil parsed_body["discordDigestTime"]
    end
  end

  test "PATCH /fleets/:slug/notifications with OAuth bearer token" do
    assert_api_response :patch, 200,
      path_params: {fleetSlug: @fleet.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"]),
      body: @request_body
  end

  test "PATCH /fleets/:slug/notifications returns 403 for OAuth token with wrong scope" do
    assert_api_response :patch, 403,
      path_params: {fleetSlug: @fleet.slug},
      headers: oauth_headers_for(@admin, scopes: ["public"]),
      body: @request_body
  end

  test "PATCH /fleets/:slug/notifications returns 401 when not signed in" do
    assert_api_response :patch, 401,
      path_params: {fleetSlug: @fleet.slug},
      body: @request_body
  end
end
