# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetTaskForcesTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/task-forces"
  MEMBER_PATH = "/fleets/{fleetSlug}/task-forces/{slug}"
  MOVE_PATH = "/fleets/{fleetSlug}/task-forces/{slug}/move"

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

    get("Fleet Task Forces") do
      operationId "fleetTaskForces"
      tags "FleetTaskForces"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - every Task Force in the fleet's order, with its ships") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForcesList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden - not a member, or Task Forces are not available to the fleet") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Create Fleet Task Force") do
      operationId "createFleetTaskForce"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetTaskForceInput

      response(201, "created") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForce
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden - only officers arrange Task Forces") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MEMBER_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Task Force slug"

    get("Fleet Task Force") do
      operationId "fleetTaskForce"
      tags "FleetTaskForces"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForce
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    put("Update Fleet Task Force") do
      operationId "updateFleetTaskForce"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetTaskForceInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForce
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Delete Fleet Task Force") do
      operationId "destroyFleetTaskForce"
      tags "FleetTaskForces"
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
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Task Force slug"

    put("Move Fleet Task Force") do
      operationId "moveFleetTaskForce"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetTaskForceMoveInput

      response(204, "successful")

      response(403, "forbidden - a member does not arrange the list") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_task_forces")
    @admin = create(:user)
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], officers: [@officer], members: [@member])
    @system = create(:location, name: "Nyx", kind: "system")
    @station = create(:location, name: "Levski", kind: "station", system: @system, parent: @system)
  end

  teardown do
    Flipper.disable("fleet_task_forces")
  end

  def stationed_vehicle(task_force, user)
    vehicle = create(:vehicle, user:)
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle:)
    create(:fleet_task_force_vehicle, fleet_task_force: task_force, vehicle:)
  end

  test "GET task forces shows a member each one with its home system and ships" do
    task_force = create(:fleet_task_force, fleet: @fleet, name: "Levski Vanguard", home_location: @station)
    stationed_vehicle(task_force, @officer)
    create(:fleet_task_force, fleet: @fleet, name: "Crusader Picket")

    sign_in @member
    assert_api_response :get, 200, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug} do
      assert_equal ["Levski Vanguard", "Crusader Picket"], parsed_body["items"].map { |item| item["name"] }

      first = parsed_body["items"].first
      assert_equal "Levski", first.dig("homeLocation", "name")
      assert_equal "Nyx", first.dig("homeSystem", "name")
      assert_equal [@officer.username], first["vehicles"].map { |entry| entry.dig("owner", "username") }
      assert_equal ["accepted"], first["vehicles"].map { |entry| entry["status"] }
    end
  end

  test "GET task forces is refused to somebody outside the fleet" do
    sign_in create(:user)

    get "/api/v1/fleets/#{@fleet.slug}/task-forces"

    assert_includes [403, 404], response.status
  end

  test "GET task forces is refused while the fleet does not have the feature" do
    Flipper.disable("fleet_task_forces")

    sign_in @member
    assert_api_response :get, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug}
  end

  test "GET a task force shows it by its slug" do
    task_force = create(:fleet_task_force, fleet: @fleet, name: "Levski Vanguard")

    sign_in @member
    assert_api_response :get, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug} do
      assert_equal task_force.id, parsed_body["id"]
    end
  end

  test "POST task forces lets an officer station one in a system" do
    sign_in @officer

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {name: "Levski Vanguard", shortDescription: "On call in Nyx", homeLocationId: @station.id} do
      assert_equal "levski-vanguard", parsed_body["slug"]
      assert_equal "Nyx", parsed_body.dig("homeSystem", "name")
      assert_equal [], parsed_body["vehicles"]
    end
  end

  test "POST task forces lets an admin create one through fleet:manage" do
    sign_in @admin

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {name: "Ruin Station Watch"}
  end

  test "POST task forces refuses a plain member" do
    sign_in @member

    assert_api_response :post, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {name: "Mine"}
  end

  test "POST task forces refuses a name the fleet already uses" do
    create(:fleet_task_force, fleet: @fleet, name: "Levski Vanguard")

    sign_in @officer
    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {name: "levski vanguard"}
  end

  test "POST task forces refuses a home that is no place on the starmap" do
    sign_in @officer

    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {name: "Nowhere", homeLocationId: SecureRandom.uuid}
  end

  test "PUT a task force moves it to another home" do
    task_force = create(:fleet_task_force, fleet: @fleet, home_location: @station)
    stanton = create(:location, name: "Stanton", kind: "system")

    sign_in @officer
    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug},
      body: {homeLocationId: stanton.id} do
      assert_equal "Stanton", parsed_body.dig("homeSystem", "name")
    end
  end

  test "PUT a task force refuses a plain member" do
    task_force = create(:fleet_task_force, fleet: @fleet)

    sign_in @member
    assert_api_response :put, 403, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug},
      body: {name: "Renamed"}
  end

  test "DELETE a task force takes its ships out with it" do
    task_force = create(:fleet_task_force, fleet: @fleet)
    entry = stationed_vehicle(task_force, @member)

    sign_in @officer
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug}

    refute FleetTaskForce.exists?(task_force.id)
    refute FleetTaskForceVehicle.exists?(entry.id)
    assert Vehicle.exists?(entry.vehicle_id)
  end

  test "DELETE a task force refuses a plain member" do
    task_force = create(:fleet_task_force, fleet: @fleet)

    sign_in @member
    assert_api_response :delete, 403, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug}
  end

  test "PUT move puts a task force at the front" do
    first = create(:fleet_task_force, fleet: @fleet, name: "Alpha")
    create(:fleet_task_force, fleet: @fleet, name: "Bravo")
    third = create(:fleet_task_force, fleet: @fleet, name: "Charlie")

    sign_in @officer
    assert_api_response :put, 204, api_path: MOVE_PATH, path_params: {fleetSlug: @fleet.slug, slug: third.slug},
      body: {position: 0}

    assert_equal %w[Charlie Alpha Bravo], @fleet.fleet_task_forces.reload.map(&:name)
    assert_equal first, @fleet.fleet_task_forces.second
  end

  test "PUT move refuses a plain member" do
    task_force = create(:fleet_task_force, fleet: @fleet)

    sign_in @member
    assert_api_response :put, 403, api_path: MOVE_PATH, path_params: {fleetSlug: @fleet.slug, slug: task_force.slug},
      body: {position: 0}
  end
end
