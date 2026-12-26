# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarOwnedComponentsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/owned-components" do
    get("Hangar Owned Components") do
      operationId "hangarOwnedComponents"
      tags "Hangar"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Hangar::OwnedComponentsList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @component = create(:component, name: "Bulwark")
    @inventory = create(:inventory, holder: @user, name: "Workshop")
  end

  def store(component = @component, inventory: @inventory, **attributes)
    create(:inventory_item, :component, inventory:, item: component, name: component&.name || "Bulwark",
      quantity: 1, entry_type: :deposit, **attributes)
  end

  def owned
    lots = nil
    assert_api_response(:get, 200) { lots = parsed_body }
    lots
  end

  test "names what is left in an inventory, and which" do
    store(quantity: 5)
    store(quantity: 2, entry_type: :withdrawal)
    sign_in @user

    assert_equal [{"componentId" => @component.id, "quantity" => 3,
                   "inventory" => {"name" => "Workshop", "slug" => @inventory.slug}}], owned
  end

  test "leaves out what is used up, other users' stock and gear" do
    store
    store(entry_type: :withdrawal)
    store(inventory: create(:inventory, holder: create(:user)))
    create(:inventory_item, inventory: @inventory, item: create(:equipment), name: "Rifle", category: :weapon,
      unit: :units, quantity: 1, entry_type: :deposit)
    sign_in @user

    assert_empty owned
  end

  test "leaves out a position holding parts nobody named" do
    store(quantity: 2)
    store(item: nil, quantity: 1)
    sign_in @user

    assert_empty owned
  end

  test "names the ship an inventory is aboard" do
    vehicle = create(:vehicle, user: @user, name: "Old Faithful")
    store(inventory: create(:inventory, holder: @user, vehicle:, name: "Hold"))
    sign_in @user

    assert_equal "Old Faithful", owned.sole["inventory"]["vehicleName"]
  end

  test "holds each crafted grade apart, with its recipe" do
    blueprint = create(:blueprint, craftable: @component)
    slot = create(:blueprint_cost_slot, build: blueprint.build, position: 1)
    create(:blueprint_cost_modifier, slot:)
    blueprint.reload

    store(quantity: 4)
    store(quantity: 2, crafted_blueprint: blueprint, crafted_qualities: {1 => 750})
    store(quantity: 1, crafted_blueprint: blueprint, crafted_qualities: {1 => 900})
    sign_in @user

    lots = owned.sort_by { |lot| -lot["quantity"] }

    assert_equal [4, 2, 1], lots.pluck("quantity")
    assert_equal [nil, {"blueprintId" => blueprint.id, "blueprintSlug" => blueprint.slug,
                        "qualities" => [{"position" => 1, "quality" => 750}]}], lots.first(2).pluck("crafted")
    assert_equal 900, lots.last["crafted"]["qualities"].sole["quality"]
  end

  test "offers a crafted part whose recipe was reshaped as the plain part" do
    blueprint = create(:blueprint, craftable: @component)
    slot = create(:blueprint_cost_slot, build: blueprint.build, position: 1)
    create(:blueprint_cost_modifier, slot:)
    blueprint.reload
    store(crafted_blueprint: blueprint, crafted_qualities: {1 => 750})
    slot.update!(position: 2)
    sign_in @user

    assert_nil owned.sole["crafted"]
  end

  test "counts synced components once, wherever they went" do
    create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "Bulwark", quantity: 2,
      rsi_pledge_id: "1", catalogue_component: @component)
    create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "Bulwark", quantity: 1,
      rsi_pledge_id: "2", catalogue_component: @component)
    stored = create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "Bulwark", quantity: 1,
      rsi_pledge_id: "3", catalogue_component: @component)
    create(:hangar_pledge_item, user: @user, kind: "ship_component", name: "Unknown part", rsi_pledge_id: "4")
    store(source_pledge_item_key: stored.source_key)
    sign_in @user

    assert_equal [[1, "Workshop"], [3, nil]], owned.map { |lot| [lot["quantity"], lot.dig("inventory", "name")] }
  end

  test "needs a signed-in user" do
    assert_api_response :get, 401
  end

  test "takes a token that may read the hangar" do
    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:read"])
  end
end
