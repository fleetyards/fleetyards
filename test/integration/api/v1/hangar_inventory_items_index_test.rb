# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarInventoryItemsIndexTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/inventories/{hangarInventorySlug}/items" do
    parameter name: "hangarInventorySlug", in: :path, schema: {type: :string}, description: "Inventory slug"

    get("Hangar Inventory Items List") do
      operationId "hangarInventoryItems"
      tags "HangarInventoryItems"
      produces "application/json"

      parameter "$ref": "#/components/parameters/PageParameter"
      parameter name: "perPage", in: :query, schema: {type: :string, default: InventoryItem.default_per_page}, required: false
      parameter name: "q", in: :query,
        schema: ::V1::Schemas::Queries::HangarInventoryItemQuery,
        style: :deepObject,
        explode: true,
        required: false

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Hangar::Logistics::HangarInventoryItemsList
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

  test "GET /hangar/inventories/:slug/items lists the ledger entries" do
    create_list(:inventory_item, 3, inventory: @inventory)
    sign_in @user

    assert_api_response :get, 200, path_params: {hangarInventorySlug: @inventory.slug} do
      assert_equal 3, parsed_body["items"].count
    end
  end

  test "GET /hangar/inventories/:slug/items says which referenced items the build still ships" do
    create(:inventory_item, inventory: @inventory, name: "Current",
      item: create(:component, version: ScData::Source.version))
    create(:inventory_item, inventory: @inventory, name: "Dropped",
      item: create(:component, version: "0.0.1-live.1"))
    sign_in @user

    assert_api_response :get, 200, path_params: {hangarInventorySlug: @inventory.slug} do
      available = parsed_body["items"].to_h { |item| [item["name"], item.dig("item", "available")] }

      assert available["Current"]
      assert_not available["Dropped"]
    end
  end

  # A load retires a commodity by deleting its build, and leaves the row alone.
  test "GET /hangar/inventories/:slug/items picks up an item a load dropped after it was cached" do
    kept = create(:commodity)
    dropped = create(:commodity)
    create(:inventory_item, inventory: @inventory, name: "Kept", item: kept)
    create(:inventory_item, inventory: @inventory, name: "Dropped", item: dropped)
    sign_in @user

    with_fragment_caching do
      assert_api_response :get, 200, path_params: {hangarInventorySlug: @inventory.slug} do
        assert(parsed_body["items"].all? { |item| item.dig("item", "available") })
      end

      CommodityBuild.where(commodity: dropped).delete_all

      assert_api_response :get, 200, path_params: {hangarInventorySlug: @inventory.slug} do
        available = parsed_body["items"].to_h { |item| [item["name"], item.dig("item", "available")] }

        assert available["Kept"]
        assert_not available["Dropped"]
      end
    end
  end

  test "GET /hangar/inventories/:slug/items filters by category" do
    create(:inventory_item, inventory: @inventory, category: :commodity)
    create(:inventory_item, :component, inventory: @inventory)
    sign_in @user

    assert_api_response :get, 200,
      path_params: {hangarInventorySlug: @inventory.slug},
      params: {q: {categoryEq: "component"}} do
      assert_equal ["component"], parsed_body["items"].map { |item| item["category"] }
    end
  end

  test "GET /hangar/inventories/:slug/items sorts by quantity and by quality" do
    create(:inventory_item, inventory: @inventory, name: "Gold", quantity: 0.606, quality: 786)
    create(:inventory_item, inventory: @inventory, name: "Gold", quantity: 0.36, quality: 120)
    create(:inventory_item, inventory: @inventory, name: "Gold", quantity: 1.5, quality: 400)
    sign_in @user

    assert_api_response :get, 200,
      path_params: {hangarInventorySlug: @inventory.slug},
      params: {q: {s: "quantity desc"}} do
      assert_equal [1.5, 0.606, 0.36], parsed_body["items"].map { |item| item["quantity"] }
    end

    assert_api_response :get, 200,
      path_params: {hangarInventorySlug: @inventory.slug},
      params: {q: {s: "quality asc"}} do
      assert_equal [120, 400, 786], parsed_body["items"].map { |item| item["quality"] }
    end
  end

  test "GET /hangar/inventories/:slug/items returns 404 for another user's inventory" do
    sign_in @other_user

    assert_api_response :get, 404, path_params: {hangarInventorySlug: @inventory.slug}
  end

  test "GET /hangar/inventories/:slug/items returns 401 when not signed in" do
    assert_api_response :get, 401, path_params: {hangarInventorySlug: @inventory.slug}
  end

  test "GET /hangar/inventories/:slug/items with OAuth bearer token" do
    assert_api_response :get, 200,
      path_params: {hangarInventorySlug: @inventory.slug},
      headers: oauth_headers_for(@user, scopes: ["hangar", "hangar:read"])
  end
  # A position's ledger history is fetched by its id rather than by matching the
  # three labels, so it survives a rename and cannot pick up a second position
  # whose name happens to parameterize the same way.
  test "GET /hangar/inventories/:slug/items filters by position" do
    sign_in @user

    quantanium = create(:inventory_item, inventory: @inventory, name: "Quantanium",
      category: :commodity, unit: :scu, quantity: 100)
    create(:inventory_item, inventory: @inventory, name: "Titanium",
      category: :commodity, unit: :scu, quantity: 5)

    assert_api_response :get, 200,
      path_params: {hangarInventorySlug: @inventory.slug},
      params: {q: {positionIdEq: quantanium.position_id}} do
      assert_equal ["Quantanium"], parsed_body["items"].map { |item| item["name"] }.uniq
    end
  end
end
