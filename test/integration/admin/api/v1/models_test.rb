# frozen_string_literal: true

require "openapi_helper"

class Admin::Api::V1::ModelsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"admin/v1/schema"

  api_path "/models" do
    post("Create Model") do
      operationId "createModel"
      tags "Models"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ModelCreateInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::ModelExtended
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    get("Models list") do
      operationId "models"
      tags "Models"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: Model.default_per_page}, required: false
      parameter "$ref": "#/components/parameters/SortingParameter"
      parameter name: "q", in: :query,
        schema: ::Admin::V1::Schemas::Queries::ModelQuery,
        style: :deepObject,
        explode: true,
        required: false

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::Models
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/models/{id}" do
    parameter name: "id", in: :path, description: "Model id", schema: {type: :string, format: :uuid}

    delete("Destroy Model") do
      operationId "destroyModel"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::ModelExtended
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    get("Model Detail") do
      operationId "model"
      tags "Models"
      produces "application/json"

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::ModelExtended
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    put("Update Model") do
      operationId "updateModel"
      tags "Models"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::Admin::V1::Schemas::Inputs::ModelUpdateInput

      response(200, "successful") do
        schema ::Admin::V1::Schemas::Models::ModelExtended
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  USDZ_BYTES = "PK\x03\x04#{"\0" * 60}".b

  setup do
    @user = create(:admin_user, resource_access: [:models])
  end

  # POST /models
  test "POST /models creates a model" do
    manufacturer = create(:manufacturer)
    sign_in @user

    assert_api_response :post, 200, body: {name: "Enterprise", manufacturerId: manufacturer.id} do
      assert_equal "Enterprise", parsed_body["name"]
    end
  end

  test "POST /models returns 401 when not signed in" do
    manufacturer = create(:manufacturer)

    assert_api_response :post, 401, body: {name: "x", manufacturerId: manufacturer.id}
  end

  test "POST /models returns 403 for admin without access" do
    manufacturer = create(:manufacturer)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :post, 403, body: {name: "x", manufacturerId: manufacturer.id}
  end

  # GET /models
  test "GET /models lists models" do
    create_list(:model, 10)
    sign_in @user

    assert_api_response :get, 200 do
      assert_operator parsed_body["items"].count, :>, 0
    end
  end

  test "GET /models filters by nameCont query" do
    models = create_list(:model, 10)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"nameCont" => models.first.name}} do
      assert_equal 1, parsed_body["items"].count
    end
  end

  test "GET /models filters by dimensionsDrifted" do
    create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 10.0, sc_beam: 5.0, sc_height: 3.0)
    drifted = create(:model, length: 10.0, beam: 5.0, height: 3.0,
      sc_length: 12.0, sc_beam: 5.0, sc_height: 3.0)
    # No game-file values at all is not a difference; it is silence.
    create(:model, length: 10.0, beam: 5.0, height: 3.0)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"dimensionsDrifted" => true}} do
      assert_equal [drifted.name], parsed_body["items"].map { |item| item["name"] }
    end
  end

  test "GET /models filters by dimensionsMeasuredAtNull" do
    measured = create(:model, dimensions_measured_at: Time.current)
    unmeasured = create(:model, dimensions_measured_at: nil)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"dimensionsMeasuredAtNull" => true}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, unmeasured.name
      assert_not_includes names, measured.name
    end
  end

  test "GET /models filters by dimensionsMeasuredAtNull false" do
    measured = create(:model, dimensions_measured_at: Time.current)
    unmeasured = create(:model, dimensions_measured_at: nil)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"dimensionsMeasuredAtNull" => false}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, measured.name
      assert_not_includes names, unmeasured.name
    end
  end

  test "GET /models filters by positionsNeedCurationEq" do
    needs = create(:model, positions_need_curation: true)
    fine = create(:model, positions_need_curation: false)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"positionsNeedCurationEq" => true}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, needs.name
      assert_not_includes names, fine.name
    end
  end

  test "GET /models filters by ingameOnlyEq" do
    ingame_only = create(:model, ingame_only: true)
    pledge = create(:model)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"ingameOnlyEq" => true}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, ingame_only.name
      assert_not_includes names, pledge.name
    end
  end

  test "GET /models filters by canLandOnPlanetsEq" do
    station_only = create(:model, can_land_on_planets: false)
    lander = create(:model)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"canLandOnPlanetsEq" => false}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, station_only.name
      assert_not_includes names, lander.name
    end
  end

  test "GET /models filters by hiddenEq" do
    hidden = create(:model, hidden: true)
    listed = create(:model, hidden: false)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"hiddenEq" => true}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, hidden.name
      assert_not_includes names, listed.name
    end
  end

  test "GET /models filters by activeEq" do
    inactive = create(:model, active: false)
    active = create(:model, active: true)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"activeEq" => false}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, inactive.name
      assert_not_includes names, active.name
    end
  end

  test "GET /models sorts by the admin-only fields" do
    create(:model, name: "Alpha", hidden: false, active: false)
    create(:model, name: "Bravo", hidden: true, active: true)
    sign_in @user

    {"hidden desc" => "Bravo", "hidden asc" => "Alpha", "active desc" => "Bravo"}.each do |sort, first|
      assert_api_response :get, 200, params: {q: {"s" => sort}} do
        assert_equal first, parsed_body["items"].first["name"], sort
      end
    end
  end

  test "GET /models breaks a sort tie by name" do
    create(:model, name: "Charlie", hidden: true)
    create(:model, name: "Alpha", hidden: true)
    create(:model, name: "Bravo", hidden: false)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"s" => "hidden desc"}} do
      assert_equal %w[Alpha Charlie Bravo], parsed_body["items"].map { |item| item["name"] }
    end
  end

  test "GET /models sorts by the numeric admin-only fields" do
    create(:model, name: "Small", crew: 1, hydrogen_fuel_tank_size: 1, quantum_fuel_tank_size: 1)
    create(:model, name: "Large", crew: 9, hydrogen_fuel_tank_size: 9, quantum_fuel_tank_size: 9)
    sign_in @user

    %w[crew hydrogenFuelTankSize quantumFuelTankSize].each do |field|
      assert_api_response :get, 200, params: {q: {"s" => "#{field} desc"}} do
        assert_equal "Large", parsed_body["items"].first["name"], field
      end
    end
  end

  test "GET /models sorts by updatedAt" do
    create(:model, name: "Older", updated_at: 2.days.ago)
    create(:model, name: "Newer", updated_at: 1.hour.ago)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"s" => "updatedAt desc"}} do
      assert_equal "Newer", parsed_body["items"].first["name"]
    end
  end

  test "GET /models filters by scKeyBlank" do
    keyed = create(:model, sc_key: "AEGS_Idris_M")
    unkeyed = create(:model, sc_key: nil)
    sign_in @user

    assert_api_response :get, 200, params: {q: {"scKeyBlank" => true}} do
      names = parsed_body["items"].map { |item| item["name"] }
      assert_includes names, unkeyed.name
      assert_not_includes names, keyed.name
    end
  end

  test "GET /models honours perPage and totals" do
    create_list(:model, 10)
    sign_in @user

    assert_api_response :get, 200, params: {perPage: 2} do
      assert_equal 2, parsed_body["items"].count
      assert_equal 5, parsed_body.dig("meta", "pagination", "totalPages")
    end
  end

  test "GET /models returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /models returns 403 for admin without access" do
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403
  end

  # DELETE /models/:id
  test "DELETE /models/:id destroys the model" do
    model = create(:model)
    sign_in @user

    assert_api_response :delete, 200, path_params: {id: model.id}
  end

  test "DELETE /models/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :delete, 404, path_params: {id: SecureRandom.uuid}
  end

  test "DELETE /models/:id returns 401 when not signed in" do
    model = create(:model)

    assert_api_response :delete, 401, path_params: {id: model.id}
  end

  test "DELETE /models/:id returns 403 for admin without access" do
    model = create(:model)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :delete, 403, path_params: {id: model.id}
  end

  # GET /models/:id
  test "GET /models/:id returns the model" do
    model = create(:model)
    sign_in @user

    assert_api_response :get, 200, path_params: {id: model.id}
  end

  test "GET /models/:id serves the lockers the public API leaves out" do
    model = create(:model, beds: 4, lockers: 2)
    sign_in @user

    assert_api_response :get, 200, path_params: {id: model.id} do
      assert_equal 2, parsed_body["lockers"]
      assert_equal 4, parsed_body.dig("metrics", "beds")
    end
  end

  test "GET /models/:id lists the module slots the game files give the hull" do
    model = create(:model)
    module_component = create(:component, sc_key: "rsi_module", category: "module", component_type: "Module")
    %w[hardpoint_rear_module hardpoint_front_module].each do |sc_name|
      create(:hardpoint, parent: model, source: :game_files, sc_name:, component: module_component)
    end
    # A slot no build being served has any more is not offered.
    create(:hardpoint, :without_build, parent: model, source: :game_files,
      sc_name: "hardpoint_retired_module", component: module_component)
    sign_in @user

    assert_api_response :get, 200, path_params: {id: model.id} do
      assert_equal %w[hardpoint_front_module hardpoint_rear_module], parsed_body["moduleSlots"]
    end
  end

  test "GET /models/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :get, 404, path_params: {id: "00000000-0000-0000-0000-000000000000"}
  end

  test "GET /models/:id returns 401 when not signed in" do
    model = create(:model)

    assert_api_response :get, 401, path_params: {id: model.id}
  end

  test "GET /models/:id returns 403 for admin without access" do
    model = create(:model)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :get, 403, path_params: {id: model.id}
  end

  # PUT /models/:id
  test "PUT /models/:id updates the model" do
    model = create(:model)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {name: "Enterprise A"} do
      assert_equal "Enterprise A", parsed_body["name"]
    end
  end

  test "PUT /models/:id sets the foci and the stealth flag, and shows what the sources said" do
    model = create(:model, rsi_focus: "Stealth Fighter", sc_role: "Medium Fighter")
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {foci: %w[medium_fighter], stealth: true} do
      assert_equal %w[medium_fighter fighter], parsed_body["foci"]
      assert parsed_body["stealth"]
      assert_equal "Stealth Fighter", parsed_body["rsiFocus"]
      assert_equal "Medium Fighter", parsed_body["scRole"]
    end
  end

  test "PUT /models/:id names its servicing areas" do
    key = "interior.socpak#GenericShape_vehicle_bay"
    model = create(:model, servicing_areas: [{"key" => key, "name" => "GenericShape_vehicle_bay", "width" => 15.0, "length" => 45.0, "height" => 6.0}])
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {servicingAreaNames: [{key:, name: "Vehicle bay"}]} do
      assert_equal "Vehicle bay", parsed_body["servicingAreas"].sole["name"]
    end

    assert_equal({key => "Vehicle bay"}, model.reload.servicing_area_names)
  end

  test "PUT /models/:id keeps the name of an area the form did not list, and drops a blanked one" do
    model = create(:model, servicing_area_names: {"ptu#bay" => "PTU bay", "live#deck" => "Deck"})
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {servicingAreaNames: [{key: "live#deck", name: ""}]}

    assert_equal({"ptu#bay" => "PTU bay"}, model.reload.servicing_area_names)
  end

  test "PUT /models/:id overrides what the stores and hangars said about its CCUs" do
    model = create(:model, ccu_target_seen_at: 1.day.ago)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {ccuOverride: "none"} do
      assert_equal "none", parsed_body["ccuOverride"]
      assert_not_nil parsed_body["ccuTargetSeenAt"]
    end
    assert_equal "none", model.reload.ccu_target_status

    assert_api_response :put, 200, path_params: {id: model.id}, body: {ccuOverride: nil}
    assert_equal "sales_only", model.reload.ccu_target_status
  end

  test "PUT /models/:id marks a ship as in-game only" do
    model = create(:model)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {ingameOnly: true} do
      assert parsed_body["ingameOnly"]
      assert model.reload.ingame_only?
    end
  end

  test "PUT /models/:id keeps the cargo entered for a flying ship" do
    model = create(:model, production_status: "flight-ready")
    create(:model_build, model:, cargo_holds: [])
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {cargo: 5400, keepCargo: true} do
      assert parsed_body["keepCargo"]
      assert_equal 5400.0, model.reload.cargo
    end
  end

  test "PUT /models/:id marks a ship as unable to land on planets" do
    model = create(:model)
    sign_in @user

    assert_api_response :put, 200, path_params: {id: model.id}, body: {canLandOnPlanets: false} do
      assert_equal false, parsed_body["canLandOnPlanets"]
      assert_not model.reload.can_land_on_planets?
    end
  end

  test "PUT /models/:id attaches the extended and landed hull holos" do
    sign_in @user
    model = create(:model)
    extended, landed = %w[extended landed].map do |state|
      ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "#{state}_holo_hull.glb")
    end

    assert_api_response :put, 200, path_params: {id: model.id}, body: {extendedHoloHull: extended.signed_id, landedHoloHull: landed.signed_id} do
      assert_equal "extended_holo_hull.glb", parsed_body.dig("media", "extendedHoloHull", "name")
      assert_equal "landed_holo_hull.glb", parsed_body.dig("media", "landedHoloHull", "name")
    end
  end

  test "PUT /models/:id attaches the textured hull holo" do
    sign_in @user
    model = create(:model)
    hull = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "flight_textured_hull.glb")

    assert_api_response :put, 200, path_params: {id: model.id}, body: {holoTexturedHull: hull.signed_id} do
      assert_equal "flight_textured_hull.glb", parsed_body.dig("media", "holoTexturedHull", "name")
    end
  end

  test "PUT /models/:id drops the USDZ built from the lite holo it replaces" do
    sign_in @user
    model = create(:model)
    model.holo_usdz.attach(io: StringIO.new(USDZ_BYTES), filename: "flight_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)
    lite = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "flight_holo_lite.glb")

    assert_api_response :put, 200, path_params: {id: model.id}, body: {holoLite: lite.signed_id}

    model.reload
    assert model.holo_lite.attached?
    assert_not model.holo_usdz.attached?
  end

  test "PUT /models/:id keeps a USDZ uploaded with the lite holo" do
    sign_in @user
    model = create(:model)
    lite = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "flight_holo_lite.glb")
    usdz = ActiveStorage::Blob.create_and_upload!(io: StringIO.new(USDZ_BYTES), filename: "flight_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)

    assert_api_response :put, 200, path_params: {id: model.id}, body: {holoLite: lite.signed_id, holoUsdz: usdz.signed_id}

    assert_equal "flight_holo.usdz", model.reload.holo_usdz.filename.to_s
  end

  test "PUT /models/:id drops only the USDZ of the pose whose lite holo it replaces" do
    sign_in @user
    model = create(:model)
    model.holo_usdz.attach(io: StringIO.new(USDZ_BYTES), filename: "flight_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)
    model.landed_holo_usdz.attach(io: StringIO.new(USDZ_BYTES), filename: "landed_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)
    lite = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "landed_holo_lite.glb")

    assert_api_response :put, 200, path_params: {id: model.id}, body: {landedHoloLite: lite.signed_id}

    model.reload
    assert_not model.landed_holo_usdz.attached?
    assert model.holo_usdz.attached?
  end

  test "PUT /models/:id drops the USDZ of a pose whose full holo it replaces" do
    sign_in @user
    model = create(:model)
    model.extended_holo_usdz.attach(io: StringIO.new(USDZ_BYTES), filename: "extended_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)
    holo = ActiveStorage::Blob.create_and_upload!(io: File.open(Rails.root.join("test/fixtures/holo/plain.glb")), filename: "extended_holo.glb")

    assert_api_response :put, 200, path_params: {id: model.id}, body: {extendedHolo: holo.signed_id}

    assert_not model.reload.extended_holo_usdz.attached?
  end

  test "PUT /models/:id leaves the USDZ alone when the lite holo is untouched" do
    sign_in @user
    model = create(:model)
    model.holo_usdz.attach(io: StringIO.new(USDZ_BYTES), filename: "flight_holo.usdz", content_type: Model::USDZ_CONTENT_TYPE)

    assert_api_response :put, 200, path_params: {id: model.id}, body: {name: "Enterprise A"}

    assert model.reload.holo_usdz.attached?
  end

  test "PUT /models/:id returns 404 for missing id" do
    sign_in @user

    assert_api_response :put, 404, path_params: {id: SecureRandom.uuid}, body: {name: "x"}
  end

  test "PUT /models/:id returns 401 when not signed in" do
    model = create(:model)

    assert_api_response :put, 401, path_params: {id: model.id}, body: {name: "x"}
  end

  test "PUT /models/:id returns 403 for admin without access" do
    model = create(:model)
    sign_in create(:admin_user, resource_access: [])

    assert_api_response :put, 403, path_params: {id: model.id}, body: {name: "x"}
  end
end
