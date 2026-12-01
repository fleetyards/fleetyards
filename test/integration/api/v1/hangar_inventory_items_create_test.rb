# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarInventoryItemsCreateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/inventories/{hangarInventorySlug}/items" do
    parameter name: "hangarInventorySlug", in: :path, schema: {type: :string}, description: "Inventory slug"

    post("Create Hangar Inventory Item") do
      operationId "createHangarInventoryItem"
      tags "HangarInventoryItems"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::HangarInventoryItemCreateInput

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(201, "successful") do
        schema ::V1::Schemas::Hangar::Logistics::HangarInventoryItem
      end

      response(400, "validation error") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @other_user = create(:user)
    @inventory = create(:inventory, holder: @user)
  end

  def item_body(overrides = {})
    {name: "Quantanium", category: "commodity", quantity: 250.5, unit: "scu", entryType: "deposit"}.merge(overrides)
  end

  test "POST /hangar/inventories/:slug/items creates a deposit" do
    sign_in @user

    assert_api_response :post, 201,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body do
      assert_equal "Quantanium", parsed_body["name"]
      assert_equal "deposit", parsed_body["entryType"]
      assert_in_delta 250.5, parsed_body["quantity"]
    end
  end

  test "POST /hangar/inventories/:slug/items records a crafted part" do
    component = create(:component, name: "Bulwark")
    blueprint = create(:blueprint, craftable: component)
    slot = create(:blueprint_cost_slot, build: blueprint.build, position: 1)
    create(:blueprint_cost_modifier, slot:)

    sign_in @user

    assert_api_response :post, 201,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body(
        name: "Bulwark", category: "component", unit: "units", quantity: 1,
        itemType: "Component", itemId: component.id,
        craftedBlueprintId: blueprint.id, craftedQualities: {"1" => 820}
      ) do
      assert_equal blueprint.slug, parsed_body.dig("crafted", "blueprint", "slug")
      assert_equal({"1" => 820}, parsed_body.dig("crafted", "qualities"))
    end
  end

  test "POST /hangar/inventories/:slug/items refuses a crafted part missing a slot's grade" do
    component = create(:component, name: "Bulwark")
    blueprint = create(:blueprint, craftable: component)
    slot = create(:blueprint_cost_slot, build: blueprint.build, position: 1)
    create(:blueprint_cost_modifier, slot:)

    sign_in @user

    assert_api_response :post, 400,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body(
        name: "Bulwark", category: "component", unit: "units", quantity: 1,
        itemType: "Component", itemId: component.id,
        craftedBlueprintId: blueprint.id, craftedQualities: {}
      )
  end

  test "POST /hangar/inventories/:slug/items files a deposit under the caller's own contract" do
    contract = own_contract

    sign_in @user

    assert_api_response :post, 201,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body(quantity: 40, contractId: contract.id)

    entry = @inventory.inventory_items.sole

    assert_equal contract, entry.fleet_contract
    assert_equal @user, entry.fleet_contract_contributor
    assert_equal 40, contract.reload.progress.lines.sole.delivered
  end

  test "POST /hangar/inventories/:slug/items refuses a contract the caller is not working" do
    contract = own_contract(working: false)

    sign_in @user

    assert_no_difference -> { InventoryItem.count } do
      assert_api_response :post, 400,
        path_params: {hangarInventorySlug: @inventory.slug},
        body: item_body(contractId: contract.id) do
        assert_equal "fleetContractId", parsed_body["errors"].sole["attribute"]
        assert_equal "not_a_contractor", parsed_body["errors"].sole["messages"].sole["code"]
      end
    end
  end

  test "POST /hangar/inventories/:slug/items refuses a contract delivering into a fleet inventory" do
    fleet = create(:fleet, members: [@user])
    contract = create(:fleet_contract, :in_progress, fleet:)
    create(:fleet_contract_assignment, :lead, fleet_contract: contract, user: @user)

    sign_in @user

    assert_api_response :post, 400,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body(contractId: contract.id) do
      assert_equal "not_its_destination", parsed_body["errors"].sole["messages"].sole["code"]
    end
  end

  test "POST /hangar/inventories/:slug/items refuses a contract delivering somewhere else" do
    contract = own_contract
    other = create(:inventory, holder: @user)

    sign_in @user

    assert_api_response :post, 400,
      path_params: {hangarInventorySlug: other.slug},
      body: item_body(contractId: contract.id) do
      assert_equal "not_its_destination", parsed_body["errors"].sole["messages"].sole["code"]
    end
  end

  test "POST /hangar/inventories/:slug/items returns 400 for a zero quantity" do
    sign_in @user

    assert_api_response :post, 400,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body(quantity: 0)
  end

  test "POST /hangar/inventories/:slug/items returns 404 for another user's inventory" do
    sign_in @other_user

    assert_api_response :post, 404,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body
  end

  test "POST /hangar/inventories/:slug/items returns 401 when not signed in" do
    assert_api_response :post, 401,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: item_body
  end

  test "POST /hangar/inventories/:slug/items with OAuth bearer token" do
    assert_api_response :post, 201,
      path_params: {hangarInventorySlug: @inventory.slug},
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:write"]),
      body: item_body
  end

  private def own_contract(working: true)
    fleet = create(:fleet, members: [@user])
    contract = create(:fleet_contract, :in_progress, fleet:, created_by: @user,
      destination_inventory: @inventory, destination_fleet_inventory: nil)
    contract.fleet_contract_items.destroy_all
    create(:fleet_contract_item, fleet_contract: contract,
      name: "Quantanium", category: :commodity, unit: :scu, quantity: 800)
    if working
      contract.fleet_contract_assignments.create!(user: @user, role: :lead,
        aasm_state: "accepted", accepted_at: Time.current)
    end
    contract
  end
end
