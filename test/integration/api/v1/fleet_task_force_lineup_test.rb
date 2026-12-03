# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetTaskForceLineupTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  SECURITY_WRITE = [{SessionCookie: []}, {Oauth2: ["fleet", "fleet:write"]}, {OpenId: ["fleet", "fleet:write"]}].freeze

  TASK_FORCE = "/fleets/{fleetSlug}/task-forces/{fleetTaskForceSlug}"
  SHIPS_SORT = "#{TASK_FORCE}/ships/sort"
  SHIP = "#{TASK_FORCE}/ships/{id}"
  SLOTS = "#{TASK_FORCE}/slots"
  SLOTS_SORT = "#{TASK_FORCE}/slots/sort"
  SLOT = "#{TASK_FORCE}/slots/{id}"
  CANDIDATES = "#{TASK_FORCE}/slots/{id}/candidates"

  TASK_FORCE_PARAMS = lambda do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetTaskForceSlug", in: :path, schema: {type: :string}, description: "Task Force slug"
  end

  api_path SHIPS_SORT do
    instance_exec(&TASK_FORCE_PARAMS)

    put("Sort the ships of a Fleet Task Force") do
      operationId "sortFleetTaskForceShips"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::SortInput

      response(200, "successful") do
        schema ::V1::Schemas::SuccessResponse
      end

      response(403, "forbidden - only officers arrange Task Forces") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path SHIP do
    instance_exec(&TASK_FORCE_PARAMS)
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Ship id"

    put("Update a ship of a Fleet Task Force") do
      operationId "updateFleetTaskForceShip"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::MissionShipUpdateInput

      response(200, "successful - only the title and description change") do
        schema ::V1::Schemas::Fleets::Missions::MissionShip
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path SLOTS do
    instance_exec(&TASK_FORCE_PARAMS)

    post("Add a slot to a Fleet Task Force") do
      operationId "createFleetTaskForceSlot"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::MissionSlotCreateInput

      response(201, "created") do
        schema ::V1::Schemas::Fleets::Missions::MissionSlot
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found - a ship or team from elsewhere") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path SLOTS_SORT do
    instance_exec(&TASK_FORCE_PARAMS)

    put("Sort the slots of a Fleet Task Force") do
      operationId "sortFleetTaskForceSlots"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::MissionSlotSortInput

      response(200, "successful") do
        schema ::V1::Schemas::SuccessResponse
      end
    end
  end

  api_path SLOT do
    instance_exec(&TASK_FORCE_PARAMS)
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Slot id"

    put("Update a slot of a Fleet Task Force") do
      operationId "updateFleetTaskForceSlot"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::MissionSlotUpdateInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Missions::MissionSlot
      end
    end

    delete("Remove a slot from a Fleet Task Force") do
      operationId "destroyFleetTaskForceSlot"
      tags "FleetTaskForces"
      security SECURITY_WRITE

      response(204, "successful")

      response(400, "bad request - a ship's pilot seat stays") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(404, "not found - a slot of another lineup") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path CANDIDATES do
    instance_exec(&TASK_FORCE_PARAMS)
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, description: "Slot id"

    put("Set who usually flies a seat of a Fleet Task Force") do
      operationId "updateFleetTaskForceSlotCandidates"
      tags "FleetTaskForces"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetSquadronSlotCandidatesInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Missions::MissionSlot
      end

      response(403, "forbidden - only officers arrange Task Forces") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found - somebody outside the fleet") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_task_forces")
    @officer = create(:user)
    @owner = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@owner])
    @task_force = create(:fleet_task_force, fleet: @fleet)
  end

  teardown do
    Flipper.disable("fleet_task_forces")
  end

  def station(user = @owner, task_force: @task_force)
    vehicle = create(:vehicle, user:, model: create(:model, :in_game))
    FleetVehicle.find_or_create_by!(fleet: @fleet, vehicle:)
    create(:fleet_task_force_vehicle, fleet_task_force: task_force, vehicle:)
    task_force.team.mission_ships.find_by!(vehicle:)
  end

  def task_force_params(**extra)
    {fleetSlug: @fleet.slug, fleetTaskForceSlug: @task_force.slug, **extra}
  end

  test "GET a task force shows its lineup with an open pilot seat on each ship" do
    ship = station

    sign_in @owner
    get "/api/v1/fleets/#{@fleet.slug}/task-forces/#{@task_force.slug}"

    assert_response :ok
    assert_equal @task_force.team.id, parsed_body["teamId"]
    assert_equal [ship.id], parsed_body["ships"].map { |entry| entry["id"] }
    assert_equal @owner.username, parsed_body["ships"].first.dig("vehicle", "username")

    pilot = parsed_body["ships"].first["slots"].find { |slot| slot["role"] == "pilot" }
    assert_equal [], pilot["candidates"]
  end

  test "PUT ships/sort orders the lineup" do
    first = station
    second = station(@officer)
    sign_in @officer

    assert_api_response :put, 200, api_path: SHIPS_SORT, path_params: task_force_params, body: {sorting: [second.id, first.id]}
    assert_equal [second.id, first.id], @task_force.team.mission_ships.reload.map(&:id)
  end

  test "PUT ships/sort is refused to a plain member" do
    first = station
    sign_in @owner

    assert_api_response :put, 403, api_path: SHIPS_SORT, path_params: task_force_params, body: {sorting: [first.id]}
  end

  test "PUT a ship renames it but keeps the ship it is" do
    ship = station
    other = create(:vehicle, user: @owner, model: create(:model, :in_game))
    sign_in @officer

    assert_api_response :put, 200, api_path: SHIP, path_params: task_force_params(id: ship.id),
      body: {title: "Flagship", vehicleId: other.id} do
      assert_equal "Flagship", parsed_body["title"]
    end
    assert_equal ship.vehicle_id, ship.reload.vehicle_id
  end

  test "POST slots adds a seat to the team and to a ship" do
    ship = station
    team = @task_force.team
    sign_in @officer

    assert_api_response :post, 201, api_path: SLOTS, path_params: task_force_params,
      body: {slottableType: "MissionTeam", slottableId: team.id, title: "Commander"}
    assert_api_response :post, 201, api_path: SLOTS, path_params: task_force_params,
      body: {slottableType: "MissionShip", slottableId: ship.id, title: "Turret"}
  end

  test "POST slots is not found for a ship of another task force" do
    other = station(task_force: create(:fleet_task_force, fleet: @fleet))
    sign_in @officer

    assert_api_response :post, 404, api_path: SLOTS, path_params: task_force_params,
      body: {slottableType: "MissionShip", slottableId: other.id, title: "Turret"}
  end

  test "PUT slots/sort orders the seats" do
    team = @task_force.team
    first = create(:mission_slot, slottable: team, position: 0)
    second = create(:mission_slot, slottable: team, position: 1)
    sign_in @officer

    assert_api_response :put, 200, api_path: SLOTS_SORT, path_params: task_force_params,
      body: {slottableType: "MissionTeam", slottableId: team.id, sorting: [second.id, first.id]}
    assert_equal [second.id, first.id], team.mission_slots.reload.map(&:id)
  end

  test "PUT and DELETE a seat" do
    slot = create(:mission_slot, slottable: @task_force.team)
    sign_in @officer

    assert_api_response :put, 200, api_path: SLOT, path_params: task_force_params(id: slot.id), body: {title: "Wing"}
    assert_api_response :delete, 204, api_path: SLOT, path_params: task_force_params(id: slot.id)
  end

  test "DELETE refuses a ship's pilot seat" do
    pilot = station.mission_slots.find_by!(role: "pilot")
    sign_in @officer

    assert_api_response :delete, 400, api_path: SLOT, path_params: task_force_params(id: pilot.id)
  end

  test "DELETE is not found for a seat of another task force" do
    other = create(:mission_slot, slottable: create(:fleet_task_force, fleet: @fleet).team)
    sign_in @officer

    assert_api_response :delete, 404, api_path: SLOT, path_params: task_force_params(id: other.id)
  end

  test "PUT candidates lists fleet members as the seat's usual crew, in order" do
    ship = station
    pilot = ship.mission_slots.find_by!(role: "pilot")
    crew = create(:user)
    create(:fleet_membership, :accepted, fleet: @fleet, user: crew)
    sign_in @officer

    assert_api_response :put, 200, api_path: CANDIDATES, path_params: task_force_params(id: pilot.id),
      body: {candidates: [{username: crew.username}, {username: @owner.username}]}

    assert_equal [crew.username, @owner.username], parsed_body["candidates"].map { |entry| entry["username"] }
    assert_nil pilot.mission_slot_candidates.first.fleet_squadron_membership_id
  end

  test "PUT candidates is not found for somebody outside the fleet" do
    pilot = station.mission_slots.find_by!(role: "pilot")
    sign_in @officer

    assert_api_response :put, 404, api_path: CANDIDATES, path_params: task_force_params(id: pilot.id),
      body: {candidates: [{username: create(:user).username}]}
    assert_empty pilot.mission_slot_candidates.reload
  end

  test "PUT candidates is refused to a plain member" do
    pilot = station.mission_slots.find_by!(role: "pilot")
    sign_in @owner

    assert_api_response :put, 403, api_path: CANDIDATES, path_params: task_force_params(id: pilot.id),
      body: {candidates: [{username: @owner.username}]}
  end

  test "a member who leaves the fleet comes off the seats they usually fly" do
    pilot = station.mission_slots.find_by!(role: "pilot")
    crew = create(:user)
    membership = create(:fleet_membership, :accepted, fleet: @fleet, user: crew)
    pilot.mission_slot_candidates.create!(fleet_member: membership, position: 0)

    membership.discard!

    assert_empty pilot.mission_slot_candidates.reload
  end
end
