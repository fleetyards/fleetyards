# frozen_string_literal: true

require "test_helper"

module ScData
  module Loader
    class SystemLoadoutsLoaderTest < ActiveSupport::TestCase
      setup do
        @dir = Dir.mktmpdir
        @source = ::ScData::Source.default
        FileUtils.mkdir_p(models_path)

        @ship = create(:model, name: "Gladius", sc_key: "aegs_gladius", production_status: "flight-ready")
        @stock = component("cool_stock", "Cooler", "cooler")
        @special = component("cool_special", "Cooler", "cooler")
        @gun = component("gun_stock", "WeaponGun", "weapons")
        port("hardpoint_cooler", component: @stock, category: :cooler, types: ["Cooler"])
        port("hardpoint_gun", component: @gun, category: :weapons, types: ["WeaponGun"], flags: ["uneditable"])
      end

      teardown do
        FileUtils.remove_entry(@dir)
      end

      def models_path
        File.join(@dir, "parsed", @source.environment, "models")
      end

      def component(sc_key, type, category)
        create(:component, sc_key:, sc_ref: "ref-#{sc_key}", name: sc_key, component_type: type, category:, size: "1")
      end

      def port(name, component:, category:, types:, flags: ["editable"], parent: @ship)
        hardpoint = create(:hardpoint, parent:, sc_name: name, source: :game_files, component:, category:, types:, flags:,
          min_size: 1, max_size: 1)
        hardpoint.builds.find_or_initialize_by(environment: @source.environment, version: @source.version)
          .update!(component:, category:, types:, flags:, min_size: 1, max_size: 1)
        hardpoint
      end

      def write_ship(identifier, name:, ports: {})
        ports = {"hardpoint_cooler" => "cool_stock", "Hardpoint_Gun" => "gun_stock"}.merge(ports)
        entries = ports.map do |port, part|
          part.to_s.start_with?("ref-") ? {"name" => port, "ref" => part} : {"name" => port, "key" => part}
        end
        File.write(File.join(models_path, "#{identifier}.json"), JSON.dump("ref" => "ref-#{identifier}", "name" => name, "loadout" => entries))
      end

      def load_all(environment: @source.environment)
        loader = SystemLoadoutsLoader.new(base_folder: @dir)
        loader.sc_version = @source.version
        loader.sc_environment = environment
        loader.all
        loader
      end

      def items_of(loadout)
        loadout.items.reload.to_h { |item| [item.slot_path, item.empty? ? item.item_type : item.item] }
      end

      test "keeps a vendor's ship as a loadout of the ship it extends, with the parts that differ" do
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "ref-cool_special"})

        load_all

        loadout = VehicleLoadout.system.sole
        assert_equal ["Wikelo War Special", @ship, nil], [loadout.name, loadout.model, loadout.user]
        assert_equal [@source.version, "ref-aegs_gladius_collector_military"], [loadout.sc_version, loadout.sc_ref]
        assert_equal({"hardpoint_cooler" => @special}, items_of(loadout))
      end

      test "keeps the Heartseeker as a loadout of the Super Hornet Mk II" do
        hornet = create(:model, name: "F7C-M Super Hornet Mk II", sc_key: "anvl_hornet_f7cm_mk2", production_status: "flight-ready")
        port("hardpoint_cooler", component: @stock, category: :cooler, types: ["Cooler"], parent: hornet)
        write_ship("anvl_hornet_f7cm_mk2_heartseeker", name: "Anvil F7C-M Hornet Heartseeker Mk II",
          ports: {"hardpoint_cooler" => "cool_special"})

        load_all

        loadout = VehicleLoadout.system.sole
        assert_equal ["Heartseeker", hornet], [loadout.name, loadout.model]
      end

      test "keeps a part the editor would refuse a player" do
        special_gun = component("gun_special", "WeaponGun", "weapons")
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"Hardpoint_Gun" => "gun_special"})

        load_all

        loadout = VehicleLoadout.system.sole
        assert_equal({"hardpoint_gun" => special_gun}, items_of(loadout))
        assert_equal [:slot_not_editable], loadout.item_problems.pluck(:code)
      end

      test "empties a slot the special leaves empty, and leaves one alone whose part the catalogue lacks" do
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => nil, "Hardpoint_Gun" => "gun_unknown"})

        load_all

        assert_equal({"hardpoint_cooler" => VehicleLoadoutItem::EMPTY}, items_of(VehicleLoadout.system.sole))
      end

      test "names the modules the ship comes with, which a loadout would otherwise leave out" do
        bay = component("aegs_gladius_bay", "Module", "module")
        stock_module = create(:model_module, sc_key: "AEGS_Gladius_Bay")
        port("hardpoint_bay", component: bay, category: :module, types: ["Module"])
        create(:module_hardpoint, model: @ship, model_module: stock_module, slot: "hardpoint_bay")
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special", "hardpoint_bay" => "aegs_gladius_bay"})

        load_all

        assert_equal({"hardpoint_bay" => stock_module, "hardpoint_cooler" => @special}, items_of(VehicleLoadout.system.sole))
      end

      test "gives a loadout the paint its ship comes in" do
        livery = create(:component, sc_key: "paint_gladius_special", name: "Gladius Night Special Livery",
          component_type: "Paints", category: "paints")
        create(:model_paint, model: @ship, name: "Special")
        paint = create(:model_paint, model: @ship, name: "Night Special")
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special", "hardpoint_paint" => "paint_gladius_special"})

        load_all
        assert_equal paint, VehicleLoadout.system.sole.model_paint

        linked = create(:model_paint, model: @ship, name: "Sold under another name", component: livery)
        load_all
        assert_equal linked, VehicleLoadout.system.sole.model_paint
      end

      test "keeps a ship set apart by its paint alone, once the catalogue has the paint" do
        carrack = create(:model, name: "Carrack", sc_key: "anvl_carrack")
        port("hardpoint_cooler", component: @stock, category: :cooler, types: ["Cooler"], parent: carrack)
        write_ship("anvl_carrack_expedition", name: "Anvil Carrack Expedition")

        load_all
        assert_empty VehicleLoadout.system

        paint = create(:model_paint, model: carrack, name: "Carrack Expedition")
        load_all

        loadout = VehicleLoadout.system.sole
        assert_equal ["Expedition", carrack, paint], [loadout.name, loadout.model, loadout.model_paint]
        assert_empty items_of(loadout)
      end

      test "keeps a ship an admin called a loadout, under the ship and name they gave" do
        write_ship("xnaa_night", name: "Night", ports: {"hardpoint_cooler" => "cool_special"})
        entry = create(:sc_data_unlisted_model, identifier: "xnaa_night")

        load_all
        assert_empty VehicleLoadout.system

        entry.mark_as_loadout!(@ship, "Night Special")
        load_all

        loadout = VehicleLoadout.system.sole
        assert_equal ["Night Special", @ship], [loadout.name, loadout.model]
        assert_equal({"hardpoint_cooler" => @special}, items_of(loadout))
      end

      test "lets an admin's choice win over the vendor's name" do
        other = create(:model, name: "Sabre", sc_key: "aegs_sabre")
        port("hardpoint_cooler", component: @stock, category: :cooler, types: ["Cooler"], parent: other)
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})
        create(:sc_data_unlisted_model, identifier: "aegs_gladius_collector_military")
          .mark_as_loadout!(other, "Night Special")

        load_all

        assert_equal [["Night Special", other]], VehicleLoadout.system.map { |loadout| [loadout.name, loadout.model] }
      end

      test "stops offering a loadout whose decision was taken back" do
        write_ship("aegs_gladius_exec_stealth", name: "Gladius PYAM Exec", ports: {"hardpoint_cooler" => "cool_special"})
        write_ship("xnaa_night", name: "Night", ports: {"hardpoint_cooler" => "cool_special"})
        entry = create(:sc_data_unlisted_model, identifier: "xnaa_night")
        entry.mark_as_loadout!(@ship, "Night Special")
        load_all
        entry.reset!

        load_all

        assert_equal ["aegs_gladius_exec_stealth"], VehicleLoadout.offered.pluck(:sc_key)
      end

      test "takes a fitting that comes back under another key with the same name" do
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})
        load_all
        FileUtils.rm(File.join(models_path, "aegs_gladius_collector_military.json"))
        write_ship("aegs_gladius_collector_war", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})

        load_all

        assert_equal ["aegs_gladius_collector_war"], VehicleLoadout.offered.pluck(:sc_key)
      end

      test "tells the two PYAM fittings of a ship apart" do
        write_ship("aegs_gladius_exec_military", name: "Gladius PYAM Exec", ports: {"hardpoint_cooler" => "cool_special"})
        write_ship("aegs_gladius_exec_stealth", name: "Gladius PYAM Exec", ports: {"hardpoint_cooler" => nil})

        load_all

        assert_equal ["PYAM Exec Military", "PYAM Exec Stealth"], VehicleLoadout.system.pluck(:name).sort
      end

      test "takes what Teach's sells and Battaglia rewards in Levski" do
        special = {"hardpoint_cooler" => "cool_special"}
        write_ship("aegs_gladius_teach", name: "Aegis Gladius Teach's Special", ports: special)
        write_ship("aegs_gladius_btala", name: "Aegis Gladius Alliance", ports: special)

        load_all

        assert_equal ["Alliance", "Teach's Special"], VehicleLoadout.system.pluck(:name).sort
      end

      test "leaves out NPC copies, unnamed variants, fittings that match the ship and ships of their own" do
        create(:model, sc_key: "aegs_gladius_exec", name: "Gladius Wikelo")
        special = {"hardpoint_cooler" => "cool_special"}
        write_ship("aegs_gladius_pu_ai_wikelo", name: "Gladius Wikelo Special", ports: special)
        write_ship("aegs_gladius_pirate", name: "Gladius Pirate", ports: special)
        write_ship("aegs_gladius_exec", name: "Gladius Wikelo Special", ports: special)
        write_ship("aegs_gladius_collector_indust", name: "Gladius Wikelo Work Special")
        write_ship("drak_unknown_collector", name: "Unknown Wikelo Special", ports: special)

        load_all

        assert_empty VehicleLoadout.system
      end

      test "a load that changes nothing leaves the loadout and the ships flying it untouched" do
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})
        load_all
        vehicle = create(:vehicle, model: @ship)
        vehicle.update!(active_loadout: VehicleLoadout.system.sole)
        VehicleLoadout.system.update_all(sc_version: "0.0.1")

        loader = nil
        assert_no_changes -> { [vehicle.reload.updated_at, VehicleLoadout.system.sole.updated_at] } do
          travel(1.day) { loader = load_all }
        end

        assert_equal @source.version, VehicleLoadout.system.sole.sc_version
        assert_equal({created: 0, updated: 0, unchanged: 1}, loader.stats["VehicleLoadout"])
      end

      test "takes over the parts a new build fits" do
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})
        load_all
        loadout = VehicleLoadout.system.sole
        newer = component("cool_newer", "Cooler", "cooler")
        write_ship("aegs_gladius_collector_military", name: "Aegis Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_newer"})

        load_all

        assert_equal loadout, VehicleLoadout.system.sole
        assert_equal({"hardpoint_cooler" => newer}, items_of(loadout))
      end

      test "one a build drops keeps its row and the ships flying it, and is marked as gone" do
        special = {"hardpoint_cooler" => "cool_special"}
        write_ship("aegs_gladius_collector_military", name: "Gladius Wikelo War Special", ports: special)
        write_ship("aegs_gladius_collector_stealth", name: "Gladius Wikelo Sneak Special", ports: special)
        load_all
        dropped = VehicleLoadout.system.find_by!(sc_key: "aegs_gladius_collector_stealth")
        vehicle = create(:vehicle, model: @ship)
        vehicle.update!(active_loadout: dropped)

        FileUtils.rm(File.join(models_path, "aegs_gladius_collector_stealth.json"))
        load_all

        assert_nil dropped.reload.sc_version
        assert_equal dropped, vehicle.reload.active_loadout
        assert_equal 1, VehicleLoadout.system.where.not(sc_version: nil).count
      end

      test "a tree without ships retires nothing" do
        write_ship("aegs_gladius_collector_military", name: "Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})
        load_all
        FileUtils.rm_r(Dir.glob(File.join(models_path, "*")))

        load_all

        assert_equal @source.version, VehicleLoadout.system.sole.sc_version
      end

      test "another environment's load writes nothing" do
        write_ship("aegs_gladius_collector_military", name: "Gladius Wikelo War Special",
          ports: {"hardpoint_cooler" => "cool_special"})

        load_all(environment: "elsewhere")

        assert_empty VehicleLoadout.system
      end
    end
  end
end
