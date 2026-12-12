# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsInventoryStockLayoutTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/inventories/{fleetInventorySlug}/stock-layout" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "fleetInventorySlug", in: :path, schema: {type: :string}, description: "Inventory slug"

    put("Arrange Fleet Inventory Stock") do
      operationId "arrangeFleetInventoryStock"
      tags "FleetInventoryStock"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::InventoryStockLayoutInput

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:write"]},
        {OpenId: ["fleet", "fleet:write"]}
      ]

      response(204, "no content")

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_logistics")
    @admin = create(:user)
    @fleet = create(:fleet, admins: [@admin])
    @inventory = create(:fleet_inventory, fleet: @fleet)

    create(:fleet_inventory_item, fleet_inventory: @inventory,
      name: "Quantanium", category: :commodity, unit: :scu, quantity: 32)

    @position = @inventory.positions.find_by!(name: "Quantanium")
    @body = {positionIds: [@position.id], placements: [{positionId: @position.id, hold: "0:10x4x4", x: 0, y: 0, z: 0, rotated: false, size: 32}]}
  end

  test "PUT stores the layout for an officer" do
    sign_in @admin

    assert_api_response :put, 204,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: @body

    assert_equal 1, @position.reload.placements.size
  end

  test "PUT is refused for a member without inventory write access" do
    member = create(:user)
    create(:fleet_membership, fleet: @fleet, user: member, aasm_state: :accepted)

    sign_in member

    assert_api_response :put, 403,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: @body

    assert_empty @position.reload.placements
  end

  test "PUT returns 401 when not signed in" do
    assert_api_response :put, 401,
      path_params: {fleetSlug: @fleet.slug, fleetInventorySlug: @inventory.slug},
      body: @body
  end
end
