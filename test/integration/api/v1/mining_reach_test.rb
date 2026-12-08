# frozen_string_literal: true

require "openapi_helper"

class Api::V1::MiningReachTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  ARBOR = {"mining" => {"fracture_power_max" => 2900.0, "module_slots" => 2, "modifiers" => {"resistance" => 25.0}}}.freeze
  ROC_HEAD = {"mining" => {"fracture_power_max" => 0.8}}.freeze

  api_path "/mining-reach" do
    get("Mining reach") do
      operationId "miningReach"
      tags "Ores"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Mining::MiningReach
      end
    end
  end

  setup do
    @mole = create(:model, name: "MOLE")
    arbor = create(:component, name: "Arbor MH2 Mining Laser", size: "2", sc_key: "mining_laser_grin_arbor_s2", type_data: ARBOR)
    create(:hardpoint, parent: @mole, source: :game_files, component: arbor)

    create(:component, name: "Arbor MHV Mining Laser", size: "0", sc_key: "mining_laser_grin_arbor_s0", type_data: ROC_HEAD)
    create(:component, name: "Arbor MH2 Mining Laser", size: "2", sc_key: "mining_laser_s2_template", type_data: ARBOR)
    create(:component, name: "Arbor MH3 Mining Laser", size: "3", sc_key: "mining_laser_grin_arbor_s3", type_data: ARBOR, hidden: true)

    create(:component, name: "Rieger-C3 Module", sc_key: "mining_modules_passive_rieger_mk3",
      type_data: {"mining_module" => true, "activation" => "passive", "fracture_power" => 25.0})
    create(:component, name: "Torrent Module", sc_key: "mining_modules_passive_torrent_mk1",
      type_data: {"mining_module" => true, "activation" => "passive", "modifiers" => {"optimal_charge_rate" => 30.0}})

    rock = create(:deposit_build, name: "Titanium (Ore)", category: "ship", setting: "surface",
      scu_min: 0.47, scu_max: 59.16, mass_min: 86.7, mass_max: 38_240.6, decay_per_mass: 0.2)
    create(:deposit_ore, deposit_build: rock, ore: create(:ore, sc_key: "titanium_ore", name: "Titanium (Ore)"))
  end

  test "GET /mining-reach lists the heads ships and vehicles mount, and what mounts them" do
    assert_api_response :get, 200 do
      lasers = parsed_body["lasers"]

      assert_equal ["Arbor MHV Mining Laser", "Arbor MH2 Mining Laser"], lasers.pluck("name")
      assert_equal %w[vehicle ship], lasers.pluck("category")

      arbor = lasers.second

      assert_equal [2900.0, 25.0, 2], arbor.values_at("fracturePower", "resistanceModifier", "moduleSlots")
      assert_equal ["MOLE"], arbor["models"].pluck("name")
    end
  end

  test "GET /mining-reach lists only the modules that change what cracking takes" do
    assert_api_response :get, 200 do
      assert_equal [["Rieger-C3 Module", "passive", 25.0, nil]],
        parsed_body["modules"].map { |item| item.values_at("name", "activation", "fracturePower", "resistanceModifier") }
    end
  end

  test "GET /mining-reach lists the hand tool once, under its plainest name" do
    stats = {"tool_actions" => [{"kind" => "heal"}, {"kind" => "mining", "power" => 0.1}]}
    create(:equipment, name: "Pyro RYT Multi-Tool", sc_key: "grin_multitool_01", stats:)
    create(:equipment, name: "Pyro RYT \"Ghost\" Multi-Tool", sc_key: "grin_multitool_01_white01", stats:)
    create(:equipment, name: "Pyro RYT Multi-Tool", sc_key: "grin_multitool_01_ai", stats:, hidden: true)
    create(:equipment, name: "Medical Gadget", sc_key: "crlf_medgun_01", stats: {"tool_actions" => [{"kind" => "heal"}]})

    assert_api_response :get, 200 do
      assert_equal [["Pyro RYT Multi-Tool", 0.1]], parsed_body["tools"].map { |tool| tool.values_at("name", "fracturePower") }
    end
  end

  test "GET /mining-reach lists every rock with its size and what a tonne of it costs" do
    assert_api_response :get, 200 do
      rock = parsed_body["rocks"].sole

      assert_equal [86.7, 38_240.6, 0.2], rock.values_at("massMin", "massMax", "decayPerMass")
      assert_equal ["titanium-ore"], rock["ores"].pluck("slug")
    end
  end
end
