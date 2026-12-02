# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetTaskForceVehiclesTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/task-forces/{fleetTaskForceSlug}/vehicles"
  MEMBER_PATH = "/fleets/{fleetSlug}/task-forces/{fleetTaskForceSlug}/vehicles/{id}"
  ACCEPT_PATH = "/fleets/{fleetSlug}/task-forces/{fleetTaskForceSlug}/vehicles/{id}/accept"

  SECURITY_WRITE = [
    {SessionCookie: []},
    {Oauth2: ["fleet", "fleet:write"]},
    {OpenId: ["fleet", "fleet:write"]}
  ].freeze

  api_path COLLECTION_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetTaskForceSlug", in: :path, schema: {type: :string}, description: "Task Force slug"

    post("Station a ship with a Fleet Task Force") do
      operationId "createFleetTaskForceVehicle"
      tags "FleetTaskForces"
      description "The owner's own ship is stationed at once; an officer naming a member's ship asks the owner for it."
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetTaskForceVehicleCreateInput

      response(201, "created") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForceVehicle
      end

      response(400, "bad request - the ship is not shared with the fleet or already stationed") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden - only the owner or an officer may name a ship") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found - neither the caller's ship nor one the fleet can see") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MEMBER_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetTaskForceSlug", in: :path, schema: {type: :string}, description: "Task Force slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Set a stationed ship's readiness") do
      operationId "updateFleetTaskForceVehicle"
      tags "FleetTaskForces"
      description "Ready, in reserve or in drydock. The owner or an officer sets it."
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetTaskForceVehicleUpdateInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForceVehicle
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden - neither the owner nor an officer, or the ship is not stationed yet") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Withdraw a ship from a Fleet Task Force") do
      operationId "destroyFleetTaskForceVehicle"
      tags "FleetTaskForces"
      description "Withdraws a stationed ship, declines a request or takes a request back."
      produces "application/json"
      security SECURITY_WRITE

      response(204, "successful")

      response(403, "forbidden - neither the owner nor an officer") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path ACCEPT_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetTaskForceSlug", in: :path, schema: {type: :string}, description: "Task Force slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Accept a request for a ship") do
      operationId "acceptFleetTaskForceVehicle"
      tags "FleetTaskForces"
      produces "application/json"
      security SECURITY_WRITE

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::TaskForces::FleetTaskForceVehicle
      end

      response(403, "forbidden - only the owner answers a request") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_task_forces")
    @officer = create(:user)
    @owner = create(:user)
    @other = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@owner, @other])
    @task_force = create(:fleet_task_force, fleet: @fleet)
    @vehicle = create(:vehicle, user: @owner)
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle: @vehicle)
  end

  teardown do
    Flipper.disable("fleet_task_forces")
  end

  def collection_params
    {fleetSlug: @fleet.slug, fleetTaskForceSlug: @task_force.slug}
  end

  def requested_entry
    create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle, status: "requested",
      requested_by: @fleet.fleet_memberships.find_by!(user: @officer))
  end

  test "POST stations the owner's own ship at once" do
    sign_in @owner

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: @vehicle.id} do
      assert_equal "accepted", parsed_body["status"]
      assert_equal @owner.username, parsed_body.dig("owner", "username")
      assert parsed_body["acceptedAt"].present?
    end
  end

  test "POST by an officer asks the owner for the ship" do
    sign_in @officer

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: @vehicle.id} do
      assert_equal "requested", parsed_body["status"]
      assert_equal @officer.username, parsed_body["requestedByUsername"]
    end

    assert Notification.exists?(user: @owner, notification_type: "fleet_task_force_ship_requested")
  end

  test "POST refuses a member naming somebody else's ship" do
    sign_in @other

    assert_api_response :post, 403, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: @vehicle.id}
  end

  test "POST refuses a ship another Task Force of the fleet already holds" do
    create(:fleet_task_force_vehicle, fleet_task_force: create(:fleet_task_force, fleet: @fleet), vehicle: @vehicle)

    sign_in @owner
    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: @vehicle.id}
  end

  test "POST refuses a ship the fleet cannot see" do
    hidden = create(:vehicle, user: @owner)

    sign_in @owner
    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: hidden.id}
  end

  test "POST by an officer cannot find a ship the fleet cannot see" do
    hidden = create(:vehicle, user: @owner)

    sign_in @officer
    assert_api_response :post, 404, api_path: COLLECTION_PATH, path_params: collection_params,
      body: {vehicleId: hidden.id}
  end

  test "PUT accept stations a requested ship when its owner says yes" do
    entry = requested_entry

    sign_in @owner
    assert_api_response :put, 200, api_path: ACCEPT_PATH, path_params: collection_params.merge(id: entry.id) do
      assert_equal "accepted", parsed_body["status"]
    end

    assert Notification.exists?(user: @officer, notification_type: "fleet_task_force_ship_accepted")
  end

  test "PUT accept refuses the officer who asked" do
    entry = requested_entry

    sign_in @officer
    assert_api_response :put, 403, api_path: ACCEPT_PATH, path_params: collection_params.merge(id: entry.id)

    assert entry.reload.requested?
  end

  test "PUT lets the owner put their ship in drydock" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @owner
    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id),
      body: {readiness: "drydock"} do
      assert_equal "drydock", parsed_body["readiness"]
    end
  end

  test "PUT lets an officer hold a ship in reserve" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @officer
    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id),
      body: {readiness: "reserve"}

    assert_equal "reserve", entry.reload.readiness
  end

  test "PUT refuses another member" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @other
    assert_api_response :put, 403, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id),
      body: {readiness: "drydock"}

    assert_equal "ready", entry.reload.readiness
  end

  test "PUT refuses a ship that is only asked for" do
    entry = requested_entry

    sign_in @owner
    assert_api_response :put, 403, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id),
      body: {readiness: "reserve"}
  end

  test "DELETE lets the owner withdraw their ship" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @owner
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id)

    refute FleetTaskForceVehicle.exists?(entry.id)
  end

  test "DELETE lets the owner decline a request" do
    entry = requested_entry

    sign_in @owner
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id)

    refute FleetTaskForceVehicle.exists?(entry.id)
  end

  test "DELETE lets an officer take a ship out" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @officer
    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id)
  end

  test "DELETE refuses another member" do
    entry = create(:fleet_task_force_vehicle, fleet_task_force: @task_force, vehicle: @vehicle)

    sign_in @other
    assert_api_response :delete, 403, api_path: MEMBER_PATH, path_params: collection_params.merge(id: entry.id)

    assert FleetTaskForceVehicle.exists?(entry.id)
  end
end
