# frozen_string_literal: true

require "test_helper"
require "support/hangar_import_fixtures"

module ScData
  module Loader
    class ModelsLoaderTest < ActiveSupport::TestCase
      include HangarImportFixtures

      setup do
        clean_loader_tables
      end

      test "#all retires the build and game-file loadout of a model the export dropped" do
        loader = ::ScData::Loader::ModelsLoader.new
        kept = create(:model, :in_game, name: "Kept Test")
        dropped = create(:model, :in_game, name: "Dropped Test")
        kept_port = create(:hardpoint, parent: kept, source: :game_files)
        dropped_port = create(:hardpoint, parent: dropped, source: :game_files)
        matrix = create(:hardpoint, parent: dropped, source: :ship_matrix)
        loader.stubs(:parsed?).returns(false)
        loader.stubs(:parsed?).with(kept).returns(true)
        loader.stubs(:load_model).with(kept).returns(kept.build)

        loader.all

        assert_not_predicate dropped.reload, :in_game?
        assert_not_includes dropped.hardpoints.in_build, dropped_port
        assert Hardpoint.exists?(dropped_port.id), "the row stays, only this build's say goes"
        assert_includes dropped.hardpoints.in_build, matrix
        assert_includes kept.hardpoints.in_build, kept_port
      end

      # Ports are written before the build, so a load that failed in between
      # leaves a ship with ports in the build and no build of its own.
      test "#all retires the ports a failed load left on a model without a build" do
        loader = ::ScData::Loader::ModelsLoader.new
        kept = create(:model, :in_game, name: "Kept Orphan Test")
        create(:hardpoint, parent: kept, source: :game_files)
        orphaned = create(:model, name: "Orphaned Test")
        orphaned_port = create(:hardpoint, parent: orphaned, source: :game_files)
        loader.stubs(:parsed?).returns(false)
        loader.stubs(:parsed?).with(kept).returns(true)
        loader.stubs(:load_model).with(kept).returns(kept.build)

        loader.all

        assert_not_includes orphaned.hardpoints.in_build, orphaned_port
      end

      test "#all retires nothing when the run loaded nothing" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Nothing Loaded Test")
        port = create(:hardpoint, parent: model, source: :game_files)
        loader.stubs(:parsed?).returns(false)

        loader.all

        assert_predicate model.reload, :in_game?
        assert_includes model.hardpoints.in_build, port
      end

      test "#one retires the build of a model whose file the build does not ship" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Unlinked Test")
        loader.stubs(:load_model_data).returns(nil)

        loader.one(model)

        assert_not_predicate model.reload, :in_game?
      end

      test "#one retires the game-file loadout of a model whose file is missing" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Unlinked Loadout Test")
        port = create(:hardpoint, parent: model, source: :game_files)
        nested = create(:hardpoint, parent: port, source: :game_files)
        matrix = create(:hardpoint, parent: model, source: :ship_matrix)
        # Another ship's port keeps the environment in a build; with no build
        # rows at all `in_build` serves every slot.
        create(:hardpoint, source: :game_files)
        loader.stubs(:load_model_data).returns(nil)

        loader.one(model)

        assert_empty HardpointBuild.current.where(hardpoint_id: [port.id, nested.id])
        assert Hardpoint.exists?(port.id), "the rows stay, only this build's say goes"
        assert_includes model.hardpoints.in_build, matrix
        assert_not_includes model.hardpoints.in_build, port
      end

      test "#load_model persists the parsed cross section signature" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Cross Section Test")
        cross_section = {"x" => 12.5, "y" => 34.0, "z" => 56.25}

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "signature_cross_section" => cross_section}
        )

        loader.load_model(model)

        assert_equal cross_section, model.reload.signature_cross_section
      end

      test "#load_model stores what an insurance claim takes and the penetration multipliers" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game)

        loader.stubs(:load_model_data).returns({
          "loadout" => [],
          "insurance" => {"base_wait_time_minutes" => "5.83", "mandatory_wait_time_minutes" => "1.94", "base_expediting_fee" => "2335"},
          "penetration_multipliers" => {"fuse" => 0.7, "component" => 0.4}
        })
        loader.load_model(model)

        assert_equal({"claim_minutes" => 5.83, "expedited_claim_minutes" => 1.94, "expedite_fee" => 2335.0}, model.reload.insurance)
        assert_equal({"fuse" => 0.7, "component" => 0.4}, model.penetration_multipliers)
      end

      test "#load_model stores no insurance for a ship the build states none for" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game)

        loader.stubs(:load_model_data).returns({"loadout" => [], "insurance" => {"base_wait_time_minutes" => nil}})
        loader.load_model(model)

        assert_nil model.reload.insurance
      end

      # A ship made from the game files has no mass until this load writes one,
      # and its accelerations are worked out before that.
      test "#load_model derives the accelerations from the mass it is loading" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "First Load Test", mass: 0)
        main = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thrust_capacity" => 50_000.0})
        create(:hardpoint, parent: model, component: main)

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})
        loader.stubs(:update_loadout)

        loader.load_model(model)

        assert_equal 50.0, model.reload.main_acceleration.to_f
      end

      test "#load_model fills in what the matrix never said about a ship" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Unlisted Test", classification: nil)

        loader.stubs(:load_model_data).returns(
          {
            "mass" => 1000.0,
            "loadout" => [],
            "career" => "Multi-Role",
            "role" => "Medium Freight / Gun Ship",
            "description" => 'Manufacturer: RSI\\nFocus: Medium Freight / Gunship\\n\\nA classic.\\nReimagined.'
          }
        )

        loader.load_model(model)
        model.reload

        assert_equal %w[gunship freight], model.foci
        assert_equal "Medium Freight / Gun Ship", model.sc_role
        assert_equal "multi", model.classification
        assert_equal "A classic.\nReimagined.", model.description
      end

      test "#load_model keeps what the matrix or an admin already said" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Listed Test", foci: %w[gunship], classification: "combat", description: "Ours.")

        loader.stubs(:load_model_data).returns(
          {
            "mass" => 1000.0,
            "loadout" => [],
            "career" => "Multi-Role",
            "role" => "Medium Freight / Gun Ship",
            "description" => 'Manufacturer: RSI\\nFocus: Medium Freight\\n\\nTheirs.'
          }
        )

        loader.load_model(model)
        model.reload

        assert_equal %w[gunship], model.foci
        assert_equal "combat", model.classification
        assert_equal "Ours.", model.description
      end

      test "#load_model fills in nothing the export left as a placeholder" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Placeholder Test", classification: nil)

        loader.stubs(:load_model_data).returns(
          {
            "mass" => 1000.0,
            "loadout" => [],
            "career" => "<= PLACEHOLDER =>",
            "role" => "<= PLACEHOLDER =>",
            "description" => "<-=MISSING=->"
          }
        )

        loader.load_model(model)
        model.reload

        assert_empty model.foci
        assert_nil model.classification
        assert_nil model.description
      end

      test "#load_model fills in nothing from a description that is only its header" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Header Only Test")

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "description" => 'Manufacturer: RSI\\nFocus: Gunship'}
        )

        loader.load_model(model)

        assert_nil model.reload.description
      end

      test "#load_model keeps ore pods and salvage storage apart from cargo" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Storage Test")
        pod = create(:component, name: "Ore Pod", component_type: "Container", sc_key: "cargo_shipmining_pod_prospector", type_data: {"capacity" => 8.0})
        collapsed = create(:component, name: "Ore Pod Collapsed", component_type: "Container", sc_key: "cargo_shipmining_pod_prospector_collapsed", type_data: {"capacity" => 0.0})
        salvage = create(:component, name: nil, component_type: "SalvageInternalStorage", type_data: {"capacity" => 13.0})
        roc_pod = create(:component, name: "ROC Ore Pod", component_type: "Container", sc_key: "cargo_groundvehiclemining_pod_roc", type_data: {"storage" => 1.2})
        cargo_pod = create(:component, name: nil, component_type: "Container", sc_key: "cargo_pod_raft_temp", type_data: {"capacity" => 32.0})
        grid = create(:component, name: "Cargo Grid", component_type: "CargoGrid", type_data: {"capacity" => 32.0})
        {
          "hardpoint_mining_pod_1" => pod, "hardpoint_mining_pod_2" => pod,
          "hardpoint_stored_pod_1" => collapsed, "hardpoint_internal_storage" => salvage,
          "hardpoint_cargogrid" => grid, "hardpoint_cargogrid_main" => roc_pod,
          "hardpoint_cargo_pod" => cargo_pod
        }.each do |sc_name, component|
          create(:hardpoint, parent: model, source: :game_files, sc_name:, component:)
        end

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        build = loader.load_model(model)

        assert_equal(
          [
            ["hardpoint_cargogrid_main", "ore", 1.2],
            ["hardpoint_mining_pod_1", "ore", 8.0],
            ["hardpoint_mining_pod_2", "ore", 8.0],
            ["hardpoint_internal_storage", "salvage", 13.0]
          ],
          build.storage_containers.map { |container| container.values_at("name", "kind", "capacity") }
        )
        assert_equal build.storage_containers, model.reload.storage_containers
      end

      test "#load_model counts the cargo grid a fitted part carries on its own port" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Station Test")
        lift = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 4})
        side = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 6})
        station = create(:component, component_type: "SalvageFillerStation")
        door = create(:component, :hidden, component_type: "Door")
        create(:hardpoint, parent: station, source: :game_files, sc_name: "hardpoint_salvage_crate")
        create(:hardpoint, parent: station, source: :game_files, sc_name: "hardpoint_cargo_grid", component: side)
        create(:hardpoint, parent: door, source: :game_files, sc_name: "hardpoint_cargo_grid_lift", component: lift)
        {
          "hardpoint_door_rear" => door,
          "hardpoint_door_rear-hardpoint_cargo_grid_lift" => lift,
          "hardpoint_salvage_filler_station_left" => station
        }.each do |sc_name, component|
          create(:hardpoint, parent: model, source: :game_files, sc_name:, component:)
        end

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        build = loader.load_model(model)

        assert_equal(
          [
            ["hardpoint_door_rear-hardpoint_cargo_grid_lift", 4],
            ["hardpoint_salvage_filler_station_left-hardpoint_cargo_grid", 6]
          ],
          build.cargo_holds.map { |hold| hold.values_at("name", "capacity") }
        )
      end

      test "#load_model leaves a fitted module's grid to the module, and records the hull's cargo" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Module Test")
        hull = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 2})
        module_grid = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 16})
        cargo_module = create(:component, component_type: "Module", category: "module")
        create(:hardpoint, parent: cargo_module, source: :game_files, sc_name: "hardpoint_cargogrid", component: module_grid)
        {"hardpoint_cargogrid" => hull, "hardpoint_module" => cargo_module}.each do |sc_name, component|
          create(:hardpoint, parent: model, source: :game_files, sc_name:, component:)
        end

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        build = loader.load_model(model)

        assert_equal [["hardpoint_cargogrid", 2]], build.cargo_holds.map { |hold| hold.values_at("name", "capacity") }
        assert_in_delta 2.0, build.cargo
      end

      test "#load_model leaves a module's grid to the module when the loadout names its port" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Named Module Test")
        module_grid = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 16})
        slot = create(:hardpoint, parent: model, source: :game_files, sc_name: "hardpoint_module",
          component: create(:component, component_type: "Module", category: "module"))
        create(:hardpoint, parent: slot, source: :game_files, sc_name: "hardpoint_cargogrid", component: module_grid)

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        build = loader.load_model(model)

        assert_nil build.cargo_holds
        assert_in_delta 0.0, build.cargo
      end

      test "#load_model drops the holds an earlier load of the same build recorded, and their rows" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Reloaded Test", production_status: "flight-ready")
        grid = create(:component, component_type: "CargoGrid",
          type_data: {
            "capacity" => 16, "dimensions" => {"x" => 2.5, "y" => 5.0, "z" => 2.5},
            "limits" => {
              "min" => {"capacity" => 16, "dimensions" => {"x" => 2.5, "y" => 5.0, "z" => 2.5}},
              "max" => {"capacity" => 16, "dimensions" => {"x" => 2.5, "y" => 5.0, "z" => 2.5}}
            },
            "max_container_size" => {"size" => 16, "dimensions" => {"x" => 5.0, "y" => 2.5, "z" => 2.5}}
          })
        port = create(:hardpoint, parent: model, source: :game_files, sc_name: "hardpoint_cargogrid", component: grid)

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(model)
        assert_predicate model.reload.cargo_holds_db, :exists?

        port.destroy!
        build = loader.load_model(model.reload)

        assert_nil build.cargo_holds
        assert_in_delta 0.0, build.cargo
        assert_not_predicate model.reload.cargo_holds_db, :exists?
      end

      test "#load_model records no hull cargo for a ship without holds" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Empty Hull Test")

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        assert_in_delta 0.0, loader.load_model(model).cargo
      end

      test "#load_model holds a filler station's grid to the crates the station packs" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Crate Test")
        fits_four = {"size" => 4, "dimensions" => {"x" => 2.5, "y" => 2.5, "z" => 1.25}}
        lift = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 4, "max_container_size" => fits_four})
        side = create(:component, component_type: "CargoGrid", type_data: {"capacity" => 6, "max_container_size" => fits_four})
        station = create(:component, component_type: "SalvageFillerStation",
          type_data: {"salvage" => {"crates" => {"min_size" => 1, "max_size" => 1}}})
        create(:hardpoint, parent: station, source: :game_files, sc_name: "hardpoint_cargo_grid", component: side)
        {
          "hardpoint_cargo_grid_lift" => lift,
          "hardpoint_salvage_filler_station_left" => station
        }.each do |sc_name, component|
          create(:hardpoint, parent: model, source: :game_files, sc_name:, component:)
        end

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        build = loader.load_model(model)

        assert_equal(
          [
            ["hardpoint_cargo_grid_lift", 4],
            ["hardpoint_salvage_filler_station_left-hardpoint_cargo_grid", 1]
          ],
          build.cargo_holds.map { |hold| [hold["name"], hold.dig("max_container_size", "size")] }
        )
      end

      test "#load_model clears ore pods a build no longer carries, and writes none for a ship without" do
        loader = ::ScData::Loader::ModelsLoader.new
        emptied = create(:model, name: "Emptied", storage_containers: [{"name" => "hardpoint_mining_pod_1", "capacity" => 8.0, "kind" => "ore"}])
        never = create(:model, name: "Never")

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(emptied)
        loader.load_model(never)

        assert_equal [], emptied.reload.storage_containers
        assert_nil never.reload.read_attribute(:storage_containers)
      end

      test "#load_model takes the furniture the ship's rooms hold" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Interior Test")
        medical_beds = {"tiers" => [{"tier" => 3, "name" => "Ambulance", "beds" => 2}], "respawn_beds" => 2}
        racks = [{"key" => "Weapon_Rack_Test", "count" => 2, "slots" => [{"min_size" => 1, "max_size" => 1, "types" => [{"type" => "WeaponPersonal", "sub_types" => ["Gadget"]}]}]}]

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "interior" => {"beds" => 4, "medical_beds" => medical_beds, "weapon_racks" => racks, "lockers" => 2}})

        build = loader.load_model(model)

        assert_equal [4, medical_beds, racks, 2], build.values_at(:beds, :medical_beds, :weapon_racks, :lockers)
        assert_equal [4, medical_beds, racks, 2], model.reload.values_at(:beds, :medical_beds, :weapon_racks, :lockers)
      end

      test "#load_model takes the fabricator and clears it once a build has none" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Fabricator Test")
        loader.stubs(:update_loadout)

        [{"name" => "RediMake", "bonus" => {"category" => "armor", "time_multiplier" => 0.7}}, nil].each do |fabricator|
          loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "fabricator" => fabricator})

          build = loader.load_model(model)

          assert_equal [fabricator, fabricator], [build.fabricator, Model.find(model.id).fabricator]
        end
      end

      test "#load_model takes the ejection seats and clears them once a build has none" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Ejection Test")
        loader.stubs(:update_loadout)

        [2, nil].each do |seats|
          loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "ejection_seats" => seats})

          build = loader.load_model(model)

          assert_equal [seats, seats], [build.ejection_seats, Model.find(model.id).ejection_seats]
        end
      end

      # The earlier import's payload is cached before the load, the way a page
      # view leaves it: what comes after must not be served from it.
      test "#load_model serves the furniture the build now places, not the payload cached before it" do
        with_fragment_caching do
          loader = ::ScData::Loader::ModelsLoader.new
          model = create(:model, name: "Rebuilt Interior")
          create(:model_build, model:, environment: loader.sc_environment, version: loader.sc_version)
          assert_nil Model.find(model.id).to_jbuilder_hash.dig("metrics", "beds")

          loader.stubs(:update_loadout)
          loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "interior" => {"beds" => 4}})

          broadcasts = []
          ActionCable.server.stubs(:broadcast).with do |stream, payload|
            broadcasts << payload if stream == "models" && payload["id"] == model.id
            true
          end

          loader.load_model(Model.find(model.id))

          assert broadcasts.any?, "the model was not broadcast"
          assert_equal 4, broadcasts.last.dig("metrics", "beds")
          assert_equal 4, Model.find(model.id).to_jbuilder_hash.dig("metrics", "beds")
        end
      end

      test "#load_model clears furniture a build no longer places, and writes none for a ship without" do
        loader = ::ScData::Loader::ModelsLoader.new
        emptied = create(:model, name: "Emptied", beds: 4, lockers: 2, weapon_racks: [{"key" => "Weapon_Rack_Test", "count" => 1, "slots" => []}])
        never = create(:model, name: "Never")

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(emptied)
        loader.load_model(never)

        assert_equal [nil, nil, nil], emptied.reload.values_at(:beds, :weapon_racks, :lockers)
        assert_nil never.reload.read_attribute(:weapon_racks)
        assert_not never.builds.sole.attribute_present?(:beds)
      end

      test "#load_model takes the services the ship provides to a ship landed on it" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Carrier")
        services = %w[repair rearm quantum_refuel hydrogen_refuel]

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "landing_services" => services})

        build = loader.load_model(model)

        assert_equal services, build.landing_services
        assert_equal services, model.reload.landing_services
      end

      test "#load_model clears services a build no longer provides, and writes none for a ship without" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Former Carrier", landing_services: %w[repair])

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "landing_services" => []})

        build = loader.load_model(model)

        assert_nil build.landing_services
        assert_nil model.reload.read_attribute(:landing_services)
      end

      test "#load_model keeps each servicing area's size, keyed by its container and name" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Liberator Test")
        area = {
          "name" => "GenericShape_vehicle_bay",
          "container" => "objectcontainers/ships/anvl/liberator/interior.socpak",
          "shapes" => [{"type" => "Box", "boxMin" => [-7.5, -22.5, -3.0], "boxMax" => [7.5, 22.5, 3.0]}]
        }

        loader.stubs(:update_loadout)
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "servicing_areas" => [area]})

        build = loader.load_model(model)

        expected = [{
          "key" => "objectcontainers/ships/anvl/liberator/interior.socpak#GenericShape_vehicle_bay",
          "name" => "GenericShape_vehicle_bay", "width" => 15.0, "length" => 45.0, "height" => 6.0
        }]
        assert_equal expected, build.servicing_areas
        assert_equal expected, model.reload.servicing_areas
      end

      test "#load_landing_services attaches each service's icon once, and skips a service it does not know" do
        loader = ::ScData::Loader::ModelsLoader.new
        icon = Rails.root.join("test/fixtures/files/vector.svg").to_s
        loader.stubs(:load_item).with("landing_services").returns({"rearm" => "ui/rearm.svg", "teleport" => "ui/teleport.svg"})
        loader.stubs(:parsed_icon).returns(icon)

        2.times { loader.send(:load_landing_services) }

        assert_equal ["rearm"], LandingService.pluck(:key)
        assert LandingService.sole.icon.attached?
        assert_equal 1, ActiveStorage::Blob.where(filename: "vector.svg").count
      end

      test "storage container kinds are the ones a build knows" do
        assert_empty ModelsLoader::STORAGE_CONTAINER_KINDS.values - ::ModelBuild::STORAGE_KINDS
      end

      test "#load_model stamps a ship no earlier live build described with this build" do
        loader = ::ScData::Loader::ModelsLoader.new
        create(:model_build, model: create(:model), environment: "live", version: "1.0.0-live.1")
        model = create(:model, name: "Arrival Test")
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(model)

        assert_equal loader.sc_version, model.reload.first_seen_version
      end

      test "#load_model leaves a ship an earlier live build described unstamped" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Veteran Test")
        create(:model_build, model:, environment: "live", version: "1.0.0-live.1")
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(model)

        assert_nil model.reload.first_seen_version
      end

      # The first load of an empty catalogue describes every ship for the first
      # time, which dates the catalogue rather than any ship.
      test "#load_model stamps nothing on the first load of an empty catalogue" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Founding Test")
        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(model)

        assert_nil model.reload.first_seen_version
      end

      test "#load_model takes the crew from the build" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Crew Test", crew: 6)

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "min_crew" => "4"})

        build = loader.load_model(model)

        assert_equal 4, build.crew
        assert_equal 4, model.reload.crew
      end

      test "#load_model links the command module the ship docks, and unlinks one it no longer does" do
        loader = ::ScData::Loader::ModelsLoader.new
        command_module = create(:model, name: "Command Module Test", sc_key: "test_command_module")
        model = create(:model, name: "Docking Test")

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "command_module" => "TEST_Command_Module"})
        loader.load_model(model)

        assert_equal command_module, model.reload.command_module

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})
        loader.load_model(model)

        assert_nil model.reload.command_module
      end

      # The ship can load before its module on the run that first links them.
      test "#all gives a ship its command module's seats whichever loads first" do
        loader = ::ScData::Loader::ModelsLoader.new
        command_module = create(:model, :in_game, name: "Command Module Order Test")
        create(:hardpoint, parent: command_module, source: :game_files, sc_name: "hardpoint_seat_pilot", component: create(:component, category: "seat"))
        model = create(:model, :in_game, name: "Docking Order Test")
        loader.stubs(:parsed?).returns(false)
        loader.stubs(:parsed?).with(model).returns(true)
        loader.stubs(:load_model).with(model).returns(model.build)
        model.update_column(:command_module_id, command_module.id)

        loader.all

        assert_equal ["pilot"], model.model_positions.reload.pluck(:position_type)
      end

      test "#load_model leaves the crew to the matrix when the export gives none" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "No Crew Test", crew: 6)

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => [], "min_crew" => "0"})

        build = loader.load_model(model)

        assert_nil build.crew
        assert_equal 6, model.reload.crew
      end

      test "#load_model leaves the ship's own columns to the default environment" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Ptu Fill Test")
        loader.stubs(:default_environment?).returns(false)

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "role" => "Medium Freight"}
        )

        loader.load_model(model)

        assert_empty model.reload.foci
      end

      test "#load_model sizes a ship by the item sizes ours agrees with" do
        loader = ::ScData::Loader::ModelsLoader.new
        large = create(:model, name: "Size Five Test", size: nil)
        unsure = create(:model, name: "Size Three Test", size: nil)

        loader.stubs(:load_model_data).with(large.sc_data_identifier).returns({"mass" => 1000.0, "loadout" => [], "size" => "5"})
        loader.stubs(:load_model_data).with(unsure.sc_data_identifier).returns({"mass" => 1000.0, "loadout" => [], "size" => "3"})

        loader.load_model(large)
        loader.load_model(unsure)

        assert_equal "large", large.reload.size
        assert_nil unsure.reload.size, "3 is a small ship as often as a medium one"
      end

      test "#load_model classifies and sizes a ground vehicle as one whatever its career" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Ground Career Test", classification: nil, size: nil)

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "ground" => true, "career" => "Combat"}
        )

        loader.load_model(model)

        model.reload

        assert_equal "ground", model.classification
        assert_equal "vehicle", model.size
      end

      # The export's bounding box carries three correct magnitudes but no
      # consistent convention for which axis is which, so a handful of ships need
      # their own order. Read off the orthographic renders rather than the ship
      # matrix, which is itself wrong for several of them.
      test "#load_model reads the dimensions off y, x, z by default" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Default Order", sc_key: "test_default_order")

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "metrics" => {"x" => 39.5, "y" => 111.5, "z" => 13.4}}
        )

        loader.load_model(model)
        model.reload

        assert_in_delta 111.5, model.sc_length.to_f
        assert_in_delta 39.5, model.sc_beam.to_f
        assert_in_delta 13.4, model.sc_height.to_f
      end

      # Its length sits on z: 111.5 m, which the default order would have read as
      # its height.
      test "#load_model uses the curated order for the Caterpillar" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Caterpillar", sc_key: "drak_caterpillar")

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "metrics" => {"x" => 39.5, "y" => 13.4, "z" => 111.5}}
        )

        loader.load_model(model)
        model.reload

        assert_in_delta 111.5, model.sc_length.to_f
        assert_in_delta 39.5, model.sc_beam.to_f
        assert_in_delta 13.4, model.sc_height.to_f
      end

      # A hover bike, and the third ship authored with its length on z. Left on the
      # default it came out 1.45 m long and 5.15 m tall, which is a bike stood on
      # its end -- and both columns agreed on it, because both come from the same
      # bounding box.
      # Both keys, because the Kue is a separate entry and a typo in it would
      # restore the bad dimensions for that one variant without failing anything.
      {"Nox" => "xian_nox", "Nox Kue" => "xian_nox_kue"}.each do |name, key|
        test "#load_model uses the curated order for the #{name}" do
          loader = ::ScData::Loader::ModelsLoader.new
          model = create(:model, name:, sc_key: key)

          loader.stubs(:load_model_data).returns(
            {"mass" => 1000.0, "loadout" => [], "metrics" => {"x" => 1.32, "y" => 1.45, "z" => 5.15}}
          )

          loader.load_model(model)
          model.reload

          assert_in_delta 5.15, model.sc_length.to_f
          assert_in_delta 1.32, model.sc_beam.to_f
          assert_in_delta 1.45, model.sc_height.to_f
        end
      end

      # The Cyclone is the case that shows why the renders decide this and not the
      # matrix: the matrix has it 6.0 m long and 8.8 m wide, and the render says
      # the opposite. So the curated order deliberately disagrees with the matrix.
      test "#load_model uses the curated order for the Cyclone, against the matrix" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "Cyclone", sc_key: "tmbl_cyclone", length: 6.0, beam: 8.8, height: 3.5)

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "metrics" => {"x" => 8.8, "y" => 6.0, "z" => 3.5}}
        )

        loader.load_model(model)
        model.reload

        assert_in_delta 8.8, model.sc_length.to_f
        assert_in_delta 6.0, model.sc_beam.to_f
        assert_in_delta 3.5, model.sc_height.to_f
      end

      test "#load_model survives an export with no metrics at all" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, name: "No Metrics", sc_key: "test_no_metrics")

        loader.stubs(:load_model_data).returns({"mass" => 1000.0, "loadout" => []})

        loader.load_model(model)
        model.reload

        assert_nil model.sc_length
        assert_nil model.sc_beam
        assert_nil model.sc_height
      end

      test "#load_model persists the parsed ground speeds" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Ground Speed Test")

        loader.stubs(:load_model_data).returns(
          {
            "mass" => 1000.0,
            "loadout" => [],
            "speeds" => {
              "max" => 24.0,
              "reverse" => 12.0,
              "acceleration" => 8.0,
              "decceleration" => 12.0
            }
          }
        )

        loader.load_model(model)
        model.reload

        assert_equal 24.0, model.ground_max_speed.to_f
        assert_equal 12.0, model.ground_reverse_speed.to_f
        assert_equal 8.0, model.ground_acceleration.to_f
        assert_equal 12.0, model.ground_deceleration.to_f
      end

      test "#load_model keeps the ground speeds a vehicle does not declare" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Wheel Cap Test", ground_reverse_speed: 9.0)

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "speeds" => {"max" => 36.0}}
        )

        loader.load_model(model)
        model.reload

        assert_equal 36.0, model.ground_max_speed.to_f
        assert_equal 9.0, model.ground_reverse_speed.to_f
      end

      test "#load_model persists the personal inventory the container declares" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Personal Inventory Test")

        loader.stubs(:load_model_data).returns(
          {
            "mass" => 1000.0,
            "loadout" => [],
            "inventory_container_ref" => "74fd8018-4e99-4dd6-a968-4b9c948aa759"
          }
        )
        loader.stubs(:personal_storage_index).returns(
          {"74fd8018-4e99-4dd6-a968-4b9c948aa759" => 3.43}
        )

        loader.load_model(model)

        assert_equal 3.43, model.reload.personal_inventory.to_f
      end

      test "#load_model keeps the personal inventory when the container is unknown" do
        loader = ::ScData::Loader::ModelsLoader.new
        model = create(:model, :in_game, name: "Unknown Container Test", personal_inventory: 1.72)

        loader.stubs(:load_model_data).returns(
          {"mass" => 1000.0, "loadout" => [], "inventory_container_ref" => "missing-ref"}
        )
        loader.stubs(:personal_storage_index).returns({})

        loader.load_model(model)

        assert_equal 1.72, model.reload.personal_inventory.to_f
      end
    end
  end
end
