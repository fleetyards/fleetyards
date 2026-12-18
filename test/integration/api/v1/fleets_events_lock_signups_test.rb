# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsEventsLockSignupsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/events/{slug}/lock-signups" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}
    parameter name: "slug", in: :path, schema: {type: :string}

    put("Lock Signups") do
      operationId "lockFleetEventSignups"
      tags "Fleet Events"
      produces "application/json"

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
  end

  test "PUT /fleets/:slug/events/:slug/lock-signups transitions to locked" do
    fleet_event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    sign_in @admin

    assert_api_response :put, 200, path_params: {fleetSlug: @fleet.slug, slug: fleet_event.slug} do
      assert_equal "locked", parsed_body["status"]
    end
  end

  test "PUT /fleets/:slug/events/:slug/lock-signups with OAuth bearer token" do
    fleet_event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    assert_api_response :put, 200,
      path_params: {fleetSlug: @fleet.slug, slug: fleet_event.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"])
  end

  test "PUT /fleets/:slug/events/:slug/lock-signups returns 403 for OAuth token with wrong scope" do
    fleet_event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    assert_api_response :put, 403,
      path_params: {fleetSlug: @fleet.slug, slug: fleet_event.slug},
      headers: oauth_headers_for(@admin, scopes: ["public"])
  end

  test "PUT /fleets/:slug/events/:slug/lock-signups returns 401 when not signed in" do
    fleet_event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)

    assert_api_response :put, 401, path_params: {fleetSlug: @fleet.slug, slug: fleet_event.slug}
  end
end
