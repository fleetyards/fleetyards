# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarInventoryStockLayoutTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/inventories/{hangarInventorySlug}/stock-layout" do
    parameter name: "hangarInventorySlug", in: :path, schema: {type: :string}, description: "Inventory slug"

    put("Arrange Hangar Inventory Stock") do
      operationId "arrangeHangarInventoryStock"
      tags "HangarInventoryStock"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::InventoryStockLayoutInput

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:write"]},
        {OpenId: ["hangar", "hangar:write"]}
      ]

      response(204, "no content")

      response(400, "bad request") do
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
    @inventory = create(:inventory, holder: @user)

    create(:inventory_item, inventory: @inventory,
      name: "Quantanium", category: :commodity, unit: :scu, quantity: 64)
    create(:inventory_item, inventory: @inventory,
      name: "Titanium", category: :commodity, unit: :scu, quantity: 8)

    @quantanium = @inventory.positions.find_by!(name: "Quantanium")
    @titanium = @inventory.positions.find_by!(name: "Titanium")
  end

  def placement(position, **attrs)
    {positionId: position.id, hold: "0:10x4x4", x: 0, y: 0, z: 0, rotated: false, size: 32}.merge(attrs)
  end

  test "PUT stores each position's crates" do
    sign_in @user

    assert_api_response :put, 204,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [@quantanium.id], placements: [placement(@quantanium), placement(@quantanium, y: 2, rotated: true)]}

    assert_equal(
      [
        {"hold" => "0:10x4x4", "x" => 0, "y" => 0, "z" => 0, "rotated" => false, "size" => 32},
        {"hold" => "0:10x4x4", "x" => 0, "y" => 2, "z" => 0, "rotated" => true, "size" => 32}
      ],
      @quantanium.reload.placements
    )
  end

  test "PUT clears a position it covers without placements" do
    @titanium.update!(placements: [{hold: "0:10x4x4", x: 8, y: 0, z: 0, rotated: false, size: 8}])
    sign_in @user

    assert_api_response :put, 204,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [@quantanium.id, @titanium.id], placements: [placement(@quantanium)]}

    assert_empty @titanium.reload.placements
  end

  # A player looking at older stock has not seen a position added since, nor
  # where someone stood its crates.
  test "PUT leaves a position it does not cover alone" do
    @titanium.update!(placements: [{hold: "0:10x4x4", x: 8, y: 0, z: 0, rotated: false, size: 8}])
    sign_in @user

    assert_api_response :put, 204,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [@quantanium.id], placements: [placement(@quantanium)]}

    assert_equal 1, @titanium.reload.placements.size
  end

  test "PUT refuses a placement for a position it does not cover" do
    sign_in @user

    assert_api_response :put, 400,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [@titanium.id], placements: [placement(@quantanium)]}

    assert_empty @quantanium.reload.placements
  end

  test "the stock list says where each crate stands" do
    @quantanium.update!(placements: [{hold: "0:10x4x4", x: 1, y: 2, z: 0, rotated: true, size: 32}])
    sign_in @user

    get "/api/v1/hangar/inventories/#{@inventory.slug}/stock"

    row = response.parsed_body.find { |position| position["name"] == "Quantanium" }

    assert_equal [{"hold" => "0:10x4x4", "x" => 1, "y" => 2, "z" => 0, "rotated" => true, "size" => 32}],
      row["placements"]
  end

  test "PUT refuses a position of another inventory" do
    other = create(:inventory, holder: @user, name: "Other")
    create(:inventory_item, inventory: other, name: "Gold", category: :commodity, unit: :scu, quantity: 1)
    sign_in @user

    assert_api_response :put, 400,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [other.positions.first.id], placements: [placement(other.positions.first)]}

    assert_empty other.positions.first.reload.placements
  end

  test "PUT refuses a negative cell" do
    sign_in @user

    put "/api/v1/hangar/inventories/#{@inventory.slug}/stock-layout",
      params: {positionIds: [@quantanium.id], placements: [placement(@quantanium, x: -1)]}, as: :json

    assert_response :bad_request
    assert_empty @quantanium.reload.placements
  end

  test "PUT returns 404 for another user's inventory" do
    sign_in create(:user)

    assert_api_response :put, 404,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [], placements: []}
  end

  test "PUT returns 401 when not signed in" do
    assert_api_response :put, 401,
      path_params: {hangarInventorySlug: @inventory.slug},
      body: {positionIds: [], placements: []}
  end
end
