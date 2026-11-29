# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsVehiclesExportTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/{fleetSlug}/vehicles/export" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"

    get("Fleet Vehicles List") do
      operationId "fleetVehiclesExport"
      tags "Fleets"
      produces "application/json"

      parameter name: "q", in: :query,
        schema: ::V1::Schemas::Queries::FleetVehicleQuery,
        style: :deepObject,
        explode: true,
        required: false

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:read"]},
        {OpenId: ["fleet", "fleet:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::FleetVehicleExportsList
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
    Sidekiq::Testing.inline!
    @admin = create(:user, vehicle_count: 2)
    @member = create(:user, vehicle_count: 1)
    @fleet = create(:fleet, admins: [@admin], members: [@member])
  end

  teardown do
    Sidekiq::Testing.fake!
  end

  test "GET /fleets/:slug/vehicles/export returns vehicle exports" do
    sign_in @admin

    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      assert_equal 3, parsed_body.count
    end
  end

  test "GET /fleets/:slug/vehicles/export gives every ship of a member their avatar, and none for a hidden owner" do
    @admin.avatar.attach(io: file_fixture("test.png").open, filename: "test.png", content_type: "image/png")
    @member.update!(hide_owner: true)
    sign_in @admin

    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      by_owner = parsed_body.group_by { |entry| entry["username"] }
      admin_avatars = by_owner.fetch(@admin.username).map { |entry| entry["userAvatar"] }

      assert_equal 2, admin_avatars.size
      assert_not_nil admin_avatars.first
      assert_match %r{/representations/}, admin_avatars.first
      assert_equal 1, admin_avatars.uniq.size
      assert_equal [nil], by_owner.fetch(nil).map { |entry| entry["userAvatar"] }
    end
  end

  test "GET /fleets/:slug/vehicles/export lists ships of one model by their name" do
    model = create(:model)
    %w[Charlie Alpha Bravo].each { |name| create(:vehicle, user: @admin, model:, name:, name_visible: true) }
    sign_in @admin

    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      names = parsed_body.select { |entry| entry["slug"] == model.slug }.map { |entry| entry["shipName"] }

      assert_equal %w[Alpha Bravo Charlie], names
    end
  end

  test "GET /fleets/:slug/vehicles/export neither shows nor orders by a name its owner hides" do
    model = create(:model)
    create(:vehicle, user: @member, model:, name: "Zeta", name_visible: true)
    create(:vehicle, user: @member, model:, name: "Alpha", serial: "L8-4261-HA", name_visible: false)
    create(:vehicle, user: @member, model:, name: "Mike", name_visible: true)
    sign_in @admin

    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      ships = parsed_body.select { |entry| entry["slug"] == model.slug }

      assert_equal ["Mike", "Zeta", nil], ships.map { |entry| entry["shipName"] }
      assert_nil ships.last["shipSerial"]
    end
  end

  test "GET /fleets/:slug/vehicles/export filters by modelNameCont" do
    sign_in @admin

    assert_api_response :get, 200,
      path_params: {fleetSlug: @fleet.slug},
      params: {q: {"modelNameCont" => @fleet.models.first.name}} do
      assert_equal 1, parsed_body.count
    end
  end

  test "GET /fleets/:slug/vehicles/export is accessible to a non-admin member" do
    sign_in @member

    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      assert_equal 3, parsed_body.count
    end
  end

  test "GET /fleets/:slug/vehicles/export returns 401 when not signed in" do
    assert_api_response :get, 401, path_params: {fleetSlug: @fleet.slug}
  end

  test "GET /fleets/:slug/vehicles/export with OAuth bearer token" do
    assert_api_response :get, 200,
      path_params: {fleetSlug: @fleet.slug},
      headers: oauth_headers_for(@admin, scopes: ["fleet", "fleet:read"])
  end
end
