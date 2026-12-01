# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsInventoryItemsCreateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/inventories/{fleetInventorySlug}/items" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetInventorySlug", in: :path, schema: {type: :string}, description: "Inventory slug"

    post("Create Fleet Inventory Item") do
      operationId "createFleetInventoryItem"
      tags "FleetInventoryItems"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetInventoryItemCreateInput

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(201, "successful") do
        schema ::V1::Schemas::Fleets::Logistics::FleetInventoryItem
      end

      response(400, "validation error") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden - member cannot add items") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_logistics")
    @admin = create(:user)
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], officers: [@officer], members: [@member])
    @inventory = create(:fleet_inventory, fleet: @fleet)
  end

  def item_body(overrides = {})
    {name: "Quantanium", category: "commodity", quantity: 250.5, unit: "scu", entryType: "deposit"}.merge(overrides)
  end

  test "POST /inventories/:slug/items creates an item" do
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body do
      assert_equal "Quantanium", parsed_body["name"]
      assert_in_delta 250.5, parsed_body["quantity"]
    end
  end

  test "POST /inventories/:slug/items can be called by an officer" do
    sign_in @officer

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body
  end

  test "POST /inventories/:slug/items returns 403 for non-admin member" do
    sign_in @member

    assert_api_response :post, 403,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body
  end

  test "POST /inventories/:slug/items returns 401 when not signed in" do
    assert_api_response :post, 401,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body
  end

  test "POST /inventories/:slug/items with OAuth bearer token" do
    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:write"]),
      body: item_body
  end

  test "POST /inventories/:slug/items files a deposit for a contractor under their contract" do
    contract = contract_into(@inventory, crew: @member)
    create(:fleet_contract_assignment, :accepted, fleet_contract: contract, user: @officer)

    sign_in @officer

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(quantity: 40, memberId: @member.id, contractId: contract.id)

    line = contract.reload.progress.lines.sole

    assert_equal 40, line.delivered
    assert_equal [@member.id], line.contributions.map(&:user_id)
  end

  test "POST /inventories/:slug/items refuses a manager who is not working the contract" do
    contract = contract_into(@inventory, crew: @member)

    sign_in @admin

    assert_api_response :post, 400,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(memberId: @member.id, contractId: contract.id) do
      assert_equal "not_a_contractor", parsed_body["errors"].sole["messages"].sole["code"]
    end
  end

  test "POST /inventories/:slug/items refuses a contract of another fleet" do
    other_fleet = create(:fleet, admins: [create(:user)])
    contract = contract_into(create(:fleet_inventory, fleet: other_fleet))

    sign_in @admin

    assert_no_difference -> { FleetInventoryItem.count } do
      assert_api_response :post, 400,
        path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
        body: item_body(contractId: contract.id) do
        assert_equal "contract_not_found", parsed_body["errors"].sole["messages"].sole["code"]
      end
    end
  end

  test "POST /inventories/:slug/items has the caller carry a deposit by default" do
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body do
      assert_equal @admin.id, parsed_body.dig("holder", "id")
    end
  end

  test "POST /inventories/:slug/items has the member a deposit is for carry it by default" do
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(memberId: @member.id) do
      assert_equal @member.id, parsed_body.dig("holder", "id")
    end
  end

  test "POST /inventories/:slug/items leaves a deposit unassigned when the holder is null" do
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(holderId: nil) do
      assert_nil parsed_body["holder"]
    end
  end

  test "POST /inventories/:slug/items refuses a holder outside the fleet" do
    sign_in @admin

    post "/api/v1/fleets/#{@fleet.slug}/inventories/#{@inventory.slug}/items",
      params: item_body(holderId: create(:user).id), as: :json

    assert_response :bad_request
  end

  test "POST /inventories/:slug/items withdraws from the named holder" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 100, holder: @member)
    sign_in @admin

    post "/api/v1/fleets/#{@fleet.slug}/inventories/#{@inventory.slug}/items",
      params: item_body(entryType: "withdrawal", quantity: 40), as: :json

    assert_response :bad_request

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(entryType: "withdrawal", quantity: 40, holderId: @member.id)
  end

  test "POST /inventories/:slug/items has the caller carry a deposit for a member who left" do
    former = create(:user)
    create(:fleet_membership, fleet: @fleet, user: former, aasm_state: :declined)
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(memberId: former.id) do
      assert_equal @admin.id, parsed_body.dig("holder", "id")
    end
  end

  test "POST /inventories/:slug/items withdraws from the caller's share when no holder is named" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 100, holder: @admin)
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(entryType: "withdrawal", quantity: 40) do
      assert_equal @admin.id, parsed_body.dig("holder", "id")
    end
  end

  test "POST /inventories/:slug/items withdraws unassigned stock when the caller's share falls short" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 10, holder: @admin)
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 100, holder: nil)
    sign_in @admin

    assert_api_response :post, 201,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: item_body(entryType: "withdrawal", quantity: 40) do
      assert_nil parsed_body["holder"]
    end
  end

  test "POST /inventories/:slug/items keeps an explicit null holder on a withdrawal" do
    create(:fleet_inventory_item, fleet_inventory: @inventory, name: "Quantanium", quantity: 100, holder: @admin)
    sign_in @admin

    post "/api/v1/fleets/#{@fleet.slug}/inventories/#{@inventory.slug}/items",
      params: item_body(entryType: "withdrawal", quantity: 40, holderId: nil), as: :json

    assert_response :bad_request
  end

  private def contract_into(inventory, crew: nil)
    contract = create(:fleet_contract, :in_progress, fleet: inventory.fleet, destination_fleet_inventory: inventory)
    contract.fleet_contract_items.destroy_all
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Quantanium", category: :commodity, unit: :scu, quantity: 800)
    create(:fleet_contract_assignment, :lead, fleet_contract: contract, user: crew) if crew
    contract
  end
end
