# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ComponentsPortsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/components/ports" do
    get("The ports of the given parts, in each part's own frame") do
      operationId "componentPorts"
      tags "Components"
      produces "application/json"

      parameter name: "scKeys", in: :query, schema: {type: :array, items: {type: :string}, maxItems: 100}, style: :form, explode: true, required: true,
        description: "Game-file keys of the parts, any case"

      response(200, "the asked-for parts that carry ports") do
        schema ::V1::Schemas::ComponentPortsIndex
      end
    end
  end

  setup do
    @turret = create(:component, sc_key: "AEGS_Hammerhead_GS_SCItem_Turret_Rear", hardpoint_transforms: {
      "ports" => [
        {"name" => "turret_left", "parent" => nil, "position" => [0.5, 0.0, 0.2], "rotation" => [0, 0, 0, 1],
         "editable" => true, "types" => [{"type" => "WeaponGun", "subTypes" => "Gun"}], "defaultItem" => ""},
        {"name" => "turret_right", "parent" => nil, "position" => [-0.5, 0.0, 0.2], "rotation" => [0, 0, 0, 1],
         "editable" => true, "types" => [{"type" => "WeaponGun", "subTypes" => "Gun"}], "defaultItem" => ""}
      ]
    })
  end

  test "GET /components/ports lists each asked-for part's own ports" do
    assert_api_response :get, 200, params: {scKeys: ["aegs_hammerhead_gs_scitem_turret_rear"]} do
      assert_equal 1, parsed_body.size

      turret = parsed_body.first

      assert_equal "aegs_hammerhead_gs_scitem_turret_rear", turret["scKey"]
      assert_equal %w[turret_left turret_right], turret["ports"].pluck("name")
      assert_equal [0.5, 0.0, 0.2], turret["ports"].first["position"]
      assert turret["ports"].first["editable"]
    end
  end

  test "GET /components/ports leaves out parts without ports of their own" do
    create(:component, sc_key: "mrck_s04_misc_starlancer")
    create(:component, sc_key: "cargo_module_only_grids", hardpoint_transforms: {"ports" => [], "cargo_grids" => []})

    assert_api_response :get, 200, params: {scKeys: ["mrck_s04_misc_starlancer", "cargo_module_only_grids", "no_such_part"]} do
      assert_empty parsed_body
    end
  end
end
