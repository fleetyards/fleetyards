# frozen_string_literal: true

require "openapi_helper"

class Api::V1::VehicleLoadoutsUpdateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/vehicles/{vehicle_id}/loadouts/{id}" do
    parameter name: "vehicle_id", in: :path, description: "Vehicle id or serial", schema: {type: :string}
    parameter name: "id", in: :path, description: "Loadout id", schema: {type: :string, format: :uuid}

    put("Update Vehicle Loadout") do
      operationId "updateVehicleLoadout"
      tags "VehicleLoadouts"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::VehicleLoadoutInput

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleLoadout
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
    @user = create(:user)
    @vehicle = create(:vehicle, user: @user, model: create(:model, production_status: "flight-ready"))
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id updates the loadout" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    sign_in @user

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {name: "Updated Loadout", url: "https://erkul.games/loadout/updated123"} do
      assert_equal "Updated Loadout", parsed_body["name"]
    end
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id makes the loadout public" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)
    sign_in @user

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {public: true} do
      assert parsed_body["public"]
    end
    assert loadout.reload.public?
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id returns 404 for missing loadout" do
    sign_in @user

    assert_api_response :put, 404,
      path_params: {vehicle_id: @vehicle.id, id: SecureRandom.uuid},
      body: {name: "x", url: "https://erkul.games/loadout/x"}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id returns 401 when not signed in" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :put, 401,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {name: "x", url: "https://erkul.games/loadout/x"}
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id with OAuth bearer token" do
    loadout = create(:vehicle_loadout, vehicle: @vehicle)

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:write"]),
      body: {name: "Updated Loadout", url: "https://erkul.games/loadout/updated123"}
  end

  def fittable_module(slot)
    model_module = create(:model_module)
    create(:module_hardpoint, model: @vehicle.model, model_module:, slot:)
    @vehicle.update!(model_module_ids: @vehicle.model_module_ids + [model_module.id])
    model_module
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id replaces the fitting" do
    old = fittable_module("hardpoint_module")
    new = fittable_module("hardpoint_module")
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle,
      item_list: [{slot_path: "hardpoint_module", item_type: "ModelModule", item_id: old.id}])
    sign_in @user

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {items: [{slotPath: "hardpoint_module", itemType: "ModelModule", itemId: new.id}]} do
      assert_equal [new.id], parsed_body["items"].pluck("itemId")
    end
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id saves a crafted part" do
    shield = create(:component, component_type: "Shield", category: "shieldgenerator", size: "1")
    create(:hardpoint, parent: @vehicle.model, sc_name: "hardpoint_shield", source: :game_files,
      types: ["Shield"], min_size: 1, max_size: 1, component: shield)
    blueprint = create(:blueprint, craftable: shield)
    create(:blueprint_cost_slot, build: blueprint.build, position: 0)
    create(:blueprint_cost_slot, build: blueprint.build, position: 1)
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle)
    sign_in @user

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {items: [{
        slotPath: "hardpoint_shield",
        itemType: "Component",
        itemId: shield.id,
        crafted: {blueprintId: blueprint.id, qualities: [{position: 1, quality: 250}, {position: 0, quality: 1000}]}
      }]} do
      assert_equal(
        {
          "blueprintId" => blueprint.id,
          "blueprintSlug" => blueprint.slug,
          "qualities" => [{"position" => 0, "quality" => 1000}, {"position" => 1, "quality" => 250}]
        },
        parsed_body["items"].sole["crafted"]
      )
    end
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id refuses crafting a part from another part's recipe" do
    shield = create(:component, component_type: "Shield", category: "shieldgenerator", size: "1")
    create(:hardpoint, parent: @vehicle.model, sc_name: "hardpoint_shield", source: :game_files,
      types: ["Shield"], min_size: 1, max_size: 1, component: shield)
    blueprint = create(:blueprint, :for_component)
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle)
    sign_in @user

    put "/api/v1/vehicles/#{@vehicle.id}/loadouts/#{loadout.id}", as: :json,
      params: {items: [{
        slotPath: "hardpoint_shield",
        itemType: "Component",
        itemId: shield.id,
        crafted: {blueprintId: blueprint.id, qualities: []}
      }]}

    assert_response :bad_request
    assert_empty loadout.reload.items
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id saves the power presets" do
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle)
    sign_in @user

    presets = [{name: "Dogfight", scm: [{portPath: "hardpoint_Shield_Generator_Left", pips: 3}], nav: []}]

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {powerPresets: presets} do
      assert_equal presets.map(&:deep_stringify_keys), parsed_body["powerPresets"]
    end
    assert_equal "hardpoint_Shield_Generator_Left", loadout.reload.power_presets.sole["scm"].sole["port_path"]
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id deletes the last power preset" do
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle,
      power_presets: [{name: "Dogfight", scm: [], nav: []}])
    sign_in @user

    assert_api_response :put, 200,
      path_params: {vehicle_id: @vehicle.id, id: loadout.id},
      body: {powerPresets: []} do
      assert_empty parsed_body["powerPresets"]
    end
    assert_empty loadout.reload.power_presets
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id refuses two power presets of one name" do
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle)
    sign_in @user

    put "/api/v1/vehicles/#{@vehicle.id}/loadouts/#{loadout.id}", as: :json,
      params: {powerPresets: [{name: "A", scm: [], nav: []}, {name: "a", scm: [], nav: []}]}

    assert_response :bad_request
    assert_empty loadout.reload.power_presets
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id keeps the kind it was created with" do
    loadout = create(:vehicle_loadout, :fleetyards, vehicle: @vehicle)
    sign_in @user

    put "/api/v1/vehicles/#{@vehicle.id}/loadouts/#{loadout.id}", as: :json,
      params: {kind: "link", url: "https://erkul.games/loadout/x"}

    assert_response :bad_request
    assert loadout.reload.kind_fleetyards?
  end

  test "PUT /vehicles/:vehicle_id/loadouts/:id returns 403 for a system loadout" do
    loadout = create(:vehicle_loadout, :system, model: @vehicle.model, name: "Wikelo Special")
    sign_in @user

    assert_api_response :put, 403, path_params: {vehicle_id: @vehicle.id, id: loadout.id}, body: {name: "Mine"}
    assert_equal "Wikelo Special", loadout.reload.name
  end
end
