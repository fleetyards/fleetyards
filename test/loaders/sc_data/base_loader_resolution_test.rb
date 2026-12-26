# frozen_string_literal: true

require "test_helper"

# Resolution on its own: what a loadout says should exist, without a single row
# being written. That is the point of splitting it out of `update_loadout` --
# the rules used to be reachable only by running the writes, so every assertion
# about them had to go through hardpoint rows and the cleanup that follows.
module ScData
  module Loader
    class BaseLoaderResolutionTest < ActiveSupport::TestCase
      setup do
        @loader = ::ScData::Loader::BaseLoader.new
        @model = create(:model, sc_key: "drak_caterpillar")
      end

      private def resolve(loadout, model: nil)
        @loader.send(:resolve_loadout, loadout, model:)
      end

      test "resolving writes nothing" do
        create(:component, sc_key: "power_plant_s2")

        assert_no_difference("Hardpoint.count") do
          resolve({"loadout" => [{"name" => "hardpoint_power", "key" => "power_plant_s2"}]})
        end
      end

      test "names the slot by the lowered hardpoint name and resolves its component" do
        component = create(:component, sc_key: "power_plant_s2")

        slots = resolve({"loadout" => [{"name" => "Hardpoint_POWER", "key" => "Power_Plant_S2"}]})

        assert_equal ["hardpoint_power"], slots.map(&:name)
        assert_equal [component], slots.map(&:component)
      end

      test "leaves a slot defaulting to a developer stand-in empty" do
        create(:component, sc_key: "behr_javelinballisticcannon_s7_dummy")

        slots = resolve({"loadout" => [{"name" => "hardpoint_gun", "key" => "BEHR_JavelinBallisticCannon_S7_Dummy"}]})

        assert_equal ["hardpoint_gun"], slots.map(&:name)
        assert_nil slots.sole.component
      end

      test "leaves the component nil when nothing resolves" do
        slots = resolve({"loadout" => [{"name" => "hardpoint_mystery", "key" => "absent"}]})

        assert_nil slots.sole.component
      end

      test "takes the ref's part where the key names another kind of part" do
        create(:component, sc_key: "gun_s3", component_type: "WeaponGun")
        gimbal = create(:component, sc_key: "gimbal_s3", sc_ref: "gimbal-ref", component_type: "Turret")

        slots = resolve({"loadout" => [{"name" => "hardpoint_wing", "key" => "gun_s3", "ref" => "gimbal-ref"}]})

        assert_equal gimbal, slots.sole.component
      end

      test "keeps the key's part where the ref names the same kind of part" do
        own = create(:component, sc_key: "razor_ex_thruster", component_type: "MainThruster")
        create(:component, sc_key: "razor_thruster", sc_ref: "razor-ref", component_type: "MainThruster")

        slots = resolve({"loadout" => [{"name" => "hardpoint_engine", "key" => "razor_ex_thruster", "ref" => "razor-ref"}]})

        assert_equal own, slots.sole.component
      end

      test "leaves out a part named below itself" do
        create(:component, sc_key: "arbor", sc_ref: "arbor-ref")

        slots = resolve({
          "loadout" => [{
            "name" => "hardpoint_mining_laser",
            "ref" => "arbor-ref",
            "loadout" => [{"name" => "hardpoint_mining_laser", "ref" => "arbor-ref"}]
          }]
        })

        assert_empty slots.sole.children
      end

      test "omits a port held by a placeholder" do
        create(:component, sc_key: "radr_s00_fake")

        assert_empty resolve({"loadout" => [{"name" => "hardpoint_radar_turret", "key" => "RADR_S00_Fake"}]})
      end

      test "carries a nested loadout as the slot's children" do
        create(:component, sc_key: "turret_s4")
        gun = create(:component, sc_key: "gun_s2")

        slots = resolve({
          "loadout" => [{
            "name" => "hardpoint_turret",
            "key" => "turret_s4",
            "loadout" => [{"name" => "hardpoint_gun", "key" => "gun_s2"}]
          }]
        })

        assert_equal [gun], slots.sole.children.map(&:component)
      end

      # A parsed item for the loader to read a part's own default from.
      private def with_parsed_item(key, default_loadout)
        Dir.mktmpdir do |dir|
          loader = ::ScData::Loader::BaseLoader.new(base_folder: dir)
          path = loader.export_path.join("items", "#{key.downcase}.json")
          FileUtils.mkdir_p(path.dirname)
          path.write({key:, default_loadout:}.to_json)

          yield loader
        end
      end

      test "fits a turret the ship names without contents as the turret comes" do
        create(:component, sc_key: "remote_turret", category: "turret")
        gimbal = create(:component, sc_key: "gimbal_s3", category: "weapon_mounts")
        gun = create(:component, sc_key: "gun_s3", category: "weapons")

        with_parsed_item("remote_turret", [{
          "name" => "turret_top", "key" => "gimbal_s3",
          "default_loadout" => [{"name" => "hardpoint_class_2", "key" => "gun_s3", "default_loadout" => []}]
        }]) do |loader|
          turret = loader.send(:resolve_loadout, {"loadout" => [{"name" => "hardpoint_remote_turret", "key" => "remote_turret"}]}).sole

          assert_equal [gimbal], turret.children.map(&:component)
          assert_equal [gun], turret.children.sole.children.map(&:component)
          assert_empty turret.children.sole.children.sole.children
        end
      end

      test "keeps a slot the ship says holds nothing empty" do
        create(:component, sc_key: "remote_turret", category: "turret")
        create(:component, sc_key: "gimbal_s3", category: "weapon_mounts")

        with_parsed_item("remote_turret", [{"name" => "turret_top", "key" => "gimbal_s3"}]) do |loader|
          turret = loader.send(:resolve_loadout, {"loadout" => [
            {"name" => "hardpoint_remote_turret", "key" => "remote_turret", "loadout" => []}
          ]}).sole

          assert_empty turret.children
        end
      end

      test "leaves a part that holds no fitted gear to the ship's own loadout" do
        create(:component, sc_key: "cargo_lift", category: "doors")
        create(:component, sc_key: "lift_panel")

        with_parsed_item("cargo_lift", [{"name" => "panel", "key" => "lift_panel"}]) do |loader|
          lift = loader.send(:resolve_loadout, {"loadout" => [{"name" => "hardpoint_lift", "key" => "cargo_lift"}]}).sole

          assert_empty lift.children
        end
      end

      test "omits a blacklisted entry entirely" do
        slots = resolve({"loadout" => [
          {"name" => "hardpoint_fuelpod_2_console"},
          {"name" => "aegs_retaliator_door_cap_rear"}
        ]})

        assert_empty slots
      end

      # The hidden component contributes its sub-hardpoints as siblings at this
      # level, plus the retain-only slot that keeps an existing row of its own
      # name from being cleaned up.
      test "flattens a hidden component into sibling slots" do
        cargo_grid = create(:component, sc_key: "cargo_grid_s4")
        door = create(:component, :hidden, sc_key: "cargo_door")
        create(:hardpoint, parent: door, sc_name: "grid", component: cargo_grid, source: :game_files)

        slots = resolve({"loadout" => [{"name" => "hardpoint_door", "key" => "cargo_door"}]})

        assert_equal ["hardpoint_door-grid", "hardpoint_door"], slots.map(&:name)
        assert_equal [cargo_grid, nil], slots.map(&:component)
        assert_equal [nil, true], slots.map(&:retain_only)
      end

      test "keeps a module slot whose part is hidden, with the part's ports below it" do
        cargo_grid = create(:component, sc_key: "cargo_grid_s1")
        door = create(:component, :hidden, sc_key: "anvl_hornet_f7c_mk2_cargo_door")
        create(:hardpoint, parent: door, sc_name: "hardpoint_scu", component: cargo_grid, source: :game_files)

        slots = resolve({"loadout" => [{
          "name" => "hardpoint_weapon_center", "key" => "ANVL_Hornet_F7C_Mk2_Cargo_Door",
          "types" => %w[Turret Module], "min_size" => "5", "max_size" => "5"
        }]})

        slot = slots.sole
        assert_equal "hardpoint_weapon_center", slot.name
        assert_equal door, slot.component
        assert_equal %w[Turret Module], slot.types
        assert_equal ["hardpoint_scu"], slot.children.map(&:name)
        assert_equal [cargo_grid], slot.children.map(&:component)
      end

      test "carries what a hidden component's port declares onto the slot it promotes" do
        gun = create(:component, sc_key: "gats_ballisticgatling_s1", size: "1")
        turret = create(:component, :hidden, sc_key: "tmbl_cyclone_module_turret")
        create(:hardpoint, parent: turret, sc_name: "turret_weapon", component: gun, source: :game_files,
          types: %w[WeaponGun], sub_types: {"WeaponGun" => ["Gun"]}, min_size: 1, max_size: 1,
          flags: %w[editable])

        slot = resolve({"loadout" => [{"name" => "hardpoint_module_attach", "key" => "tmbl_cyclone_module_turret"}]}).first

        assert_equal "hardpoint_module_attach-turret_weapon", slot.name
        assert_equal ["WeaponGun"], slot.types
        assert_equal({"WeaponGun" => ["Gun"]}, slot.sub_types)
        assert_equal [1, 1], [slot.min_size, slot.max_size]
        assert_equal ["editable"], slot.flags
      end

      test "keeps what sits below a port promoted from a hidden component" do
        rack = create(:component, sc_key: "gmrck_s03_cyclone_mt_left", category: "missile_racks", size: "3")
        missile = create(:component, sc_key: "gmisl_s02_em_taln_dominator", size: "2")
        turret = create(:component, :hidden, sc_key: "tmbl_cyclone_module_mt")
        create(:hardpoint, parent: turret, sc_name: "hardpoint_missilerack_left", component: rack, source: :game_files)

        slots = resolve({"loadout" => [{
          "name" => "hardpoint_module_attach", "key" => "tmbl_cyclone_module_mt",
          "loadout" => [{
            "name" => "hardpoint_missilerack_left", "key" => "gmrck_s03_cyclone_mt_left",
            "loadout" => [
              {"name" => "missile_01_attach", "key" => "gmisl_s02_em_taln_dominator"},
              {"name" => "missile_02_attach", "key" => "gmisl_s02_em_taln_dominator"}
            ]
          }]
        }]})

        children = slots.first.children

        assert_equal %w[missile_01_attach missile_02_attach], children.map(&:name)
        assert_equal [missile, missile], children.map(&:component)
      end

      test "leaves out what the ship names below a promoted port that holds another part" do
        rack = create(:component, sc_key: "rack_a", category: "missile_racks", size: "3")
        create(:component, sc_key: "rack_b", category: "missile_racks", size: "3")
        create(:component, sc_key: "missile_s2", size: "2")
        turret = create(:component, :hidden, sc_key: "hidden_module")
        create(:hardpoint, parent: turret, sc_name: "hardpoint_rack", component: rack, source: :game_files)

        slots = resolve({"loadout" => [{
          "name" => "hardpoint_module", "key" => "hidden_module",
          "loadout" => [{"name" => "hardpoint_rack", "key" => "rack_b", "loadout" => [{"name" => "missile_01", "key" => "missile_s2"}]}]
        }]})

        assert_equal rack, slots.first.component
        assert_empty slots.first.children
      end

      # Derived only for a ship. A module's own loadout, and every nested level,
      # resolves without it -- which is why the model is passed rather than read
      # off whatever happens to be the parent.
      test "derives the module key only when given a model" do
        component = create(:component, sc_key: "drak_caterpillar_module")

        with_model = resolve({"loadout" => [{"name" => "cargo_module"}]}, model: @model)
        without_model = resolve({"loadout" => [{"name" => "cargo_module"}]})

        assert_equal component, with_model.sole.component
        assert_nil without_model.sole.component
      end

      test "adopts a default without altering the loadout it was handed" do
        create(:component, sc_key: "default_gun")
        loadout = {
          "loadout" => [{"name" => "hardpoint_gun"}],
          "default_loadout" => [{"name" => "hardpoint_gun", "key" => "default_gun"}]
        }

        resolve(loadout)

        assert_nil loadout["loadout"].sole["key"], "the parsed hash belongs to the caller"
      end
    end
  end
end
