# frozen_string_literal: true

require "test_helper"

class ModelTest < ActiveSupport::TestCase
  # Attaching a holo is what fills its columns -- there is no task to remember.
  test "attaching a holo queues a measurement for it" do
    model = create(:model)

    assert_difference("MeasureHoloJob.jobs.size", 1) do
      model.landed_holo.attach(
        io: File.open(Rails.root.join("test/fixtures/holo/plain.gltf")),
        filename: "plain.gltf"
      )
    end

    # The blob comes along so a later upload cannot be measured from the older
    # file, whichever job finishes last.
    # The blob and the columns as they stood: a later upload must not be
    # measured from the older file, and a correction made meanwhile must not be
    # overwritten.
    assert_equal(
      [model.id, "landed_holo", model.landed_holo.blob.id, [nil, nil, nil]],
      MeasureHoloJob.jobs.last["args"]
    )
  end

  test "takes a USDZ for the AR holo" do
    model = create(:model)
    model.holo_usdz = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("PK\x03\x04#{"\0" * 60}".b), filename: "flight_holo.usdz")

    assert model.valid?, model.errors.full_messages.to_sentence
  end

  test "rejects any other file for the AR holo" do
    model = create(:model)
    model.holo_usdz = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "flight_holo.glb")

    assert_not model.valid?
    assert_includes model.errors.details[:holo_usdz], {error: :not_a_usdz}
  end

  test "rejects any other file for a landed or extended AR holo" do
    model = create(:model)
    model.landed_holo_usdz = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "landed_holo.glb")
    model.extended_holo_usdz = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("PK\x03\x04#{"\0" * 60}".b), filename: "extended_holo.usdz")

    assert_not model.valid?
    assert_includes model.errors.details[:landed_holo_usdz], {error: :not_a_usdz}
    assert_empty model.errors.details[:extended_holo_usdz]
  end

  # The concern reads the names in `after_commit`, where `attachment_changes` is
  # already empty -- so before they were captured in `after_save`, neither this
  # nor the trimming it guards ran at all.
  test "attaching an image queues its preprocessing" do
    model = create(:model)

    assert_difference("PreprocessRepresentationsJob.jobs.size", 1) do
      model.store_image.attach(
        io: File.open(Rails.root.join("app/frontend/images/fallback/store_image.jpg")),
        filename: "store_image.jpg",
        content_type: "image/jpeg"
      )
    end
  end

  test "saving something else queues nothing" do
    model = create(:model)

    assert_no_difference("MeasureHoloJob.jobs.size") do
      model.update!(name: "#{model.name} II")
    end
  end

  test "clearing a NOT NULL dimension resets it to zero" do
    model = create(:model, length: 10.0, beam: 5.0, height: 3.0, mass: 1000.0)

    model.update!(length: nil, beam: nil, height: nil, mass: nil)

    assert_equal [0, 0, 0, 0], model.reload.attributes.values_at("length", "beam", "height", "mass")
  end

  # The loader rewrites sc_* on every import while the curated columns -- the
  # ones fits? and the public payload read -- stay put. Nothing kept them in
  # step, so this is how the drift becomes findable.
  test "#dimensions_drifted finds a curated value that disagrees with the game files" do
    same = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 10.0, sc_beam: 5.0, sc_height: 3.0)
    drifted = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 12.0, sc_beam: 5.0, sc_height: 3.0)

    results = Model.dimensions_drifted

    assert_includes results, drifted
    assert_not_includes results, same
  end

  test "#dimensions_drifted ignores a model the loader never touched" do
    untouched = create(:model, length: 10.0, beam: 5.0, height: 3.0, sc_length: nil)

    assert_not_includes Model.dimensions_drifted, untouched
  end

  # The game files can describe a hull without giving every axis. A curated
  # height against no game-file height is still a difference worth seeing, and
  # `<>` would be NULL there and drop the row.
  test "#dimensions_drifted sees a null on the game-file side" do
    partial = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 10.0, sc_beam: 5.0, sc_height: nil)

    assert_includes Model.dimensions_drifted, partial
  end

  # "No" on the filter has to answer the opposite question. Falling through to
  # everything would make it indistinguishable from clearing the filter.
  test "#dimensions_drifted passed false is the models that agree" do
    same = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 10.0, sc_beam: 5.0, sc_height: 3.0)
    drifted = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 12.0, sc_beam: 5.0, sc_height: 3.0)
    untouched = create(:model, length: 10.0, beam: 5.0, height: 3.0, sc_length: nil)

    results = Model.dimensions_drifted(false)

    assert_includes results, same
    assert_not_includes results, drifted
    assert_not_includes results, untouched
  end

  test "#hangar_link_slug returns the legacy_slug when present" do
    manufacturer = create(:manufacturer, code: "DRAK")
    model = create(:model, name: "Corsair", manufacturer:)
    model.update_columns(legacy_slug: "corsair", slug: "drak-corsair")

    assert_equal "corsair", model.hangar_link_slug
  end

  test "#hangar_link_slug strips the manufacturer code prefix when no legacy_slug" do
    manufacturer = create(:manufacturer, code: "DRAK")
    model = create(:model, name: "Corsair", manufacturer:)
    model.update_columns(legacy_slug: nil, slug: "drak-corsair")

    assert_equal "corsair", model.hangar_link_slug
  end

  test "#hangar_link_slug returns the slug unchanged when it lacks the manufacturer prefix" do
    manufacturer = create(:manufacturer, code: "DRAK")
    model = create(:model, name: "Corsair", manufacturer:)
    model.update_columns(legacy_slug: nil, slug: "corsair")

    assert_equal "corsair", model.hangar_link_slug
  end

  test "#personal_inventory_label keeps the fraction most ships store in" do
    model = create(:model, name: "Cutlass Red", personal_inventory: 3.43)

    assert_equal "3.43 SCU", model.personal_inventory_label
  end

  test "#personal_inventory_label is blank without a storage container" do
    model = create(:model, name: "No Storage", personal_inventory: nil)

    assert_nil model.personal_inventory_label
  end

  # Every test here makes the build **disagree** with the column. While the
  # loader writes both they are identical, so a passing test would otherwise
  # prove nothing about which side answered.
  test "a model in the current build reads that build's mechanics" do
    model = create(:model, mass: 100.0, scm_speed: 50.0)
    create(:model_build, model:, mass: 999.0, scm_speed: 111.0)

    assert_equal 999.0, model.reload.mass
    assert_equal 111.0, model.scm_speed
  end

  # The column holds whatever environment loaded last; a build without services
  # has none, whatever another environment wrote there.
  test "a model whose build provides no landing services shows none from the column" do
    model = create(:model, landing_services: %w[repair rearm])
    create(:model_build, model:)

    assert_nil model.reload.landing_services
  end

  test "a model whose build has no servicing areas shows none from the column" do
    model = create(:model, servicing_areas: [{"key" => "a#b", "width" => 1, "length" => 2, "height" => 3}])
    create(:model_build, model:)

    assert_nil model.reload.servicing_areas
  end

  test "a blank name for a servicing area is left out" do
    model = create(:model, servicing_area_names: {"a#b" => "  Vehicle bay ", "a#c" => " "})

    assert_equal({"a#b" => "Vehicle bay"}, model.servicing_area_names)
  end

  # A hangar entry pointing at a ship the export dropped still has to resolve, so
  # the last build of this environment answers rather than nothing.
  test "a model the current build dropped reads the last build that described it" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, version: "0.0.1-live.1", mass: 777.0)
    # Something else has to carry the configured build. With nothing loaded at
    # it, `ScData::Source#served` falls back to the newest build there is --
    # which in a test that creates exactly one is the very build it means to
    # call dropped.
    create(:model_build, model: create(:model), version: ScData::Source.version)

    assert_nil model.reload.build
    assert_equal 777.0, model.mass
  end

  test "the current build wins over an earlier one" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, version: "0.0.1-live.1", mass: 777.0)
    create(:model_build, model:, mass: 999.0)

    assert_equal 999.0, model.reload.mass
  end

  # Every concept ship, and every ship the export dropped before the build table
  # existed. 31 of 246 models in a full dataset have no build at all.
  test "a model with no build at all falls back to its own columns" do
    model = create(:model, mass: 100.0, scm_speed: 50.0)

    assert_nil model.build
    assert_equal 100.0, model.mass
    assert_equal 50.0, model.scm_speed
  end

  # The build carries no `rsi_*` column, and the matrix is deliberately not a
  # read layer: for a ship with no build the column already holds the matrix
  # value, and for one the export dropped it holds a real game-file value.
  test "the ship matrix does not override what a build says" do
    model = create(:model, mass: 100.0, rsi_mass: 555.0)
    create(:model_build, model:, mass: 999.0)

    assert_equal 999.0, model.reload.mass
  end

  test "a flight-ready ship the game files know takes its cargo from its holds" do
    holdless = create(:model, production_status: "flight-ready", cargo: 102.0, rsi_cargo: 102.0)
    create(:model_build, model: holdless, cargo_holds: [])
    bigger_holds = create(:model, production_status: "flight-ready", cargo: 40.0)
    create(:model_build, model: bigger_holds, cargo_holds: [{"capacity" => 32}, {"capacity" => 32}])

    [holdless, bigger_holds].each { |model| model.reload.save! }

    assert_equal 0.0, holdless.reload.cargo
    assert_equal 64.0, bigger_holds.reload.cargo
  end

  test "a ship whose holds have no rows gets them on its next save" do
    hold = {"name" => "hardpoint_cargo_garage_a", "capacity" => 192,
            "dimensions" => {"x" => 7.5, "y" => 10.0, "z" => 5.0},
            "max_container_size" => {"size" => 32, "dimensions" => {"x" => 10.0, "y" => 2.5, "z" => 2.5}},
            "limits" => {"min" => {"dimensions" => {"x" => 1.25, "y" => 1.25, "z" => 1.25}, "capacity" => 1},
                         "max" => {"dimensions" => {"x" => 2.5, "y" => 10.0, "z" => 2.5}, "capacity" => 32}}}
    model = create(:model, production_status: "flight-ready", cargo: 192.0)
    create(:model_build, model:, cargo_holds: [hold])
    model.cargo_holds_db.delete_all

    model.reload.save!

    assert_equal ["hardpoint_cargo_garage_a"], model.cargo_holds_db.reload.pluck(:name)
    assert_equal 192.0, model.reload.cargo
  end

  test "a ship flagged to keep its cargo keeps the figure entered" do
    model = create(:model, production_status: "flight-ready", cargo: 5400.0, keep_cargo: true)
    create(:model_build, model:, cargo_holds: [])

    model.reload.save!

    assert_equal 5400.0, model.reload.cargo
  end

  test "max cargo adds the largest cargo module of each slot to the hull" do
    model = create(:model, cargo: 2.0, keep_cargo: true)
    {
      ["hardpoint_front_module", 38.0] => {},
      ["hardpoint_front_module", 10.0] => {},
      ["hardpoint_rear_module", 36.0] => {},
      ["hardpoint_rear_module", 99.0] => {hidden: true},
      ["hardpoint_rear_module", 98.0] => {active: false},
      [nil, 6.0] => {},
      [nil, 4.0] => {}
    }.each do |(slot, cargo), attributes|
      create(:module_hardpoint, model:, slot:, model_module: create(:model_module, cargo:, **attributes))
    end

    assert_equal 82.0, model.reload.max_cargo
    assert_equal "82 SCU", model.max_cargo_label
    assert_equal 82.0, Model.where(id: model.id).pick(Arel.sql(Model.max_cargo_sql)).to_f
  end

  # A hangar filtering on a model column turns every `includes` below the
  # vehicle into one joined query, which drops any custom select. Joining only
  # these, as all of `Vehicle.rendered_associations` passes Postgres' column limit.
  test "max cargo survives the cargo modules being eager loaded" do
    model = create(:model, cargo: 2.0, keep_cargo: true)
    create(:module_hardpoint, model:, slot: "hardpoint_module", model_module: create(:model_module, cargo: 6.0))
    vehicle = create(:vehicle, model:)

    loaded = Vehicle.includes(model: {cargo_module_hardpoints: :model_module}).where(models: {id: model.id}).find(vehicle.id)

    assert_in_delta 8.0, loaded.model.max_cargo
  end

  test "max cargo of a ship without cargo modules is its own cargo" do
    model = create(:model, cargo: 64.0, keep_cargo: true)
    create(:module_hardpoint, model:, model_module: create(:model_module))

    assert_equal 64.0, model.reload.max_cargo
    assert_equal 64.0, Model.where(id: model.id).pick(Arel.sql(Model.max_cargo_sql)).to_f
  end

  test "a flying ship the game files do not know keeps the official cargo figure" do
    model = create(:model, production_status: "flight-ready", cargo: 96.0, rsi_cargo: 96.0)

    model.save!

    assert_equal 96.0, model.reload.cargo
  end

  test "a ship not yet flying keeps the official cargo figure" do
    model = create(:model, production_status: "in-concept", cargo: 102.0, rsi_cargo: 102.0)
    create(:model_build, model:, cargo_holds: [])

    model.reload.save!

    assert_equal 102.0, model.reload.cargo
  end

  test "holds saved for another source do not reach the cargo column" do
    model = create(:model, production_status: "flight-ready", cargo: 40.0)
    create(:model_build, model:, cargo_holds: [{"capacity" => 40}])
    ptu = ScData::Source.configured.find { |source| source.environment == "ptu" }

    ScData::Source.with(ptu) { model.reload.update!(cargo_holds: [{"capacity" => 64}]) }

    assert_equal 40.0, model.reload.cargo
  end

  # A patch that moves a ship's grid off the hull and into a module: the column
  # still holds the default environment's hull, and adding the module to it
  # counts the grid twice.
  test "another source reads its own build's hull cargo" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model, production_status: "flight-ready", cargo: 16.0)
    create(:model_build, model:, environment: "live", version: "1.0.0", cargo: 16.0, cargo_holds: [{"capacity" => 16}])
    create(:model_build, model:, environment: "ptu", version: "1.1.0", cargo: 0.0)
    create(:module_hardpoint, model:, slot: "hardpoint_module", model_module: create(:model_module, cargo: 16.0))

    ScData::Source.with(ScData::Source.find("ptu")) do
      model = Model.find(model.id)

      assert_equal 0.0, model.cargo
      assert_nil model.cargo_holds
      assert_equal 16.0, model.max_cargo
      assert_equal 16.0, Model.where(id: model.id).pick(Arel.sql(Model.max_cargo_sql)).to_f
    end

    model = Model.find(model.id)

    assert_equal 16.0, model.cargo
    assert_equal 32.0, model.max_cargo
  end

  test "another source keeps the figure of a ship flagged to keep its cargo" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model, production_status: "flight-ready", cargo: 5400.0, keep_cargo: true)
    create(:model_build, model:, environment: "ptu", version: "1.1.0", cargo: 0.0)

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal 5400.0, Model.find(model.id).cargo
      assert_equal 5400.0, Model.where(id: model.id).pick(Arel.sql(Model.max_cargo_sql)).to_f
    end
  end

  test "another source keeps the column for a build that records no hull figure" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model, production_status: "flight-ready", cargo: 40.0)
    create(:model_build, model:, environment: "ptu", version: "1.1.0")

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal 40.0, Model.find(model.id).cargo
      assert_equal 40.0, Model.where(id: model.id).pick(Arel.sql(Model.max_cargo_sql)).to_f
    end
  end

  test "a model whose build has no cargo holds shows none from the column" do
    model = create(:model, cargo_holds: [{"capacity" => 16}])
    create(:model_build, model:)

    assert_nil model.reload.cargo_holds
  end

  test "the ship matrix does not override the column when there is no build" do
    model = create(:model, mass: 100.0, rsi_mass: 555.0)

    assert_equal 100.0, model.mass
  end

  # All five, because the reader falls through to the column only on nil and a
  # raw YAML string is not nil -- the shape that broke the components loader.
  test "a serialized fact read off the build keeps its structure" do
    cargo_holds = [{"capacity" => 6, "dimensions" => {"x" => 1.25}}]
    refuel_boom = {"name" => "refuel_boom", "rate" => 5.0}
    model = create(:model, cargo_holds: [{"capacity" => 1}])
    create(:model_build, model:, cargo_holds:, refuel_boom:)

    model.reload

    assert_equal cargo_holds, model.cargo_holds
    assert_equal refuel_boom, model.refuel_boom
  end

  test "a jsonb fact read off the build keeps its structure" do
    hull_parts = [{"name" => "hull_front", "health" => 12_000.0}]
    model = create(:model)
    create(:model_build, model:, hull_parts:)

    assert_equal hull_parts, model.reload.hull_parts
  end

  test "#update_with_facts writes the correction to the build as well" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, mass: 999.0)

    assert model.reload.update_with_facts(mass: 250.0)

    assert_equal 250.0, model.build.reload.mass
    assert_equal 250.0, model.reload.mass
  end

  test "#update_with_facts gives the build the cargo its corrected holds take" do
    model = create(:model)
    create(:model_build, model:, cargo: 16.0, cargo_holds: [{"capacity" => 16}])

    assert model.reload.update_with_facts(cargo_holds: [{"capacity" => 16}, {"capacity" => 16}])

    assert_in_delta 32.0, model.build.reload.cargo
  end

  # `author_id` and `update_reason` are `attr_accessor`s for paper_trail's meta,
  # and the admin controller merges them into the same hash the build is sliced
  # from.
  test "#update_with_facts keeps paper_trail's meta off the build" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, mass: 999.0)

    assert model.reload.update_with_facts(mass: 250.0, update_reason: :custom, author_id: nil)

    assert_equal 250.0, model.build.reload.mass
  end

  test "#update_with_facts leaves a dropped model's build alone" do
    model = create(:model, mass: 100.0)
    old = create(:model_build, model:, version: "0.0.1-live.1", mass: 777.0)
    create(:model_build, model: create(:model), version: ScData::Source.version)

    assert model.reload.update_with_facts(mass: 250.0)

    assert_equal 777.0, old.reload.mass
  end

  # Filtering and sorting, made to disagree with the column -- while the loader
  # writes both they are identical, so a passing test would prove nothing.
  test "filters on the mass the build carries, not the column" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, mass: 999_999.0)

    assert_includes Model.ransack(mass_gteq: 500_000).result, model
    assert_not_includes Model.ransack(mass_lteq: 500).result, model
  end

  test "sorts by the speed the build carries, not the column" do
    slow = create(:model, name: "Zzz", scm_speed: 900.0)
    fast = create(:model, name: "Aaa", scm_speed: 10.0)
    create(:model_build, model: slow, scm_speed: 10.0)
    create(:model_build, model: fast, scm_speed: 900.0)

    assert_equal [fast, slow], Model.where(id: [slow.id, fast.id]).ransack(sorts: "scm_speed desc").result.to_a
  end

  # 31 of 246 models in a full dataset are concept ships no build describes. A
  # filter that dropped them would empty the catalogue of everything not flying.
  test "a model with no build is still found by what its column says" do
    model = create(:model, mass: 4_242.0)

    assert_nil model.build
    assert_includes Model.ransack(mass_gteq: 4_000).result, model
  end

  test "an older build does not answer a filter" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, version: "0.0.1-live.1", mass: 999_999.0)
    create(:model_build, model: create(:model), version: ScData::Source.version)

    assert_not_includes Model.ransack(mass_gteq: 500_000).result, model,
      "only the build we are on decides a filter"
    assert_includes Model.ransack(mass_lteq: 500).result, model
  end

  # The reason this uses a subquery rather than the joined alias the other three
  # catalogues use: ransack builds the association join itself, so an expression
  # naming an alias nobody joined raises PG::UndefinedTable.
  test "a vehicle sorts by a model fact through its association" do
    slow = create(:model, name: "Zzz", mass: 900.0)
    fast = create(:model, name: "Aaa", mass: 10.0)
    create(:model_build, model: slow, mass: 10.0)
    create(:model_build, model: fast, mass: 900.0)
    user = create(:user)
    a = create(:vehicle, model: slow, user:)
    b = create(:vehicle, model: fast, user:)

    assert_equal [b, a], user.vehicles.ransack(sorts: "model_mass desc").result.to_a
  end

  test "a vehicle filters on a model fact through its association" do
    model = create(:model, mass: 100.0)
    create(:model_build, model:, mass: 999_999.0)
    user = create(:user)
    vehicle = create(:vehicle, model:, user:)

    assert_includes user.vehicles.ransack(model_mass_gteq: 500_000).result, vehicle
  end

  # `fuel_consumption` is a game-file fact like the rest -- summed from every
  # thruster the loadout fits. It was missed when the build table was created
  # because the loader assigned it to the record instead of putting it through
  # `update_params`, so a grep for what the loader writes did not find it.
  test "reads fuel consumption off the build" do
    model = create(:model, fuel_consumption: 1.0)
    create(:model_build, model:, fuel_consumption: 42.5)

    assert_equal 42.5, model.reload.fuel_consumption
  end

  test "falls back to the column for a model with no build" do
    model = create(:model, fuel_consumption: 1.0)

    assert_nil model.build
    assert_equal 1.0, model.fuel_consumption
  end

  # Returning rather than assigning is the point, and the column is the only place
  # it shows: an assignment here is shadowed by the reader, which answers from the
  # build, so it would never be noticed.
  test "#fuel_consumption_from_hardpoints returns the sum without assigning it" do
    model = create(:model, fuel_consumption: 1.0)
    create(:model_build, model:, fuel_consumption: 42.5)
    model.reload

    assert_equal 0.0, model.fuel_consumption_from_hardpoints, "no thrusters fitted"
    assert_equal 1.0, model.read_attribute(:fuel_consumption), "the column was not touched"
    assert_not model.changed?, "nothing was assigned"
  end

  # The Scorpius's four mains: 15.2 MN at 1.274 µSCU/s per 10 kN is 1936.48
  # µSCU/s, which erkul rounds to 1936.5.
  test "#fuel_consumption_from_hardpoints sums what every thruster draws at full thrust" do
    model = create(:model)
    main = create(:component, category: "thrusters", type_data: {
      "thruster_type" => "Main", "thrust_capacity" => 3_800_000.0, "fuel_burn_scu_per10_k_newton" => 1.274e-06
    })
    legacy = create(:component, category: "thrusters", type_data: {
      "thruster_type" => "Retro", "thrust_capacity" => 2_000_000.0, "fuel_burn_rate_per10_k_newton" => 0.03125
    })
    4.times { create(:hardpoint, parent: model, component: main) }
    create(:hardpoint, parent: model, component: legacy)

    assert_in_delta 1936.48, model.reload.fuel_consumption_from_hardpoints
  end

  test "#update_with_facts carries a fuel consumption correction to the build" do
    model = create(:model, fuel_consumption: 1.0)
    create(:model_build, model:, fuel_consumption: 42.5)

    assert model.reload.update_with_facts(fuel_consumption: 7.5)

    assert_equal 7.5, model.build.reload.fuel_consumption
  end

  # Newton's second law over what the export gives: every thruster's
  # `thrust_capacity` in newtons, and the ship's mass.
  test "derives its accelerations from the thrusters it carries" do
    model = create(:model, mass: 1_000.0)
    main = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thrust_capacity" => 50_000.0})
    retro = create(:component, category: "thrusters", type_data: {"thruster_type" => "Retro", "thrust_capacity" => 20_000.0})
    create(:hardpoint, parent: model, component: main)
    create(:hardpoint, parent: model, component: retro)

    assert_equal({main_acceleration: 50.0, retro_acceleration: 20.0}, model.reload.accelerations_from_hardpoints)
  end

  # The cleanup retires a slot rather than destroying it, so a thruster
  # port a build dropped keeps its row -- and used to keep contributing thrust,
  # because this read every game-file slot the model had ever had. That is not a
  # two-environment problem: it fires on the next live patch that drops a port.
  test "leaves out a thruster this build no longer describes" do
    model = create(:model, mass: 1_000.0)
    main = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thrust_capacity" => 25_000.0})

    create(:hardpoint, parent: model, component: main, source: :game_files)
    dropped = create(:hardpoint, :without_build, parent: model, component: main, source: :game_files)
    create(:hardpoint_build, hardpoint: dropped, environment: "live", version: "0.0.1-live.1")

    assert_equal 25.0, model.reload.accelerations_from_hardpoints[:main_acceleration],
      "one thruster of 25kN over 1000kg, not two"
  end

  test "sums every thruster of the same kind" do
    model = create(:model, mass: 1_000.0)
    main = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thrust_capacity" => 25_000.0})
    2.times { create(:hardpoint, parent: model, component: main) }

    assert_equal 50.0, model.reload.accelerations_from_hardpoints[:main_acceleration]
  end

  test "leaves vertical thrusters out of its forward acceleration" do
    model = create(:model, mass: 1_000.0)
    main = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thruster_class" => "main", "thrust_capacity" => 25_000.0})
    vtol = create(:component, category: "thrusters", type_data: {"thruster_type" => "Main", "thruster_class" => "vtol", "thrust_capacity" => 10_000.0})
    create(:hardpoint, parent: model, component: main)
    create(:hardpoint, parent: model, component: vtol)

    assert_equal 25.0, model.reload.accelerations_from_hardpoints[:main_acceleration]
  end

  # Manoeuvring thrusters turn the ship rather than move it along, so neither
  # figure counts them -- and a ship with nothing but those has nothing to say,
  # not a zero. A stored zero would claim it cannot move.
  test "leaves manoeuvring thrusters out, and says nothing rather than zero" do
    model = create(:model, mass: 1_000.0)
    mav = create(:component, category: "thrusters", type_data: {"thruster_type" => "Maneuver", "thrust_capacity" => 90_000.0})
    create(:hardpoint, parent: model, component: mav)

    assert_empty model.reload.accelerations_from_hardpoints
  end

  # The catalogue predates the export naming `thruster_type`, so a load older than
  # that produces nothing rather than zeros.
  test "says nothing for a thruster the export gave no type" do
    model = create(:model, mass: 1_000.0)
    untyped = create(:component, category: "thrusters", type_data: {"thrust_capacity" => 90_000.0})
    create(:hardpoint, parent: model, component: untyped)

    assert_empty model.reload.accelerations_from_hardpoints
  end

  test "gives no figures for a model with no mass" do
    model = create(:model, mass: 0)

    assert_empty model.accelerations_from_hardpoints
  end

  test "reads its accelerations off the build" do
    model = create(:model, main_acceleration: 1.0, retro_acceleration: 1.0)
    create(:model_build, model:, main_acceleration: 61.5, retro_acceleration: 30.25)

    assert_equal 61.5, model.reload.main_acceleration
    assert_equal 30.25, model.retro_acceleration
  end

  # What the four dropped columns were really holding, now derived rather than
  # stored -- the same number written twice is what made them go stale.
  test "expresses the times the dropped columns used to hold" do
    model = create(:model)
    create(
      :model_build,
      model:, scm_speed: 200.0, max_speed: 1_000.0,
      main_acceleration: 50.0, retro_acceleration: 20.0
    )
    model.reload

    assert_equal 4.0, model.seconds_to_scm_speed
    assert_equal 10.0, model.seconds_to_stop_from_scm_speed
    assert_equal 20.0, model.seconds_to_max_speed
  end

  test "gives no time when an acceleration is missing" do
    model = create(:model, scm_speed: 200.0, main_acceleration: nil, retro_acceleration: nil)

    assert_nil model.seconds_to_scm_speed
    assert_nil model.seconds_to_stop_from_scm_speed
  end

  # `in_game` used to be one boolean set from whichever environment loaded last,
  # so a ptu load overwrote what live had said. A build row carries its
  # environment, so the same question now has a different answer per source.
  test "is in game when the build we are on describes it" do
    model = create(:model)

    assert_not_predicate model, :in_game?

    create(:model_build, model:)

    assert_predicate model.reload, :in_game?
  end

  test "is not in game when only an older build describes it" do
    model = create(:model)
    create(:model_build, model:, version: "0.0.1-live.1")
    create(:model_build, model: create(:model), version: ScData::Source.version)

    assert_not_predicate model.reload, :in_game?
  end

  test "answers differently per source" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    model = create(:model)
    create(:model_build, model:, environment: "ptu", version: "1.1.0")

    assert_not_predicate model.reload, :in_game?, "live does not ship it"

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_predicate model.reload, :in_game?, "ptu does"
    end
  end

  test "the filter keeps its name and follows the source" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.1.0"}, default: "live"})
    shipped = create(:model)
    create(:model_build, model: shipped, environment: "ptu", version: "1.1.0")
    concept = create(:model)

    assert_empty Model.ransack(in_game_eq: true).result

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal [shipped], Model.ransack(in_game_eq: true).result.to_a
      assert_equal [concept], Model.ransack(in_game_eq: false).result.to_a
    end
  end

  # A build of the same environment at another version must not answer, or every
  # ship that ever shipped would read as current.
  test "the filter ignores a build of another version" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0"}, default: "live"})
    model = create(:model)
    create(:model_build, model:, environment: "live", version: "0.9.0")
    other = create(:model)
    create(:model_build, model: other, environment: "live", version: "1.0.0")

    assert_equal [other], Model.ransack(in_game_eq: true).result.to_a
    assert_equal [model], Model.ransack(in_game_eq: false).result.to_a
  end

  # Same version, other environment: ptu and live carry the same version string
  # while shipping different data, so the environment has to be part of it.
  test "the filter ignores a build of another environment at the same version" do
    Rails.configuration.stubs(:sc_data).returns({sources: {live: "1.0.0", ptu: "1.0.0"}, default: "live"})
    model = create(:model)
    create(:model_build, model:, environment: "ptu", version: "1.0.0")

    assert_empty Model.ransack(in_game_eq: true).result

    ScData::Source.with(ScData::Source.find("ptu")) do
      assert_equal [model], Model.ransack(in_game_eq: true).result.to_a
    end
  end

  # 31 of 246 models are concept ships no build will ever describe. `in_game` is
  # not what decides whether they are in the catalogue.
  test "a concept ship stays in the catalogue while not being in game" do
    concept = create(:model, hidden: false, active: true)

    assert_not_predicate concept, :in_game?
    assert_includes Model.visible.active, concept
  end

  test "going on sale opens a sale" do
    model = create(:model, on_sale: false)

    model.update!(on_sale: true)

    assert_equal 1, model.sales.count
    assert_predicate model.sales.last, :ongoing?
  end

  test "coming off sale closes the open sale" do
    model = create(:model, on_sale: false)
    model.update!(on_sale: true)

    model.update!(on_sale: false)

    sale = model.sales.sole
    assert_not_predicate sale, :ongoing?
    assert_not_nil sale.ended_at
  end

  # The store sync writes the flag on every run, so a save that does not change
  # it must not look like a new sale.
  test "saving an already discounted model does not open a second sale" do
    model = create(:model, on_sale: false)
    model.update!(on_sale: true)

    model.update!(name: "Renamed")
    model.update!(on_sale: true)

    assert_equal 1, model.sales.count
  end

  test "a second sale opens its own row" do
    model = create(:model, on_sale: false)
    model.update!(on_sale: true)
    model.update!(on_sale: false)

    model.update!(on_sale: true)

    assert_equal 2, model.sales.count
    assert_equal 1, model.sales.ongoing.count
  end

  test "#last_sale returns the most recently started one" do
    model = create(:model)
    create(:model_sale, :finished, model:, started_at: 1.year.ago, ended_at: 11.months.ago)
    newest = create(:model_sale, model:, started_at: 1.week.ago, ended_at: nil)

    assert_equal newest, model.last_sale
  end

  test "#average_days_between_sales needs two sales to have a gap" do
    model = create(:model)
    create(:model_sale, :finished, model:)

    assert_nil model.average_days_between_sales
  end

  test "#average_days_between_sales measures start to start" do
    model = create(:model)
    create(:model_sale, :finished, model:, started_at: 100.days.ago, ended_at: 96.days.ago)
    create(:model_sale, :finished, model:, started_at: 60.days.ago, ended_at: 56.days.ago)
    create(:model_sale, model:, started_at: 20.days.ago, ended_at: nil)

    assert_equal 40.0, model.average_days_between_sales
  end

  test "a running sale has no duration yet" do
    sale = create(:model_sale, ended_at: nil)

    assert_nil sale.duration_in_days
  end

  test "a finished sale knows how long it ran" do
    sale = create(:model_sale, started_at: 10.days.ago, ended_at: 7.days.ago)

    assert_equal 3.0, sale.duration_in_days
  end

  test "a sale cannot end before it started" do
    sale = build(:model_sale, started_at: 1.day.ago, ended_at: 2.days.ago)

    assert_not_predicate sale, :valid?
    assert_predicate sale.errors[:ended_at], :present?
  end

  test "publishing a ship from the matrix announces it" do
    model = create(:model, hidden: true, rsi_id: 999)

    assert_difference("Notifications::NewModelJob.jobs.size", 1) do
      model.update!(hidden: false)
    end
  end

  test "publishing a ship from the game files announces it" do
    model = create(:model, hidden: true, rsi_id: nil, rsi_chassis_id: nil)

    assert_difference("Notifications::NewModelJob.jobs.size", 1) do
      model.update!(hidden: false)
    end
  end

  test "a hidden ship is not announced" do
    assert_no_difference("Notifications::NewModelJob.jobs.size") do
      create(:model, hidden: true)
    end
  end

  test "later saves of a published ship do not announce it again" do
    model = create(:model, hidden: true)
    model.update!(hidden: false)

    assert_no_difference("Notifications::NewModelJob.jobs.size") do
      model.update!(rsi_id: 1000, mass: 1)
    end
  end

  test "a ship already announced is not announced when published again" do
    model = create(:model, notified: true)
    model.update!(hidden: true)

    assert_no_difference("Notifications::NewModelJob.jobs.size") do
      model.update!(hidden: false)
    end
  end
