# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarExportTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/export" do
    get("Export your personal Hangar") do
      operationId "hangarExport"
      tags "Hangar"
      produces "application/json"

      parameter name: "q", in: :query,
        schema: ::V1::Schemas::Queries::HangarQuery,
        style: :deepObject,
        explode: true,
        required: false

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Vehicles::VehicleExportsList
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  test "GET /hangar/export returns vehicle exports" do
    user = create(:user, wanted_vehicle_count: 2, vehicle_count: 3)
    sign_in user

    assert_api_response :get, 200 do
      assert_operator parsed_body.count, :>, 0
    end
  end

  test "GET /hangar/export says how a ship was acquired" do
    user = create(:user)
    create(:vehicle, user:, wanted: false, bought_via: :reward_or_loot)
    sign_in user

    assert_api_response :get, 200 do
      assert_equal "reward_or_loot", parsed_body.sole["boughtVia"]
    end
  end

  test "GET /hangar/export names the snub craft a ship came with in place of its model's" do
    user = create(:user)
    stock = create(:model, name: "C8 Pisces")
    swapped_in = create(:model, name: "C8X Pisces Expedition")
    model = create(:model).tap { |m| m.snub_crafts << stock }
    create(:vehicle, user:, model:, wanted: false, snub_craft_swaps: {stock.id => swapped_in.id})
    sign_in user

    assert_api_response :get, 200 do
      exported = parsed_body.find { |item| item["name"] == model.name }
      assert_equal([{"replaces" => "C8 Pisces", "with" => "C8X Pisces Expedition"}], exported["snubCraftSwaps"])
    end
  end

  test "GET /hangar/export lists the paints a ship owns" do
    user = create(:user)
    vehicle = create(:vehicle, user:, wanted: false)
    paint = create(:model_paint, model: vehicle.model)
    vehicle.update!(model_paint_ids: [paint.id])
    sign_in user

    assert_api_response :get, 200 do
      assert_equal [paint.slug], parsed_body.sole["paintSlugs"]
    end
  end

  test "GET /hangar/export returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /hangar/export with OAuth bearer token" do
    user = create(:user, wanted_vehicle_count: 2, vehicle_count: 3)

    assert_api_response :get, 200, headers: oauth_headers_for(user, scopes: ["hangar", "hangar:read"])
  end
end
