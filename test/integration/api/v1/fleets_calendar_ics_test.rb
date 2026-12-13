# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsCalendarIcsTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_mission_builder")
    @admin = create(:user)
    @fleet = create(:fleet, admins: [@admin], calendar_feed_token: SecureRandom.hex(16))
  end

  test "GET /fleets/:slug/events.ics returns an ICS feed with valid token" do
    create(:fleet_event, :open, fleet: @fleet, created_by: @admin, starts_at: 2.days.from_now)

    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: @fleet.calendar_feed_token}

    assert_response :ok
    assert_equal "text/calendar", response.media_type
    assert_includes response.body, "BEGIN:VCALENDAR"
    assert_includes response.body, "BEGIN:VEVENT"
    assert_includes response.body, "END:VCALENDAR"
  end

  test "GET /fleets/:slug/events.ics serves the live fleet when a deleted fleet had the same slug" do
    deleted = create(:fleet, fid: "RECLAIMED", admins: [create(:user)], calendar_feed_token: SecureRandom.hex(16))
    deleted.update_columns(discarded_at: 1.month.ago)
    fleet = create(:fleet, fid: "RECLAIMED", admins: [@admin], calendar_feed_token: SecureRandom.hex(16))
    create(:fleet_event, :open, fleet:, created_by: @admin, title: "Live Op", starts_at: 2.days.from_now)
    # Rewritten last, the live row sits behind the deleted one, as it does on live.
    fleet.touch

    get "/api/v1/fleets/#{fleet.slug}/events.ics", params: {token: fleet.calendar_feed_token}

    assert_response :ok
    assert_includes response.body, "SUMMARY:Live Op"
  end

  test "GET /fleets/:slug/events.ics leaves out events held to squadrons" do
    squadron = create(:fleet_squadron, fleet: @fleet)
    create(:fleet_event, :open, fleet: @fleet, created_by: @admin, title: "Open", starts_at: 2.days.from_now)
    create(:fleet_event, :open, fleet: @fleet, created_by: @admin, title: "Squadron only",
      starts_at: 3.days.from_now, visibility: "squadron", fleet_squadrons: [squadron])

    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: @fleet.calendar_feed_token}

    assert_includes response.body, "SUMMARY:Open"
    refute_includes response.body, "Squadron only"
  end

  test "GET /fleets/:slug/events.ics includes recently cancelled events with STATUS:CANCELLED" do
    create(:fleet_event, :cancelled,
      fleet: @fleet, created_by: @admin, title: "Scrubbed Op",
      starts_at: 2.days.from_now)
    create(:fleet_event, :open, fleet: @fleet, created_by: @admin, title: "Live Op")

    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: @fleet.calendar_feed_token}

    assert_includes response.body, "Live Op"
    assert_includes response.body, "Scrubbed Op"
    assert_includes response.body, "STATUS:CANCELLED"
  end

  test "GET /fleets/:slug/events.ics drops cancelled events more than a week past their start time" do
    create(:fleet_event, :cancelled,
      fleet: @fleet, created_by: @admin, title: "Old Scrubbed Op",
      starts_at: 10.days.ago)

    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: @fleet.calendar_feed_token}

    refute_includes response.body, "Old Scrubbed Op"
  end

  test "GET /fleets/:slug/events.ics drops events older than the 90-day past horizon" do
    create(:fleet_event, :open,
      fleet: @fleet, created_by: @admin, title: "Ancient Op",
      starts_at: 100.days.ago)
    create(:fleet_event, :open,
      fleet: @fleet, created_by: @admin, title: "Recent Op",
      starts_at: 30.days.ago)

    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: @fleet.calendar_feed_token}

    refute_includes response.body, "Ancient Op"
    assert_includes response.body, "Recent Op"
  end

  test "GET /fleets/:slug/events.ics returns forbidden with invalid token" do
    get "/api/v1/fleets/#{@fleet.slug}/events.ics", params: {token: "wrong"}

    assert_response :forbidden
  end
  test "keeps an old recurring series that still has occurrences ahead" do
    create(:fleet_event, :open, fleet: @fleet, title: "Weekly Op",
      starts_at: 6.months.ago, recurring: true, recurrence_interval: "weekly")

    get "/api/v1/fleets/#{@fleet.slug}/events.ics",
      params: {token: @fleet.calendar_feed_token}

    assert_response :ok
    assert_includes response.body, "Weekly Op"
    assert_includes response.body, "RRULE:FREQ=WEEKLY"
  end

  test "drops a recurring series that ended before the window" do
    create(:fleet_event, :open, fleet: @fleet, title: "Finished Op",
      starts_at: 8.months.ago, recurring: true, recurrence_interval: "weekly",
      recurrence_until: 7.months.ago.to_date)

    get "/api/v1/fleets/#{@fleet.slug}/events.ics",
      params: {token: @fleet.calendar_feed_token}

    assert_response :ok
    refute_includes response.body, "Finished Op"
  end
end