end

# The ladder a berth is measured against. Curated rather than derived — the
# Cyclone's recorded beam is wider than an Ursa's and would place it a class too
# high — so the only guards are that a value is on the ladder and that a ship
# does not carry one.
class ModelVehicleSizeTest < ActiveSupport::TestCase
  test "a vehicle may carry a size from the ladder" do
    model = build(:model, size: "vehicle", vehicle_size: "large")

    assert_predicate model, :valid?
  end

  test "a value off the ladder is refused" do
    model = build(:model, size: "vehicle", vehicle_size: "enormous")

    assert_not model.valid?
    assert_includes model.errors.attribute_names, :vehicle_size
  end

  test "a ship carries none" do
    model = build(:model, size: "small", vehicle_size: "large")

    assert_not model.valid?
    assert_includes model.errors.attribute_names, :vehicle_size
  end

  test "a vehicle without one is fine" do
    model = build(:model, size: "vehicle", vehicle_size: nil)

    assert_predicate model, :valid?
  end

  test "the ladder runs smallest first" do
    assert_equal "extra_extra_small", Model::VEHICLE_SIZES.first
    assert_equal "extra_extra_large", Model::VEHICLE_SIZES.last
  end

  # What a ship inventory's cache key is built from. Attaching artwork writes an
  # Attachment row and leaves the model row untouched, so a key made of the
  # model alone would go on serving the picture the ship used to have.
  test "#image_attachments is empty for a model with no artwork" do
    assert_empty create(:model).image_attachments
  end

  test "#image_attachments picks up artwork as it is attached" do
    model = create(:model)

    model.store_image.attach(
      io: file_fixture("test.png").open,
      filename: "store.png",
      content_type: "image/png"
    )

    assert_equal 1, model.reload.image_attachments.size
  end

  test "#image_attachments changes when the artwork is replaced" do
    model = create(:model)
    model.store_image.attach(
      io: file_fixture("test.png").open,
      filename: "store.png",
      content_type: "image/png"
    )
    before = model.reload.image_attachments.map(&:id)

    model.store_image.attach(
      io: file_fixture("image.jpg").open,
      filename: "store.jpg",
      content_type: "image/jpeg"
    )

    assert_not_equal before, model.reload.image_attachments.map(&:id)
  end
