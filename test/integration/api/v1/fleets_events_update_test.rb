# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsEventsUpdateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/events/{slug}" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}
    parameter name: "slug", in: :path, schema: {type: :string}

    put("Update Fleet Event") do
      operationId "updateFleetEvent"
      tags "Fleet Events"
      consumes "application/json"
      produces "application/json"

      request_body schema: ::V1::Schemas::Inputs::FleetEventUpdateInput, required: true

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Events::FleetEventExtended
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
    Flipper.enable("fleet_mission_builder")
    @admin = create(:user)
    @fleet = create(:fleet, admins: [@admin])
    @fleet_event = create(:fleet_event, fleet: @fleet, created_by: @admin)
  end

  test "PUT /fleets/:slug/events/:slug updates the event" do
    sign_in @admin

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {title: "Renamed Event"} do
      assert_equal "Renamed Event", parsed_body["title"]
    end
  end

  test "PUT /fleets/:slug/events/:slug aims the event's pings" do
    sign_in @admin

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {discordPublishPing: "role", discordPublishPingRoleId: "345678901234567890", discordReminderPing: "off"} do
      assert_equal "role", parsed_body["discordPublishPing"]
      assert_equal "345678901234567890", parsed_body["discordPublishPingRoleId"]
      assert_equal "off", parsed_body["discordReminderPing"]
    end
  end

  test "PUT /fleets/:slug/events/:slug leaves the pings to whoever runs the fleet's events" do
    editor = create(:user)
    role = create(:fleet_role, fleet: @fleet, name: "Planner", resource_access: ["fleet:events:read", "fleet:events:update"])
    create(:fleet_membership, :accepted, fleet: @fleet, user: editor, fleet_role: role)
    sign_in editor

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {title: "Renamed", discordPublishPing: "role", discordPublishPingRoleId: "345678901234567890"} do
      assert_equal "Renamed", parsed_body["title"]
      assert_equal "fleet", parsed_body["discordPublishPing"]
    end
  end

  test "PUT /fleets/:slug/events/:slug keeps the lock window when the lock is turned off without one" do
    @fleet_event.update!(auto_lock_minutes_before: 30)
    sign_in @admin

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {autoLockEnabled: false, autoLockMinutesBefore: nil} do
      assert_equal false, parsed_body["autoLockEnabled"]
      assert_equal 30, parsed_body["autoLockMinutesBefore"]
    end
  end

  test "PUT /fleets/:slug/events/:slug sets a custom recurrence" do
    @fleet_event.update!(starts_at: Time.zone.parse("2026-10-08 20:00"), timezone: "UTC")
    sign_in @admin

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {recurring: true, recurrenceInterval: "weekly", recurrenceEvery: 2, recurrenceWeekdays: [2, 4]} do
      assert_equal "weekly", parsed_body["recurrenceInterval"]
      assert_equal 2, parsed_body["recurrenceEvery"]
      assert_equal [2, 4], parsed_body["recurrenceWeekdays"]
    end
  end

  # Held to squadrons after it was announced, the event has to come back off
  # the fleet-wide surfaces -- the Discord guild is one.
  test "PUT /fleets/:slug/events/:slug announces an event becoming squadron-only" do
    squadron = create(:fleet_squadron, fleet: @fleet)
    sign_in @admin

    restricted = []
    callback = ->(*args) { restricted << ActiveSupport::Notifications::Event.new(*args).payload[:event] }
    ActiveSupport::Notifications.subscribed(callback, "fleet_event.restricted") do
      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {description: "Kept open to everyone"}

      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {visibility: "squadron", fleetSquadronIds: [squadron.id]}
    end

    assert_equal [@fleet_event.id], restricted.map(&:id)
  end

  test "PUT /fleets/:slug/events/:slug takes an event kept to officers off the guild" do
    sign_in @admin

    restricted = []
    callback = ->(*args) { restricted << ActiveSupport::Notifications::Event.new(*args).payload[:event] }
    ActiveSupport::Notifications.subscribed(callback, "fleet_event.restricted") do
      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {visibility: "officers"}
    end

    assert_equal [@fleet_event.id], restricted.map(&:id)
  end

  test "PUT /fleets/:slug/events/:slug puts an event opened up again back on the guild" do
    @fleet_event.update_columns(visibility: "officers", status: "open")
    sign_in @admin

    unrestricted = []
    callback = ->(*args) { unrestricted << ActiveSupport::Notifications::Event.new(*args).payload[:event] }
    ActiveSupport::Notifications.subscribed(callback, "fleet_event.unrestricted") do
      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {visibility: "members"}

      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {visibility: "fleet"}
    end

    assert_equal [@fleet_event.id], unrestricted.map(&:id)
  end

  test "PUT /fleets/:slug/events/:slug announces an event turned public where those have their own channel" do
    @fleet_event.update_columns(visibility: "members", status: "open", starts_at: 2.days.from_now)
    setting = @fleet.fleet_notification_setting || @fleet.create_fleet_notification_setting!
    setting.update!(discord_guild_id: "900000000000000000", discord_announcement_channel_id: "111111111111111111")
    Discord::ApiClient.stubs(:configured?).returns(true)
    sign_in @admin

    change_to = ->(visibility) {
      assert_api_response :put, 200,
        path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
        body: {visibility: visibility}
    }

    Discord::AnnounceEventPublishedJob.expects(:perform_async).never
    change_to.call("fleet")
    change_to.call("members")

    setting.update!(discord_public_channel_id: "666666666666666666")
    Discord::AnnounceEventPublishedJob.expects(:perform_async).with(@fleet_event.id).twice
    change_to.call("fleet")
    change_to.call("members")
  end

  def discord_notifications(&)
    names = []
    callback = ->(name, *) { names << name }
    ActiveSupport::Notifications.subscribed(callback, /\Afleet_event\./, &)
    names
  end

  def update_event(body)
    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: body
  end

  test "PUT /fleets/:slug/events/:slug makes up for the announcement a past start cost the event" do
    @fleet_event.update_columns(status: "open", published_at: 5.minutes.ago, starts_at: 10.minutes.ago)
    sign_in @admin

    names = discord_notifications do
      update_event(description: "Still in the past")
      update_event(startsAt: 2.days.from_now.iso8601)
      update_event(startsAt: 3.days.from_now.iso8601)
    end

    assert_equal ["fleet_event.rescheduled"], names
  end

  test "PUT /fleets/:slug/events/:slug does not announce again an event moved after it was announced" do
    @fleet_event.update_columns(status: "open", published_at: 2.days.ago, starts_at: 1.day.ago)
    sign_in @admin

    assert_empty(discord_notifications { update_event(startsAt: 2.days.from_now.iso8601) })
  end

  test "PUT /fleets/:slug/events/:slug does not announce a draft moved into the future" do
    @fleet_event.update_columns(starts_at: 10.minutes.ago)
    sign_in @admin

    assert_empty(discord_notifications { update_event(startsAt: 2.days.from_now.iso8601) })
  end

  test "PUT /fleets/:slug/events/:slug does not announce again a series whose next occurrence was announced" do
    @fleet_event.update_columns(status: "open", published_at: 5.minutes.ago, starts_at: 10.minutes.ago, recurring: true, recurrence_interval: "weekly")
    sign_in @admin

    assert_empty(discord_notifications { update_event(startsAt: 2.days.from_now.iso8601) })
  end

  test "PUT /fleets/:slug/events/:slug announces once an event both opened up and moved into the future" do
    @fleet_event.update_columns(status: "open", visibility: "officers", published_at: 5.minutes.ago, starts_at: 10.minutes.ago)
    sign_in @admin

    names = discord_notifications { update_event(visibility: "members", startsAt: 2.days.from_now.iso8601) }

    assert_equal ["fleet_event.unrestricted"], names
  end

  test "PUT /fleets/:slug/events/:slug with OAuth bearer token" do
    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"]),
      body: {title: "Renamed Event"}
  end

  test "PUT /fleets/:slug/events/:slug returns 403 for OAuth token with wrong scope" do
    assert_api_response :put, 403,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      headers: oauth_headers_for(@admin, scopes: ["public"]),
      body: {title: "Renamed Event"}
  end

  test "PUT /fleets/:slug/events/:slug returns 401 when not signed in" do
    assert_api_response :put, 401,
      path_params: {fleetSlug: @fleet.slug, slug: @fleet_event.slug},
      body: {title: "Renamed Event"}
  end
end
