# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetAwardTracksTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/award-tracks"
  MEMBER_PATH = "/fleets/{fleetSlug}/award-tracks/{id}"
  MOVE_PATH = "/fleets/{fleetSlug}/award-tracks/{id}/move"

  SECURITY_READ = [
    {SessionCookie: []},
    {Oauth2: ["fleet", "fleet:read"]},
    {OpenId: ["fleet", "fleet:read"]}
  ].freeze

  SECURITY_WRITE = [
    {SessionCookie: []},
    {Oauth2: ["fleet", "fleet:write"]},
    {OpenId: ["fleet", "fleet:write"]}
  ].freeze

  api_path COLLECTION_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"

    get("Fleet Award Tracks") do
      operationId "fleetAwardTracks"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - the fleet's rank tracks in its order") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardTracksList
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Create Fleet Award Track") do
      operationId "createFleetAwardTrack"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardTrackInput

      response(201, "successful") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardTrack
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MEMBER_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Update Fleet Award Track") do
      operationId "updateFleetAwardTrack"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardTrackInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardTrack
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Delete Fleet Award Track") do
      operationId "destroyFleetAwardTrack"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_WRITE

      response(204, "successful - the track and every rank on it")

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MOVE_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Move Fleet Award Track") do
      operationId "moveFleetAwardTrack"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardMoveInput

      response(204, "successful")

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_awards")
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@member])
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  test "GET tracks lists them in the fleet's order" do
    create(:fleet_award_track, fleet: @fleet, name: "Navy")
    create(:fleet_award_track, fleet: @fleet, name: "Marines")

    sign_in @member
    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      assert_equal %w[Navy Marines], parsed_body["items"].map { |item| item["name"] }
    end
  end

  test "POST tracks lets an officer add one" do
    sign_in @officer

    assert_api_response :post, 201, path_params: {fleetSlug: @fleet.slug}, body: {name: "Industry"} do
      assert_equal "Industry", parsed_body["name"]
    end
  end

  test "POST tracks refuses a name the fleet already uses" do
    create(:fleet_award_track, fleet: @fleet, name: "Navy")

    sign_in @officer
    assert_api_response :post, 400, path_params: {fleetSlug: @fleet.slug}, body: {name: "navy"}
  end

  test "POST tracks refuses a plain member" do
    sign_in @member

    assert_api_response :post, 403, path_params: {fleetSlug: @fleet.slug}, body: {name: "Navy"}
  end

  test "PUT track renames it" do
    track = create(:fleet_award_track, fleet: @fleet, name: "Navy")

    sign_in @officer
    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: track.id},
      body: {name: "UEE Navy"} do
      assert_equal "UEE Navy", parsed_body["name"]
    end
  end

  test "DELETE track takes its ranks with it" do
    track = create(:fleet_award_track, fleet: @fleet)
    rank = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track)

    sign_in @officer
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: track.id}

    refute FleetAward.exists?(rank.id)
  end

  test "PUT move reorders the tracks" do
    navy = create(:fleet_award_track, fleet: @fleet, name: "Navy")
    marines = create(:fleet_award_track, fleet: @fleet, name: "Marines")

    sign_in @officer
    assert_api_response :put, 204, api_path: MOVE_PATH, path_params: {fleetSlug: @fleet.slug, id: marines.id},
      body: {position: 0}

    assert_equal [marines, navy], @fleet.fleet_award_tracks.reload.to_a
  end
end
