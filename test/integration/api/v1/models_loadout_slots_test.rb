# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsLoadoutSlotsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}/loadout-slots" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model Loadout Slots") do
      operationId "modelLoadoutSlots"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Loadouts::LoadoutSlotList
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @model = create(:model)
    @gun = create(:component, name: "Stock Gun", component_type: "WeaponGun", category: "weapons", size: "3", sc_key: "stock_gun_s3")
    @gun.holo.attach(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "holo.glb")
    @gun.holo_textured.attach(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "holo_textured.glb")
    mount = create(:component, name: "Stock Mount", component_type: "Turret", category: "weapon_mounts", size: "3")
    create(:hardpoint, parent: mount, sc_name: "hardpoint_class_2", source: :game_files,
      types: ["WeaponGun"], min_size: 2, max_size: 3)

    nose = create(:hardpoint, parent: @model, sc_name: "hardpoint_gun_nose", source: :game_files,
      types: %w[Turret WeaponGun], min_size: 3, max_size: 3, component: mount, flags: ["uneditable"])
    create(:hardpoint, parent: nose, sc_name: "hardpoint_class_2", source: :game_files, component: @gun)
    create(:hardpoint, parent: @model, sc_name: "hardpoint_door", source: :game_files,
      component: create(:component, component_type: "Door", category: "doors", size: "1"))
  end

  test "GET /models/:slug/loadout-slots returns the slots a player fits, with what sits below" do
    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      nose = parsed_body.sole

      assert_equal "hardpoint_gun_nose", nose["name"]
      assert_equal "Stock Mount", nose.dig("stock", "name")
      assert_not nose["editable"]

      gun_port = nose["slots"].sole
      assert_equal ["WeaponGun"], gun_port["types"]
      assert_equal [2, 3], [gun_port["minSize"], gun_port["maxSize"]]
      assert_equal "Stock Gun", gun_port.dig("stock", "name")
      assert_equal "stock_gun_s3", gun_port.dig("stock", "scKey")
      assert_match(/holo\.glb/, gun_port.dig("stock", "holoUrl"))
      assert_match(/holo_textured\.glb/, gun_port.dig("stock", "holoTexturedUrl"))
      assert_not nose["stock"].key?("holoUrl")
      assert gun_port["editable"]
    end
  end

  test "GET /models/:slug/loadout-slots returns a mining ship's ore pod slots" do
    pod = create(:component, name: "MISC Ore Pod", component_type: "Container", component_sub_type: "Cargo", category: "ore_pods", size: "1")
    create(:hardpoint, parent: @model, sc_name: "hardpoint_mining_pod_1", source: :game_files, category: "ore_pods",
      types: ["Container"], min_size: 1, max_size: 1, component: pod, flags: ["editable"])

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      pod_slot = parsed_body.find { |slot| slot["name"] == "hardpoint_mining_pod_1" }

      assert_equal "MISC Ore Pod", pod_slot.dig("stock", "name")
      assert pod_slot["editable"]
    end
  end

  # A modular hull its build ships bare: the slot is still there for the module
  # a loadout fits, and the holo draws that module in it.
  test "GET /models/:slug/loadout-slots returns an empty module slot" do
    create(:hardpoint, parent: @model, sc_name: "hardpoint_module", source: :game_files,
      types: ["Module"], min_size: 3, max_size: 3, flags: ["editable"])

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      bay = parsed_body.find { |slot| slot["name"] == "hardpoint_module" }

      assert_equal "module", bay&.dig("category")
      assert_nil bay["stock"]
    end
  end

  test "GET /models/:slug/loadout-slots names the vehicle docked at a port, with its slots below" do
    bridge = create(:model, name: "Command Module", hidden: true)
    plant = create(:component, name: "Bridge Plant", component_type: "PowerPlant", category: "powerplant", size: "1")
    create(:hardpoint, parent: bridge, sc_name: "hardpoint_power_plant", source: :game_files, types: ["PowerPlant"],
      min_size: 1, max_size: 1, component: plant, flags: ["editable"])
    @model.update!(command_module: bridge)
    create(:hardpoint, parent: @model, sc_name: "hardpoint_docking_module", source: :game_files, types: [],
      flags: ["uneditable", "dockingport4"])

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      dock = parsed_body.find { |slot| slot["name"] == "hardpoint_docking_module" }

      assert_equal({"name" => "Command Module", "slug" => bridge.slug}, dock["docked"])
      assert_not dock["editable"]
      assert_equal "Bridge Plant", dock["slots"].sole.dig("stock", "name")
    end
  end

  test "GET /models/:slug/loadout-slots says which parts a recipe makes" do
    create(:blueprint, craftable: @gun)

    assert_api_response :get, 200, path_params: {slug: @model.slug} do
      nose = parsed_body.sole

      assert nose.dig("slots", 0, "stock", "craftable")
      assert_equal false, nose.dig("stock", "craftable")
    end
  end

  test "GET /models/:slug/loadout-slots returns 404 for unknown model" do
    assert_api_response :get, 404, path_params: {slug: "unknown-model"}
  end
end
