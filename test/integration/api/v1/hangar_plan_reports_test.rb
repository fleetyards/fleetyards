# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarPlanReportsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  READ_SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["hangar", "hangar:read"]},
    {OpenId: ["hangar", "hangar:read"]}
  ].freeze

  WRITE_SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["hangar", "hangar:write"]},
    {OpenId: ["hangar", "hangar:write"]}
  ].freeze

  ID = {name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true}.freeze

  api_path "/hangar/plans/{id}/summary" do
    parameter(**ID)

    get("Hangar Plan Summary") do
      operationId "hangarPlanSummary"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanSummary }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/hangar/plans/{id}/comparison" do
    parameter(**ID)

    get("Hangar Plan Comparison with the Hangar") do
      operationId "hangarPlanComparison"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanComparison }
    end
  end

  api_path "/hangar/plans/{id}/suggestions" do
    parameter(**ID)

    get("Hangar Plan Suggestions") do
      operationId "hangarPlanSuggestions"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanSuggestions }
    end
  end

  api_path "/hangar/plans/{id}/compare/{otherId}" do
    parameter(**ID)
    parameter name: "otherId", in: :path, schema: {type: :string, format: :uuid}, required: true

    get("Compare two Hangar Plans") do
      operationId "compareHangarPlans"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanCompare }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/hangar/plans/{id}/drift" do
    parameter(**ID)

    get("Hangar Plan Drift") do
      operationId "hangarPlanDrift"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanDrift }
    end
  end

  api_path "/hangar/plans/{id}/rebase" do
    parameter(**ID)

    put("Rebase Hangar Plan on the Hangar") do
      operationId "rebaseHangarPlan"
      tags "HangarPlans"
      produces "application/json"
      security WRITE_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlan }
    end
  end

  api_path "/hangar/plans/{id}/add-to-wishlist" do
    parameter(**ID)

    put("Add Hangar Plan Purchases to the Wishlist") do
      operationId "addHangarPlanToWishlist"
      tags "HangarPlans"
      produces "application/json"
      security WRITE_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanWishlistResult }
    end
  end

  api_path "/hangar/plans/{id}/resources" do
    parameter(**ID)

    get("Hangar Plan Resources") do
      operationId "hangarPlanResources"
      tags "HangarPlans"
      produces "application/json"
      security READ_SECURITY

      response(200, "successful") { schema ::V1::Schemas::Hangar::Plans::HangarPlanResources }
    end
  end

  setup do
    Flipper.enable(:hangar_planner)
    @user = create(:user)
    @cutlass = create(:model, name: "Cutlass Black", pledge_price: 100, on_sale: true)
    @carrack = create(:model, name: "Carrack", pledge_price: 600, on_sale: true)
    @owned = create(:vehicle, user: @user, model: @cutlass)
    @plan = @user.hangar_plans.new(name: "Explorer")
    HangarPlans::Builder.new(@plan, source: "hangar").run
    candidate = @plan.slots.create!(label: "Cutlass Black").candidates.create!(model: @cutlass)
    @plan.acquisitions.create!(candidate:, start_kind: "owned", source_vehicle: @owned)
    @carrack_slot = @plan.slots.create!(label: "Explorer")
    @carrack_candidate = @carrack_slot.candidates.create!(model: @carrack)
    @plan.acquisitions.create!(candidate: @carrack_candidate, start_kind: "store", start_model: @carrack)
    @free_carrack_candidate = @carrack_slot.copy!.candidates.first
    sign_in @user
  end

  test "GET summary totals the decided routes and counts the gap" do
    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id} do
      assert_in_delta 600.0, parsed_body.dig("totals", "spendMin")
      assert_equal 1, parsed_body.dig("totals", "unresolvedCount")
      assert_not parsed_body.dig("totals", "complete")
    end
  end

  test "GET summary lists what the decided routes still buy" do
    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id} do
      purchase = parsed_body["purchases"].sole

      assert_equal "ship", purchase["kind"]
      assert_equal "Carrack", purchase.dig("model", "name")
      assert_nil purchase["fromModel"]
      assert_in_delta 600.0, purchase["price"]
      assert_equal [@carrack_slot.id], purchase["slotIds"]
    end
  end

  test "GET summary says what RSI's cart takes for a purchase" do
    @carrack.update!(rsi_standalone_sku_id: 1062)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id} do
      assert_equal [{"kind" => "sku", "skuId" => 1062}],
        parsed_body.dig("purchases", 0, "cartItems")
    end
  end

  test "GET summary counts the synced store credit unless the plan sets its own" do
    @user.update!(rsi_store_credit: 450)
    @plan.update!(starting_credit: nil)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id} do
      assert_in_delta 450.0, parsed_body.dig("totals", "startingCredit")
    end

    # A plan's own credit wins, nothing included.
    @plan.update!(starting_credit: 0)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id} do
      assert_in_delta 0.0, parsed_body.dig("totals", "startingCredit")
    end
  end

  test "GET summary returns 404 for another user's plan" do
    sign_in create(:user)

    assert_api_response :get, 404, api_path: "/hangar/plans/{id}/summary", path_params: {id: @plan.id}
  end

  test "GET comparison lists what a hangar ship's package holds" do
    user = @plan.user
    model = create(:model)
    vehicle = create(:vehicle, user:, model:, rsi_pledge_id: "pack", rsi_pledge_name: "Package - Explorer Pack", rsi_pledge_item_count: 3)
    other = create(:vehicle, user:, model:, rsi_pledge_id: "pack", rsi_pledge_name: "Package - Explorer Pack")

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/comparison", path_params: {id: @plan.id} do
      entry = parsed_body["vehicles"].find { |candidate| candidate["vehicleId"] == vehicle.id }

      assert_equal false, entry["standalone"]
      assert_equal "Package - Explorer Pack", entry["pledgeName"]
      assert_equal 3, entry["pledgeItemCount"]
      assert_equal [other.id], entry["pledgeShips"].pluck("id")
    end
  end

  test "GET comparison shows each ship and the metrics side by side" do
    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/comparison", path_params: {id: @plan.id} do
      assert_equal [["kept", @owned.id]], parsed_body["vehicles"].map { |entry| [entry["status"], entry["vehicleId"]] }
      assert_equal({"Carrack" => "added", "Cutlass Black" => "unchanged"},
        parsed_body["models"].to_h { |diff| [diff.dig("model", "name"), diff["change"]] })
      assert_equal [1, 3], [parsed_body.dig("metrics", "live", "total"), parsed_body.dig("metrics", "plan", "total")]
      assert_equal ["Carrack"], parsed_body["gaps"].map { |gap| gap.dig("model", "name") }
    end
  end

  test "GET compare sets the hangar after each plan side by side" do
    other = create(:hangar_plan, user: @user, name: "Lean")

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/compare/{otherId}", path_params: {id: @plan.id, otherId: other.id} do
      assert_equal "Lean", parsed_body["otherPlanName"]
      assert_equal({"Carrack" => ["removed", 2, 0], "Cutlass Black" => ["unchanged", 1, 1]},
        parsed_body["models"].to_h { |diff| [diff.dig("model", "name"), diff.values_at("change", "leftCount", "rightCount")] })
      assert_equal [3, 1], [parsed_body.dig("metrics", "left", "total"), parsed_body.dig("metrics", "right", "total")]
      assert_in_delta 600.0, parsed_body.dig("totals", "left", "spendMin")
    end
  end

  test "GET compare returns 404 for another user's plan" do
    assert_api_response :get, 404, api_path: "/hangar/plans/{id}/compare/{otherId}", path_params: {id: @plan.id, otherId: create(:hangar_plan).id}
  end

  test "GET drift lists what changed since the plan was based" do
    @owned.destroy!
    @carrack.update_columns(pledge_price: 650)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/drift", path_params: {id: @plan.id} do
      assert parsed_body["drifted"]
      assert_equal ["acquisition"], parsed_body["missingSources"].pluck("kind")
      assert_equal [600.0, 650.0], [parsed_body["previousTotal"], parsed_body["currentTotal"]]
    end
  end

  test "GET drift lists a ship bought for a route as carried out" do
    travel 1.minute do
      bought = create(:vehicle, user: @user, model: @carrack)

      assert_api_response :get, 200, api_path: "/hangar/plans/{id}/drift", path_params: {id: @plan.id} do
        assert parsed_body["drifted"]
        assert_equal [bought.id], parsed_body["arrivals"].pluck("vehicleId")
        assert_empty parsed_body["newVehicles"]
        assert_empty parsed_body["heldUpgrades"]
      end
    end
  end

  test "PUT rebase adds ships bought since" do
    travel 1.minute do
      bought = create(:vehicle, user: @user, model: @cutlass)

      assert_api_response :put, 200, api_path: "/hangar/plans/{id}/rebase", path_params: {id: @plan.id} do
        assert_equal 3, parsed_body["slots"].size
        assert_includes parsed_body["vehicleMarks"].map { |mark| mark.values_at("vehicleId", "mark") }, [bought.id, "pending"]
      end
    end
  end

  test "PUT add-to-wishlist wishes for every ship still to obtain" do
    assert_difference -> { @user.vehicles.wanted.where(model: @carrack).count }, 2 do
      assert_api_response :put, 200, api_path: "/hangar/plans/{id}/add-to-wishlist", path_params: {id: @plan.id} do
        assert_equal 2, parsed_body["added"]
      end
    end
  end

  test "PUT add-to-wishlist a second time adds nothing" do
    HangarPlans::WishlistApply.new(@plan).run

    assert_no_difference -> { @user.vehicles.wanted.count } do
      assert_api_response :put, 200, api_path: "/hangar/plans/{id}/add-to-wishlist", path_params: {id: @plan.id} do
        assert_equal 0, parsed_body["added"]
      end
    end
  end

  test "GET resources lists what the plan can spend, and what it already spends" do
    create(:hangar_pledge_item, user: @user, kind: "ccu", name: "Upgrade - Cutlass Black To Carrack")
    create(:buyback_pledge, user: @user, name: "Standalone Ship - Carrack")

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      assert_equal [[@owned.id, "acquisition"]], parsed_body["vehicles"].map { |entry| [entry["id"], entry["usedBy"]] }
      assert_nil parsed_body.dig("vehicles", 0, "meltable")
      assert_equal "Carrack", parsed_body.dig("upgrades", 0, "toModel", "name")
      assert_equal [false], parsed_body["buybacks"].pluck("used")
      assert_equal ["Carrack"], parsed_body.dig("buybacks", 0, "models").pluck("name")
    end
  end

  test "GET resources renders a ship once however often it is listed" do
    create_list(:vehicle, 2, user: @user, model: @carrack)
    create(:buyback_pledge, user: @user, name: "Standalone Ship - Carrack")
    rendered = Hash.new(0)
    count = ->(event) { rendered[File.basename(event.payload[:identifier])] += 1 }

    ActiveSupport::Notifications.subscribed(count, "render_partial.action_view") do
      assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
        carracks = parsed_body["vehicles"].pluck("model").select { |model| model["name"] == "Carrack" }

        assert_equal 2, carracks.size
        assert_equal 1, carracks.uniq.size
        assert_equal @carrack.id, parsed_body.dig("buybacks", 0, "models", 0, "id")
      end
    end

    assert_equal 4, rendered["_model.jbuilder"]
    assert_equal 2, rendered["_model_payload.jbuilder"]
  end

  test "GET resources lists the other ships of a pledge the plan buys back, and which start takes each" do
    pledge = create(:buyback_pledge, user: @user, kind: "package", name: "Package - Duo", ship_names: ["Carrack", "Cutlass Black"])
    pledge_start = @plan.acquisitions.create!(candidate: @free_carrack_candidate, start_kind: "buyback", buyback_pledge: pledge,
      start_model: @carrack)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      assert_equal [[pledge_start.id, "Package - Duo", "Cutlass Black", nil]],
        parsed_body["bundled"].map { |entry| [*entry.values_at("pledgeStartId", "pledgeName"), entry.dig("model", "name"), entry["takenById"]] }
    end
  end

  test "GET resources lists what else melts with a ship's pledge" do
    @owned.update_columns(rsi_pledge_id: "500", rsi_pledge_item_count: 4)
    carrack = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "500")
    create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "501")
    create(:hangar_pledge_item, user: @user, rsi_pledge_id: "500", name: "Carrack - Ghoul Paint", pledge_name: "Explorer Pack")
    create(:hangar_pledge_item, user: @user, rsi_pledge_id: "501", name: "Cutlass - Akuma Paint")

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      owned = parsed_body["vehicles"].find { |entry| entry["id"] == @owned.id }
      assert_equal "Explorer Pack", owned["pledgeName"]
      assert_equal [carrack.id], owned["pledgeShips"].pluck("id")
      assert_equal [["Carrack - Ghoul Paint", "paint", 1]], owned["pledgeItems"].map { |item| item.values_at("name", "kind", "quantity") }
    end
  end

  test "GET resources marks the other ships of a melted pledge as melted" do
    melted = create(:vehicle, user: @user, model: @cutlass, rsi_pledge_id: "500")
    carrack = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "500")
    other = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "501")
    create(:hangar_plan_melt, hangar_plan: @plan, vehicle: melted)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      used_by = parsed_body["vehicles"].to_h { |entry| [entry["id"], entry["usedBy"]] }
      assert_equal "melt", used_by[melted.id]
      assert_equal "melt", used_by[carrack.id]
      assert_nil used_by[other.id]
    end
  end

  test "GET resources names the ship a melted upgraded pledge comes back as" do
    cutlass = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "500",
      rsi_pledge_name: "Standalone Ship - Cutlass Black plus Ghoul Paint")
    lifetime = create(:vehicle, user: @user, model: @cutlass, rsi_pledge_id: "502", rsi_pledge_lifetime_insurance: true)
    kept = create(:vehicle, user: @user, model: @carrack, rsi_pledge_id: "501",
      rsi_pledge_name: "Standalone Ship - Cutlass Black")
    create(:hangar_plan_melt, hangar_plan: @plan, vehicle: cutlass)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      vehicles = parsed_body["vehicles"].index_by { |entry| entry["id"] }
      assert_equal "Cutlass Black", vehicles.dig(cutlass.id, "baseModel", "name")
      assert_equal [false, false], vehicles[cutlass.id].values_at("lifetimeInsurance", "insuranceKnown")
      # Only a melted pledge comes back.
      assert_nil vehicles.dig(kept.id, "baseModel")
      assert_equal [true, true], vehicles[lifetime.id].values_at("lifetimeInsurance", "insuranceKnown")
    end
  end

  test "GET resources lists the store's priced ships, cheapest first" do
    create(:model, name: "Unpriced", pledge_price: nil)
    create(:model, name: "Hidden", pledge_price: 50, hidden: true)
    create(:model, name: "Not ownable", pledge_price: 50, player_ownable: false)
    create(:model, name: "In game only", pledge_price: 50, ingame_only: true)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      assert_equal [["Cutlass Black", 100.0], ["Carrack", 600.0]],
        parsed_body["storeModels"].map { |model| [model["name"], model["pledgePrice"]] }
    end
  end

  test "GET resources says whether upgrades lead into and out of each store ship" do
    @carrack.update!(created_at: 1.year.ago)
    @cutlass.update!(created_at: 1.year.ago, ccu_target_seen_at: 1.month.ago)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      assert_equal [["Cutlass Black", "sales_only", "known"], ["Carrack", "none", "none"]],
        parsed_body["storeModels"].map { |model| model.values_at("name", "ccuInto", "ccuOutOf") }
    end
  end

  test "GET resources names the ships a buy-back returns, and lists only ships, packages and upgrades" do
    create(:buyback_pledge, user: @user, kind: "package", name: "Explorer Pack", ship_names: ["Carrack", "Cutlass Black"], lifetime_insurance: true)
    create(:buyback_pledge, user: @user, name: "Standalone Ship - Cutlass Black", upgraded: true, contained: "Carrack")
    create(:buyback_pledge, user: @user, kind: "other", name: "Origin 325a Fighter")
    create(:buyback_pledge, user: @user, kind: "paint", name: "Cutlass Black - Groundswell Paint")

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/resources", path_params: {id: @plan.id} do
      models = parsed_body["buybacks"].to_h { |entry| [entry["name"], entry["models"].pluck("name")] }
      assert_equal ["Explorer Pack", "Standalone Ship - Cutlass Black"], models.keys.sort
      assert_equal ["Carrack", "Cutlass Black"], models["Explorer Pack"].sort
      assert_equal ["Cutlass Black"], models["Standalone Ship - Cutlass Black"]
      assert_equal({"Explorer Pack" => true, "Standalone Ship - Cutlass Black" => false},
        parsed_body["buybacks"].to_h { |entry| [entry["name"], entry["lifetimeInsurance"]] })
    end
  end

  test "GET suggestions names the ships the planned hangar holds twice" do
    gladius = create(:model, name: "Gladius", pledge_price: 90, classification: "combat", size: "small", foci: %w[light_fighter])
    first = create(:vehicle, user: @user, model: gladius, name: "Red Five")
    create(:vehicle, user: @user, model: gladius)

    assert_api_response :get, 200, api_path: "/hangar/plans/{id}/suggestions", path_params: {id: @plan.id} do
      duplicate = parsed_body["redundancies"].find { |entry| entry["kind"] == "duplicate" && entry.dig("model", "name") == "Gladius" }
      assert_equal "Light Fighter", duplicate["focusLabel"]
      named = duplicate["entries"].find { |entry| entry["vehicleId"] == first.id }
      assert_equal "Red Five", named["vehicleName"]
      assert_equal "unassigned", named["vehicleStatus"]
    end
  end
end