end

# `size` was a free string until the vehicle ladder needed to ask whether a
# model was a vehicle at all.
class ModelSizeTest < ActiveSupport::TestCase
  test "the matrix's capitalisation lands lowercase" do
    model = create(:model, size: "Capital")

    assert_equal "capital", model.size
  end

  test "an empty size is an absent one" do
    model = create(:model, size: "")

    assert_nil model.size
  end

  test "a word the catalogue does not know is refused" do
    model = build(:model, size: "enormous")

    assert_not model.valid?
    assert_includes model.errors.attribute_names, :size
  end

  test "a model without a size is fine" do
    assert_predicate build(:model, size: nil), :valid?
  end

  test "a classification is kept in the catalogue's own words" do
    assert_equal(
      %w[combat multi transport combat multi],
      ["Combat", "Multi-Role", "Transporter", "Destroyer", "Starter"].map { |word| create(:model, classification: word).classification }
    )
  end

  test "an unknown classification is refused" do
    model = build(:model, classification: "explorer")

    assert_not model.valid?
    assert_includes model.errors.attribute_names, :classification
  end

  test "a fighter tier brings fighter along, and a capital class warship" do
    assert_equal %w[heavy_fighter fighter bomber], create(:model, foci: %w[bomber heavy_fighter]).foci
    assert_equal %w[destroyer warship], create(:model, foci: %w[destroyer]).foci
  end

  test "the labels leave out an umbrella its own key already says" do
    assert_equal ["Destroyer"], build(:model, foci: %w[destroyer warship]).foci_labels
    assert_equal ["Fighter"], build(:model, foci: %w[fighter]).foci_labels
  end

  test "a focus the catalogue does not know is refused" do
    model = build(:model, foci: %w[turret])

    assert_not model.valid?
    assert_includes model.errors.attribute_names, :foci
  end

  test "the classification filters list each one once" do
    create(:model, classification: "Combat")
    create(:model, classification: "combat")

    assert_equal ["combat"], Model.classification_filters.map(&:value).grep("combat")
  end

  test "the filters offer exactly what the column may hold" do
    assert_equal Model::SIZES, Model.size_filters.map(&:value)
  end

  test "every classification and size has a label in every locale" do
    I18n.available_locales.each do |locale|
      Model::CLASSIFICATIONS.each do |key|
        assert I18n.exists?("filter.model.classification.items.#{key}", locale), "#{locale}: classification #{key}"
      end
      Model::SIZES.each do |key|
        assert I18n.exists?("filter.model.size.items.#{key}", locale), "#{locale}: size #{key}"
      end
    end
  end

  test "classification and size labels follow the request's locale" do
    I18n.with_locale(:fr) do
      assert_equal "Terrestre", Model.classification_label("ground")
      assert_equal "Véhicule", Model.size_label("vehicle")
      assert_equal "Terrestre", Model.classification_filters.find { |filter| filter.value == "ground" }.label
    end

    assert_equal "Ground", Model.classification_label("ground")
    assert_nil Model.size_label(nil)
  end

  test "a list preloads no detail-only attachment" do
    preloaded = Model.list_attachment_preloads.map { |preload| preload.keys.first }

    assert_includes preloaded, :angled_view_attachment
    assert_includes preloaded, :holo_lite_attachment
    Model::DETAIL_ATTACHMENT_NAMES.each do |name|
      assert_not_includes preloaded, :"#{name}_attachment"
    end
  end
end
