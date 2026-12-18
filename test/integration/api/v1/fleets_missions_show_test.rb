# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsMissionsShowTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/missions/{slug}" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}
    parameter name: "slug", in: :path, schema: {type: :string}

    get("Show Mission") do
      operationId "fleetMission"
      tags "Missions"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:read"]},
        {OpenId: ["fleet", "fleet:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Missions::MissionExtended
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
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
    Flipper.enable("fleet_mission_builder")
    @admin = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@member])
    @mission = create(:mission, fleet: @fleet, created_by: @admin)
  end

  test "GET /fleets/:slug/missions/:slug returns the mission" do
    sign_in @admin

    assert_api_response :get, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @mission.slug} do
      assert_equal @mission.title, parsed_body["title"]
      assert_kind_of Array, parsed_body["teams"]
    end
  end

  test "GET /fleets/:slug/missions/:slug returns 404 for an unknown mission" do
    sign_in @admin

    assert_api_response :get, 404,
      path_params: {fleetSlug: @fleet.slug, slug: "missing-mission"}
  end

  test "GET /fleets/:slug/missions/:slug with OAuth bearer token" do
    assert_api_response :get, 200,
      path_params: {fleetSlug: @fleet.slug, slug: @mission.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:read"])
  end

  test "GET /fleets/:slug/missions/:slug returns 403 for OAuth token with wrong scope" do
    assert_api_response :get, 403,
      path_params: {fleetSlug: @fleet.slug, slug: @mission.slug},
      headers: oauth_headers_for(@admin, scopes: ["public"])
  end

  test "GET /fleets/:slug/missions/:slug returns 401 when not signed in" do
    assert_api_response :get, 401,
      path_params: {fleetSlug: @fleet.slug, slug: @mission.slug}
  end

  # Keeping a draft off the list is only half of it: a member who learned the
  # slug could otherwise read one straight from this endpoint.
  test "GET /fleets/:slug/missions/:slug hides another author's draft from a member" do
    draft = create(:mission, :draft, fleet: @fleet, created_by: @admin)
    sign_in @member

    assert_api_response :get, 404,
      path_params: {fleetSlug: @fleet.slug, slug: draft.slug}
  end

  test "GET /fleets/:slug/missions/:slug shows an author their own draft" do
    draft = create(:mission, :draft, fleet: @fleet, created_by: @member)
    sign_in @member

    assert_api_response :get, 200,
      path_params: {fleetSlug: @fleet.slug, slug: draft.slug} do
      assert_equal "draft", parsed_body["status"]
    end
  end
end
