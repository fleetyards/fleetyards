# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ComponentsShowTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/components/{slug}" do
    get("Component detail") do
      operationId "component"
      tags "Components"
      produces "application/json"

      parameter name: :slug, in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::Shared::V1::Schemas::Component
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @component = create(
      :component,
      name: "Bulldog Repeater",
      sc_key: "behr_repeater_s3",
      tags: ["BEHR", "LaserRepeater", "flightReady"],
      required_tags: ["Weapon_Gun"]
    )
  end

  test "GET /components/{slug} returns the component" do
    assert_api_response :get, 200, params: {slug: @component.slug} do
      assert_equal "Bulldog Repeater", parsed_body["name"]
      assert_equal "bulldog-repeater", parsed_body["slug"]
    end
  end

  # The two halves of "what fits where". `tags` was held back while the pushed
  # tree still carried the parser's re-encoded arrays, so this is also
  # the assertion that it is being published at all.
  test "GET /components/{slug} carries both halves of the port match" do
    assert_api_response :get, 200, params: {slug: @component.slug} do
      assert_equal ["BEHR", "LaserRepeater", "flightReady"], parsed_body["tags"]
      assert_equal ["Weapon_Gun"], parsed_body["requiredTags"]
    end
  end

  test "GET /components/{slug} serves a shield controller's face type" do
    controller = create(:component, name: "Quadrant Controller", category: "controller", component_type: "ShieldController",
      type_data: {"face_type" => "quadrant", "max_reallocation" => 1.0, "reconfiguration_cooldown" => 2.5})

    assert_api_response :get, 200, params: {slug: controller.slug} do
      assert_equal "quadrant", parsed_body["typeData"]["faceType"]
      assert_in_delta 2.5, parsed_body["typeData"]["reconfigurationCooldown"]
    end
  end

  test "GET /components/{slug} serves the fuses a relay holds" do
    relay = create(:component, name: "Relay", category: "relay", component_type: "Relay",
      type_data: {"fuses" => {"slots" => 3, "health" => 150.0}})

    assert_api_response :get, 200, params: {slug: relay.slug} do
      assert_equal({"slots" => 3, "health" => 150.0}, parsed_body.dig("typeData", "fuses"))
    end
  end

  test "GET /components/{slug} serves a missile controller's lock capacity" do
    controller = create(:component, name: "Missile Controller", category: "controller", component_type: "MissileController",
      type_data: {"max_armed_missiles" => 4, "launch_cooldown" => 4.0, "lock_angle" => 18.0})

    assert_api_response :get, 200, params: {slug: controller.slug} do
      assert_equal 4, parsed_body["typeData"]["maxArmedMissiles"]
      assert_in_delta 4.0, parsed_body["typeData"]["launchCooldown"]
    end
  end

  test "GET /components/{slug} serves what a countermeasure presents to a seeker" do
    launcher = create(:component, name: "Chaff Launcher", category: "countermeasures",
      type_data: {
        "fire_rate" => 50.0, "max_ammo" => 20,
        "countermeasure" => {
          "kind" => "noise", "lifetime" => 8.0, "spawn_delay" => 1.0,
          "infrared" => {"start" => 30000.0, "end" => 30000.0},
          "electromagnetic" => {"start" => 30000.0, "end" => 30000.0},
          "cross_section" => {"start" => 20000.0, "end" => 20000.0}
        }
      })

    assert_api_response :get, 200, params: {slug: launcher.slug} do
      countermeasure = parsed_body["typeData"]["countermeasure"]

      assert_equal "noise", countermeasure["kind"]
      assert_in_delta 8.0, countermeasure["lifetime"]
      assert_in_delta 20000.0, countermeasure["crossSection"]["start"]
    end
  end

  test "GET /components/{slug} carries the component's own ports" do
    assert_api_response :get, 200, params: {slug: @component.slug} do
      assert parsed_body.key?("hardpoints")
    end
  end

  test "GET /components/{slug} carries what it takes up on a cargo grid" do
    @component.update_with_facts(cargo_dimensions: {x: 0.5, y: 2.4, z: 0.5})

    assert_api_response :get, 200, params: {slug: @component.slug} do
      assert_equal({"x" => 2, "y" => 1, "z" => 1}, parsed_body["gridCells"])
    end
  end

  test "GET /components/{slug} carries its cargo frame once that has a model" do
    frame = create(:cargo_frame)
    @component.update_with_facts(cargo_frame: frame.sc_key)

    with_fragment_caching do
      assert_api_response :get, 200, params: {slug: @component.slug} do
        refute parsed_body.key?("gridFrame")
      end

      frame.holo_textured.attach(io: StringIO.new("glTF"), filename: "holo_textured.glb", content_type: "model/gltf-binary")

      assert_api_response :get, 200, params: {slug: @component.slug} do
        assert_equal "holo_textured.glb", parsed_body.dig("gridFrame", "name")
      end
    end
  end

  test "GET /components/{slug} carries the views and the holos" do
    @component.starboard_view.attach(io: file_fixture("test.png").open, filename: "starboard.png", content_type: "image/png")
    @component.holo.attach(io: StringIO.new("glTF"), filename: "holo.glb", content_type: "model/gltf-binary")
    @component.holo_textured.attach(io: StringIO.new("glTF"), filename: "holo_textured.glb", content_type: "model/gltf-binary")

    assert_api_response :get, 200, params: {slug: @component.slug} do
      assert_equal "starboard.png", parsed_body.dig("media", "starboardView", "name")
      assert_equal "holo.glb", parsed_body.dig("media", "holo", "name")
      assert_equal "holo_textured.glb", parsed_body.dig("media", "holoTextured", "name")
    end
  end

  test "GET /components/{slug} 404s for a slug nobody has" do
    assert_api_response :get, 404, params: {slug: "no-such-component"}
  end
end
