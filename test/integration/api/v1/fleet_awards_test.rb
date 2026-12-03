# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetAwardsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/awards"
  MEMBER_PATH = "/fleets/{fleetSlug}/awards/{id}"
  MOVE_PATH = "/fleets/{fleetSlug}/awards/{id}/move"
  CATALOGUE_PATH = "/fleets/{fleetSlug}/awards/catalogue"
  ADOPT_PATH = "/fleets/{fleetSlug}/awards/adopt"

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

    get("Fleet Awards") do
      operationId "fleetAwards"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - every award of the fleet, by kind and in each list's order") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardsList
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Create Fleet Award") do
      operationId "createFleetAward"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardCreateInput

      response(201, "successful") do
        schema ::V1::Schemas::Fleets::Awards::FleetAward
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

    put("Update Fleet Award") do
      operationId "updateFleetAward"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardUpdateInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Awards::FleetAward
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Delete Fleet Award") do
      operationId "destroyFleetAward"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_WRITE

      response(204, "successful")

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MOVE_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Move Fleet Award") do
      operationId "moveFleetAward"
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

  api_path CATALOGUE_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"

    get("Fleet Award Catalogue") do
      operationId "fleetAwardCatalogue"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - the built-in awards and rank tracks in the reader's language, marking what the fleet has adopted") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardCatalogue
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path ADOPT_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"

    post("Adopt Fleet Awards") do
      operationId "adoptFleetAwards"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetAwardAdoptInput

      response(200, "successful - every award of the fleet after the copy") do
        schema ::V1::Schemas::Fleets::Awards::FleetAwardsList
      end

      response(400, "bad request - a key the catalogue does not have") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_awards")
    @admin = create(:user)
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], officers: [@officer], members: [@member])
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  test "GET awards shows a member every award" do
    create(:fleet_award, fleet: @fleet, name: "Combat Medic", symbol: "kit-medical")
    create(:fleet_award, :rank, fleet: @fleet, name: "Cadet")

    sign_in @member
    assert_api_response :get, 200, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug} do
      assert_equal ["Combat Medic", "Cadet"], parsed_body["items"].map { |item| item["name"] }
      assert_equal "kit-medical", parsed_body["items"].first["symbol"]
    end
  end

  test "GET awards is refused while the feature is off" do
    Flipper.disable("fleet_awards")

    sign_in @member
    assert_api_response :get, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug}
  end

  test "POST awards lets an officer define a qualification" do
    sign_in @officer

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {kind: "qualification", name: "Capital Ship Helmsman", symbol: "idris", color: "#428bca"} do
      assert_equal "qualification", parsed_body["kind"]
      assert_equal "idris", parsed_body["symbol"]
      assert_nil parsed_body["trackId"]
    end
  end

  test "POST awards puts a rank on its track" do
    track = create(:fleet_award_track, fleet: @fleet)

    sign_in @officer
    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {kind: "rank", trackId: track.id, name: "Ensign"} do
      assert_equal track.id, parsed_body["trackId"]
    end
  end

  test "POST awards refuses a rank without a track" do
    sign_in @officer

    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug}, body: {kind: "rank", name: "Ensign"}
  end

  test "POST awards refuses a plain member" do
    sign_in @member

    assert_api_response :post, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug}, body: {kind: "commendation", name: "Ace"}
  end

  test "PUT award renames it and leaves its kind alone" do
    award = create(:fleet_award, fleet: @fleet, name: "Medic")

    sign_in @officer
    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: award.id},
      body: {name: "Combat Medic", symbol: "kit-medical"} do
      assert_equal "Combat Medic", parsed_body["name"]
      assert_equal "qualification", parsed_body["kind"]
    end
  end

  test "PUT award refuses a symbol outside the list" do
    award = create(:fleet_award, fleet: @fleet)

    sign_in @officer
    put "/api/v1/fleets/#{@fleet.slug}/awards/#{award.id}", params: {symbol: "poo"}, as: :json

    assert_response :bad_request
  end

  test "DELETE award removes it" do
    award = create(:fleet_award, fleet: @fleet)

    sign_in @officer
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: award.id}

    refute FleetAward.exists?(award.id)
  end

  test "PUT move reorders an award within its own list" do
    first = create(:fleet_award, fleet: @fleet, name: "First")
    second = create(:fleet_award, fleet: @fleet, name: "Second")

    sign_in @officer
    assert_api_response :put, 204, api_path: MOVE_PATH, path_params: {fleetSlug: @fleet.slug, id: second.id},
      body: {position: 0}

    assert_equal [second, first], @fleet.fleet_awards.where(kind: "qualification").order(:rank).to_a
  end

  test "GET catalogue marks what the fleet has adopted" do
    FleetAwardCatalogue.adopt!(@fleet, %w[ace navy])

    sign_in @officer
    assert_api_response :get, 200, api_path: CATALOGUE_PATH, path_params: {fleetSlug: @fleet.slug} do
      awards = parsed_body["awards"].index_by { |award| award["key"] }
      tracks = parsed_body["tracks"].index_by { |track| track["key"] }

      assert awards["ace"]["adopted"]
      refute awards["combat_medic"]["adopted"]
      assert tracks["navy"]["adopted"]
      assert_equal "valkyrie", awards["dropship_pilot"]["symbol"]
      assert_equal "Cadet", tracks["navy"]["steps"].first
    end
  end

  test "GET catalogue is for those who define awards" do
    sign_in @member

    assert_api_response :get, 403, api_path: CATALOGUE_PATH, path_params: {fleetSlug: @fleet.slug}
  end

  test "POST adopt copies awards and tracks into the fleet" do
    sign_in @officer

    assert_api_response :post, 200, api_path: ADOPT_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {keys: %w[dropship_pilot cargo]} do
      names = parsed_body["items"].map { |item| item["name"] }

      assert_includes names, "Dropship Pilot"
      assert_includes names, "Quartermaster"
    end

    assert_equal ["Cargo"], @fleet.fleet_award_tracks.pluck(:name)
  end

  test "POST adopt refuses a key the catalogue does not have" do
    sign_in @officer

    assert_api_response :post, 400, api_path: ADOPT_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {keys: %w[warp_drive]}
  end
end
