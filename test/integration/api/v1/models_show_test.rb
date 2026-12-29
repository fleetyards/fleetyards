# frozen_string_literal: true

require "openapi_helper"

class Api::V1::ModelsShowTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/models/{slug}" do
    parameter name: "slug", in: :path, schema: {type: :string}, description: "Model slug", required: true

    get("Model Detail") do
      operationId "model"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::V1::Schemas::Models::ModelExtended
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  test "GET /models/:slug shows a ship without a store image by its angled view" do
    model = create(:model)
    model.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal model.reload.angled_view.blob.signed_id, parsed_body.dig("media", "storeImage", "signedId")
    end
  end

  test "GET /models/:slug shows a ship without a store image by its coloured angled view" do
    model = create(:model)
    model.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")
    model.angled_view_colored.attach(io: file_fixture("test.png").open, filename: "angled-colored.png", content_type: "image/png")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal model.reload.angled_view_colored.blob.signed_id, parsed_body.dig("media", "storeImage", "signedId")
    end
  end

  test "GET /models/:slug prefers the store image over the angled view" do
    model = create(:model, :with_store_image)
    model.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal model.reload.store_image.blob.signed_id, parsed_body.dig("media", "storeImage", "signedId")
    end
  end

  test "GET /models/:slug serves the beds and weapon racks its rooms hold, and no lockers" do
    racks = [{"key" => "Weapon_Rack_Test", "count" => 2, "slots" => [
      {"min_size" => 0, "max_size" => 1, "types" => [{"type" => "WeaponPersonal", "sub_types" => ["Gadget"]}], "required_tags" => ["multitool"]},
      {"min_size" => 1, "max_size" => 4, "types" => [{"type" => "Cargo", "sub_types" => []}]}
    ]}]
    model = create(:model, beds: 4, weapon_racks: racks, lockers: 2)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal 4, parsed_body.dig("metrics", "beds")
      assert_equal [{"key" => "Weapon_Rack_Test", "count" => 2, "slots" => [
        {"minSize" => 0, "maxSize" => 1, "types" => [{"type" => "WeaponPersonal", "subTypes" => ["Gadget"]}], "requiredTags" => ["multitool"]},
        {"minSize" => 1, "maxSize" => 4, "types" => [{"type" => "Cargo", "subTypes" => []}]}
      ]}], parsed_body["weaponRacks"]
      assert_not parsed_body.key?("lockers")
      assert_not parsed_body["metrics"].key?("lockers")
    end
  end

  test "GET /models/:slug serves its ejection seats, and nothing for a ship without any" do
    assert_api_response :get, 200, path_params: {slug: create(:model, ejection_seats: 2).slug} do
      assert_equal 2, parsed_body.dig("metrics", "ejectionSeats")
    end

    assert_api_response :get, 200, path_params: {slug: create(:model).slug} do
      assert_not parsed_body["metrics"].key?("ejectionSeats")
    end
  end

  test "GET /models/:slug serves its fabricator, and nothing for a ship without one" do
    fabricator = {"name" => "RediMake", "bonus" => {"category" => "armor", "time_multiplier" => 0.7}}

    assert_api_response :get, 200, path_params: {slug: create(:model, fabricator:).slug} do
      assert_equal(
        {"name" => "RediMake", "bonus" => {"category" => "armor", "timeMultiplier" => 0.7}},
        parsed_body.dig("metrics", "fabricator")
      )
    end

    assert_api_response :get, 200, path_params: {slug: create(:model).slug} do
      assert_not parsed_body["metrics"].key?("fabricator")
    end
  end

  test "GET /models/:slug serves its medical beds beside what its modules can bring" do
    stock = {"tiers" => [{"tier" => 3, "name" => "Ambulance", "beds" => 3}], "respawn_beds" => 3}
    other = {"tiers" => [{"tier" => 1, "name" => "Hospital", "beds" => 1}], "respawn_beds" => 1}
    model = create(:model, medical_beds: stock)
    [stock, other].each do |medical_beds|
      create(:module_hardpoint, model:, model_module: create(:model_module, medical_beds:), slot: "hardpoint_module")
    end

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal({"tiers" => [{"tier" => 3, "name" => "Ambulance", "beds" => 3}], "respawnBeds" => 3}, parsed_body.dig("metrics", "medicalBeds"))
      assert_equal [
        {"tier" => 1, "name" => "Hospital", "beds" => 1},
        {"tier" => 3, "name" => "Ambulance", "beds" => 3}
      ], parsed_body.dig("metrics", "moduleMedicalBeds")
    end
  end

  test "GET /models/:slug serves nothing for an interior that places no furniture" do
    model = create(:model)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_not parsed_body["metrics"].key?("beds")
      assert_equal [], parsed_body["weaponRacks"]
    end
  end

  test "GET /models/:slug labels a berth from its flagged entry" do
    model = create(:model)
    deck = create(:dock, parent: model, dock_type: :landingpad, ship_size: :large)
    create(:dock_capacity, dock: deck, ladder: :ship, size: "large", quantity: 1)
    create(:dock_capacity, dock: deck, ladder: :ship, size: "medium", quantity: 2, display: true)
    create(:dock, parent: model, dock_type: :hangar, ship_size: :small)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      labels = parsed_body["dockCounts"].to_h { |entry| [entry["type"], entry["label"]] }

      assert_equal({"landingpad" => "2 medium pads", "hangar" => "Small (S)"}, labels)
    end
  end

  test "GET /models/:slug counts berths that read the same as one line" do
    model = create(:model)
    2.times do
      dock = create(:dock, parent: model, dock_type: :hangar, ship_size: :small)
      create(:dock_capacity, dock:, ladder: :ship, size: "small", quantity: 1, display: true)
    end
    other = create(:dock, parent: model, dock_type: :hangar, ship_size: :small)
    create(:dock_capacity, dock: other, ladder: :ship, size: "small", quantity: 4, display: true)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      counts = parsed_body["dockCounts"].to_h { |entry| [entry["label"], entry["count"]] }

      assert_equal({"1 small pad" => 2, "4 small pads" => 1}, counts)
    end
  end

  test "GET /models/:slug names the ships that can carry it" do
    carrier = create(:model, name: "Big Carrier")
    create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar)
    too_small = create(:model, name: "Small Carrier")
    create(:dock, parent: too_small, dock_type: :hangar, length: 8.0, beam: 6.0, height: 4.0)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      names = parsed_body["carriedBy"].map { |entry| entry["name"] }

      assert_includes names, carrier.name
      assert_not_includes names, too_small.name
      assert_equal "hangar", parsed_body["carriedBy"].first["dockType"]
    end
  end

  # Stated, not filtered on: the label says how the ship gets in, and a berth
  # nobody has looked at says nothing rather than guessing.
  test "GET /models/:slug says how a carrier's berth is reached" do
    carrier = create(:model, name: "Ramped Carrier")
    create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar, access: :ramp)
    unrecorded = create(:model, name: "Unrecorded Carrier")
    create(:dock, :with_dimensions, parent: unrecorded, dock_type: :hangar, access: nil)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      entries = parsed_body["carriedBy"].index_by { |entry| entry["name"] }

      assert_equal "Ramp", entries[carrier.name]["accessLabel"]
      assert_not entries[unrecorded.name].key?("accessLabel")
    end
  end

  # The Galaxy's med bay carries a vehicle lift and its refinery does not, so a
  # berth that arrives with a module counts -- and says which module, because
  # the carrier is conditional on the owner having mounted it.
  test "GET /models/:slug names a carrier whose berth comes with a module" do
    carrier = create(:model, name: "Modular Carrier")
    model_module = create(:model_module, name: "Med Bay Module")
    create(:module_hardpoint, model: carrier, model_module: model_module)
    create(:dock, :with_dimensions, parent: model_module, dock_type: :hangar)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      entry = parsed_body["carriedBy"].find { |item| item["name"] == carrier.name }

      assert_not_nil entry
      assert_equal "Med Bay Module", entry["moduleName"]
    end
  end

  test "GET /models/:slug says what the carrier's berth is built for" do
    carrier = create(:model, name: "Flagged Carrier")
    dock = create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar)
    create(:dock_capacity, dock:, ladder: :ship, size: "small", quantity: 2, display: true)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      entry = parsed_body["carriedBy"].find { |item| item["name"] == carrier.name }

      assert_equal "2 small pads", entry["capacityLabel"]
    end
  end

  test "GET /models/:slug leaves capacityLabel off a berth with no flagged entry" do
    carrier = create(:model, name: "Unflagged Carrier")
    create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      entry = parsed_body["carriedBy"].find { |item| item["name"] == carrier.name }

      assert_not_nil entry
      assert_nil entry["capacityLabel"]
    end
  end

  test "GET /models/:slug leaves moduleName off a berth built into the hull" do
    carrier = create(:model, name: "Fixed Carrier")
    create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      entry = parsed_body["carriedBy"].find { |item| item["name"] == carrier.name }

      assert_not_nil entry
      assert_nil entry["moduleName"]
    end
  end

  # A hover bike is size vehicle and ground false, so `ground` would have sent it
  # to a hangar instead of a bay.
  test "GET /models/:slug offers a bay to a hover bike" do
    carrier = create(:model, name: "Bay Carrier")
    create(:dock, :with_dimensions, parent: carrier, dock_type: :garage)

    bike = create(:model, length: 4.0, beam: 2.0, height: 2.0, size: "vehicle", ground: false)

    assert_api_response :get, 200, path_params: {slug: bike.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # An unmeasured hull is not compared at all: zeroes would satisfy every upper
  # bound and the answer would be confident and wrong.
  test "GET /models/:slug carries nothing for a model without dimensions" do
    carrier = create(:model)
    create(:dock, :with_dimensions, parent: carrier, dock_type: :hangar)

    unmeasured = create(:model, length: 0, beam: 0, height: 0, size: "small")

    assert_api_response :get, 200, path_params: {slug: unmeasured.slug} do
      assert_empty parsed_body["carriedBy"]
    end
  end

  # The curated answer, through the scope rather than the model: a described
  # berth says what it is built for, and the hall it sits in does not widen it.
  test "GET /models/:slug offers a carrier only what its class takes" do
    carrier = create(:model, name: "Described Carrier")
    dock = create(:dock, parent: carrier, dock_type: :hangar, length: 100, beam: 25, height: 8)
    create(:dock_capacity, dock:, ladder: :ship, size: "extra_small", quantity: 3)

    small = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")
    medium = create(:model, length: 55.0, beam: 30.0, height: 17.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: small.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end

    assert_api_response :get, 200, path_params: {slug: medium.slug} do
      assert_not_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # The Merchantman's case: one berth, no dimensions, and an answer anyway.
  test "GET /models/:slug offers a described carrier nobody measured" do
    carrier = create(:model, name: "Unmeasured Carrier")
    dock = create(:dock, parent: carrier, dock_type: :landingpad, length: nil, beam: nil, height: nil)
    create(:dock_capacity, dock:, ladder: :ship, size: "small", quantity: 1)

    model = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  test "GET /models/:slug offers a carrier that names the ship outright" do
    carrier = create(:model, name: "Naming Carrier")
    dock = create(:dock, parent: carrier, dock_type: :hangar, length: 20, beam: 12, height: 6)
    create(:dock_capacity, dock:, ladder: :ship, size: "extra_extra_small", quantity: 1)

    oversized = create(:model, length: 120.0, beam: 60.0, height: 30.0, size: "large")
    create(:dock_addition, dock:, model: oversized)

    assert_api_response :get, 200, path_params: {slug: oversized.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # The scope has to read the same way as `Dock#fits?`: a berth nobody described
  # answers by its envelope, and a name on it adds to that rather than replacing
  # it.
  test "GET /models/:slug keeps an undescribed carrier's envelope answer beside its names" do
    carrier = create(:model, name: "Naming Undescribed Carrier")
    dock = create(:dock, parent: carrier, dock_type: :hangar, length: 40, beam: 20, height: 10)
    create(:dock_addition, dock:, model: create(:model, name: "Oversized", length: 120.0, beam: 60.0, height: 30.0, size: "large"))

    ordinary = create(:model, length: 20.0, beam: 10.0, height: 5.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: ordinary.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # An unmeasured hull is not compared against anything, but a berth can still
  # name it -- and the carrier list has to say so.
  test "GET /models/:slug offers a carrier that names an unmeasured ship" do
    carrier = create(:model, name: "Naming Carrier For Unmeasured")
    dock = create(:dock, parent: carrier, dock_type: :hangar, length: 40, beam: 20, height: 10)
    unmeasured = create(:model, length: 0, beam: 0, height: 0, size: "small")
    create(:dock_addition, dock:, model: unmeasured)

    assert_api_response :get, 200, path_params: {slug: unmeasured.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # The same answer as `Dock#fits?` for a hull past every box: `capital` is the
  # rung it comes back as, and a capital berth is described at that rung.
  test "GET /models/:slug offers a capital berth a hull larger than every box" do
    carrier = create(:model, name: "Capital Carrier")
    dock = create(:dock, parent: carrier, dock_type: :hangar, length: 300, beam: 200, height: 80)
    create(:dock_capacity, dock:, ladder: :ship, size: "capital", quantity: 1)

    enormous = create(:model, length: 250.0, beam: 180.0, height: 70.0, size: "capital")

    assert_api_response :get, 200, path_params: {slug: enormous.slug} do
      assert_includes parsed_body["carriedBy"].map { |entry| entry["name"] }, carrier.name
    end
  end

  # A ship in a garage is the case that stays impossible.
  test "GET /models/:slug does not offer a garage to a ship" do
    carrier = create(:model)
    create(:dock, :with_dimensions, parent: carrier, dock_type: :garage)

    ship = create(:model, length: 4.0, beam: 2.0, height: 2.0, size: "small")

    assert_api_response :get, 200, path_params: {slug: ship.slug} do
      assert_empty parsed_body["carriedBy"]
    end
  end

  test "GET /models/:slug serves its insurance, penetration multipliers and where parts detach" do
    model = create(:model,
      insurance: {"claim_minutes" => 5.83, "expedited_claim_minutes" => 1.94, "expedite_fee" => 2335.0},
      penetration_multipliers: {"fuse" => 0.7, "component" => 0.0},
      hull_parts: [
        {"name" => "wing", "health" => 600.0, "category" => "secondary", "detach_ratio" => 1.0},
        {"name" => "nose", "health" => 50.0, "category" => "subpart"}
      ])

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      metrics = parsed_body["metrics"]

      assert_equal({"claimMinutes" => 5.83, "expeditedClaimMinutes" => 1.94, "expediteFee" => 2335.0}, metrics["insurance"])
      assert_equal({"fuse" => 0.7, "component" => 0.0}, metrics["penetrationMultipliers"])
      assert_equal [1.0, nil], metrics["hullParts"].pluck("detachRatio")
      assert_not metrics["hullParts"].last.key?("detachRatio")
    end
  end

  test "GET /models/:slug serves the engineering buff on its guns" do
    model = create(:model, weapon_regen_modifier: {"power_ratio" => 1.0, "max_ammo_load" => 9.0, "max_regen_per_second" => 1.0})

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal({"powerRatio" => 1.0, "maxAmmoLoad" => 9.0, "maxRegenPerSecond" => 1.0},
        parsed_body.dig("metrics", "weaponRegenModifier"))
    end
  end

  test "GET /models/:slug leaves the engineering buff off a ship without one" do
    model = create(:model)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_not parsed_body["metrics"].key?("weaponRegenModifier")
    end
  end

  test "GET /models/:slug serves the services the ship provides to a ship landed on it" do
    model = create(:model, landing_services: %w[repair rearm quantum_refuel hydrogen_refuel])

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal %w[repair rearm quantum_refuel hydrogen_refuel], parsed_body["landingServices"]
    end
  end

  test "GET /models/:slug serves where the services apply, by the name an admin gave each area" do
    bay = {"key" => "interior.socpak#GenericShape_vehicle_bay", "name" => "GenericShape_vehicle_bay", "width" => 15.0, "length" => 45.0, "height" => 6.0}
    deck = {"key" => "interior.socpak#GenericShape", "name" => "GenericShape", "width" => 9.0, "length" => 14.0, "height" => 5.0}
    model = create(:model, servicing_areas: [bay, deck], servicing_area_names: {bay["key"] => "Vehicle bay"})

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal [
        {"key" => bay["key"], "name" => "Vehicle bay", "width" => 15.0, "length" => 45.0, "height" => 6.0},
        {"key" => deck["key"], "width" => 9.0, "length" => 14.0, "height" => 5.0}
      ], parsed_body["servicingAreas"]
    end
  end

  test "GET /models/:slug serves no services for a ship that provides none" do
    model = create(:model)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal [], parsed_body["landingServices"]
    end
  end

  test "GET /models/:slug returns the model" do
    model = create(:model, :with_description, :with_store_image, :with_fleetchart_image)

    assert_api_response :get, 200, path_params: {slug: model.slug}
  end

  test "GET /models/:slug returns 404 for unknown model" do
    assert_api_response :get, 404, path_params: {slug: "unknown-model"}
  end

  # Only a holo whose measurement filled the dimensions is exported in meters,
  # which is what placing it at true size in AR relies on.
  test "GET /models/:slug says whether its holo is to scale" do
    measured = create(:model)
    measured.holo.attach(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "plain.glb")
    measured.update_columns(dimensions_measured_at: Time.current)
    unmeasured = create(:model)
    unmeasured.holo.attach(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "plain.glb")
    without_holo = create(:model)
    without_holo.update_columns(dimensions_measured_at: Time.current)

    {measured => true, unmeasured => false, without_holo => false}.each do |model, expected|
      assert_api_response :get, 200, path_params: {slug: model.slug} do
        assert_equal expected, parsed_body["holoToScale"], model.slug
      end
    end
  end

  test "GET /models/:slug carries the rear views and the lighter holos" do
    model = create(:model)
    model.landed_starboard_view.attach(io: File.open(Rails.root.join("test/fixtures/files/test.png")), filename: "landed_starboard.png")
    model.holo_lite.attach(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "flight_holo_lite.glb")

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      media = parsed_body["media"]

      assert_equal "landed_starboard.png", media.dig("landedStarboardView", "name")
      assert_equal "flight_holo_lite.glb", media.dig("holoLite", "name")
      assert_nil media.dig("holoTextured", "url")
    end
  end

  test "GET /models/:slug links the USDZ Quick Look opens" do
    model = create(:model)
    model.holo_usdz.attach(io: StringIO.new("PK\x03\x04#{"\0" * 60}".b), filename: "flight_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      usdz = parsed_body.dig("media", "holoUsdz")

      assert_equal "flight_holo.usdz", usdz["name"]
      assert_match(/flight_holo\.usdz/, usdz["url"])
    end
  end

  test "GET /models/:slug links the USDZ of each pose" do
    model = create(:model)
    model.landed_holo_usdz.attach(io: StringIO.new("PK\x03\x04#{"\0" * 60}".b), filename: "landed_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)
    model.extended_holo_usdz.attach(io: StringIO.new("PK\x03\x04#{"\0" * 60}".b), filename: "extended_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)

    assert_api_response :get, 200, path_params: {slug: model.slug} do
      assert_equal "landed_holo.usdz", parsed_body.dig("media", "landedHoloUsdz", "name")
      assert_equal "extended_holo.usdz", parsed_body.dig("media", "extendedHoloUsdz", "name")
    end
  end
end
