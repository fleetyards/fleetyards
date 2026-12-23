# frozen_string_literal: true

require "openapi_helper"

class Api::V1::SquadEventsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["game:live"]},
    {OpenId: ["game:live"]}
  ].freeze

  api_path "/squads/events" do
    get("Events the user is confirmed for that are running or about to start") do
      operationId "squadEvents"
      tags "Squads"
      produces "application/json"
      security SECURITY

      response(200, "successful") do
        schema ::V1::Schemas::Squads::SquadEventsList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "insufficient scope") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/squads/events/{id}/members" do
    post("Join the squad of an event") do
      operationId "joinSquadEvent"
      tags "Squads"
      produces "application/json"
      security SECURITY

      parameter name: :id, in: :path, schema: {type: :string, format: :uuid}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::Squads::Squad
      end

      response(404, "not open, or the user is not confirmed for it") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Squad.reset!
    @user = create(:user)
    @other = create(:user)
    @fleet = create(:fleet, admins: [@user], members: [@other])
    Flipper.enable_actor("fleet_mission_builder", @fleet)
  end

  teardown do
    Squad.reset!
  end

  def headers(user = @user, scopes: "game:live")
    oauth_headers_for(user, scopes:)
  end

  def event(starts_at: 10.minutes.from_now, status: "open", **)
    create(:fleet_event, fleet: @fleet, starts_at:, status:, **)
  end

  def sign_up(event, user = @user, status: "confirmed", occurrence_date: nil)
    membership = @fleet.fleet_memberships.find_by!(user:)
    create(:fleet_event_signup, fleet_event: event, fleet_event_slot: nil,
      fleet_membership: membership, status:, occurrence_date:)
  end

  def listed(user = @user)
    assert_api_response :get, 200, headers: headers(user)
    parsed_body
  end

  test "GET lists an event about to start" do
    starting = event
    sign_up(starting)

    entry = listed.sole
    assert_equal starting.id, entry["id"]
    assert_nil entry["occurrenceDate"]
    assert_equal @fleet.slug, entry["fleet"]["slug"]
    assert_equal (starting.starts_at - 15.minutes).to_i, Time.iso8601(entry["opensAt"]).to_i
    assert_equal false, entry["left"]
  end

  test "GET lists a running event until its end, or four hours without one" do
    [[1.hour.ago, 1.hour.from_now, 1], [3.hours.ago, 1.hour.ago, 0], [3.hours.ago, nil, 1], [5.hours.ago, nil, 0]].each do |starts_at, ends_at, count|
      running = event(starts_at:, ends_at:, status: "locked")
      sign_up(running)

      assert_equal count, listed.count { it["id"] == running.id }, "#{starts_at} to #{ends_at}"
    end
  end

  test "GET leaves out signups that are not confirmed" do
    %w[tentative interested pending invited withdrawn].each { sign_up(event, status: it) }

    assert_empty listed
  end

  test "GET leaves out events that are off, archived or far away" do
    %w[draft completed cancelled].each { sign_up(event(status: it)) }
    sign_up(event(archived_at: Time.current))
    sign_up(event(starts_at: 3.hours.from_now))

    assert_empty listed
  end

  test "GET leaves out a fleet without events or one the user has left" do
    sign_up(event)
    Flipper.disable_actor("fleet_mission_builder", @fleet)
    assert_empty listed

    Flipper.enable_actor("fleet_mission_builder", @fleet)
    sign_up(event, @other)
    @fleet.fleet_memberships.find_by!(user: @other).update_columns(discarded_at: Time.current)
    assert_empty listed(@other)
  end

  test "GET lists only the occurrence the user signed up for" do
    travel_to Time.zone.local(2026, 11, 12, 18, 50) do
      weekly = event(starts_at: Time.zone.local(2026, 11, 5, 19), recurring: true, recurrence_interval: "weekly")
      sign_up(weekly, occurrence_date: Date.new(2026, 11, 12))
      sign_up(weekly, @other, occurrence_date: Date.new(2026, 11, 19))

      assert_equal "2026-11-12", listed.sole["occurrenceDate"]
      assert_empty listed(@other)
    end
  end

  test "GET leaves out a skipped and a cancelled occurrence" do
    travel_to Time.zone.local(2026, 11, 12, 18, 50) do
      date = Date.new(2026, 11, 12)
      series = {starts_at: Time.zone.local(2026, 11, 5, 19), recurring: true, recurrence_interval: "weekly"}
      skipped = event(**series)
      sign_up(skipped, occurrence_date: date)
      skipped.skip_occurrence!(date)
      cancelled = event(**series)
      sign_up(cancelled, occurrence_date: date)
      create(:fleet_event_occurrence_state, fleet_event: cancelled, occurrence_date: date, cancelled_at: Time.current)

      assert_empty listed
    end
  end

  test "GET works from a browser session" do
    sign_in @user

    assert_api_response :get, 200
  end

  test "GET needs the game:live scope" do
    assert_api_response :get, 403, headers: headers(scopes: "game:write")
  end

  test "GET needs a user" do
    assert_api_response :get, 401
  end

  test "POST puts everybody of the event in one squad" do
    starting = event
    sign_up(starting)
    sign_up(starting, @other)

    assert_api_response :post, 200, params: {id: starting.id}, headers: headers
    code = parsed_body["code"]
    assert_equal({"id" => starting.id, "title" => starting.title,
                  "endsAt" => (starting.starts_at + 4.hours).utc.iso8601}, parsed_body["event"])

    assert_api_response :post, 200, params: {id: starting.id}, headers: headers(@other)
    assert_equal code, parsed_body["code"]
    assert_equal 2, parsed_body["members"].size
  end

  test "POST is refused before the squad opens and to someone not confirmed" do
    later = event(starts_at: 1.hour.from_now)
    sign_up(later)
    assert_api_response :post, 404, params: {id: later.id}, headers: headers

    starting = event
    sign_up(starting, status: "tentative")
    assert_api_response :post, 404, params: {id: starting.id}, headers: headers
    assert_nil Squad.current_code(@user.id)
  end

  test "leaving is remembered until the user joins again" do
    starting = event
    sign_up(starting)
    squad = Squad.join_event(SquadEvent.for(@user).sole, @user)
    Squad.leave(@user)

    assert_not squad.exists?
    assert listed.sole["left"]

    assert_api_response :post, 200, params: {id: starting.id}, headers: headers
    assert_equal false, listed.sole["left"]
  end

  test "members arriving together end up in one squad" do
    starting = event
    sign_up(starting)
    sign_up(starting, @other)
    entries = [@user, @other].map { [it, SquadEvent.for(it).sole] }

    codes = entries.map { |user, entry| Thread.new { Squad.join_event(entry, user).code } }.map(&:value)

    assert_equal 1, codes.uniq.size
    assert_equal 2, Squad.find(codes.first).member_ids.size
  end
end
