# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarStarmapTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/starmap" do
    get("Where the hangar's ships are and where the player was last seen") do
      operationId "hangarStarmap"
      tags "Hangar"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["hangar", "hangar:read"]},
        {OpenId: ["hangar", "hangar:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Hangar::HangarStarmap
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @system = create(:location, name: "Stanton", kind: "system")
    @planet = create(:location, name: "Hurston", kind: "planet", parent: @system, system: @system)
    @city = create(:location, name: "Lorville", kind: "city", parent: @planet, system: @system)
    @vehicle = create(:vehicle, user: @user, location_id: @city.id)
    create(:vehicle, user: @user)
    create(:vehicle, user: @user, wanted: true, location_id: @city.id)
    create(:vehicle, location_id: @city.id)
  end

  test "GET lists the owner's ships with a place, each with the places it lies in" do
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal [@vehicle.id], parsed_body["ships"].pluck("vehicleId")
      assert_equal [@city.id, @planet.id, @system.id], parsed_body.dig("ships", 0, "path")
      assert_equal "Lorville", parsed_body.dig("ships", 0, "location", "name")
      assert_nil parsed_body["lastSeen"]
    end
  end

  test "GET names where the player was last seen" do
    create(:user_game_state, user: @user, last_location: @planet, last_location_at: 1.hour.ago)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal "Hurston", parsed_body.dig("lastSeen", "location", "name")
      assert_equal [@planet.id, @system.id], parsed_body.dig("lastSeen", "path")
    end
  end

  test "GET shows a client with hangar access the ships but not where the player was" do
    create(:user_game_state, user: @user, last_location: @planet, last_location_at: 1.hour.ago)

    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: "hangar:read") do
      assert_equal 1, parsed_body["ships"].size
      assert_nil parsed_body["lastSeen"]
    end
  end

  test "GET shows the game sync's own client where the player was" do
    create(:user_game_state, user: @user, last_location: @planet, last_location_at: 1.hour.ago)

    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: "hangar:read game:write") do
      assert_equal "Hurston", parsed_body.dig("lastSeen", "location", "name")
    end
  end

  test "GET shows each ship by its model's angled view, the coloured one first" do
    @vehicle.model.angled_view.attach(io: file_fixture("test.png").open, filename: "angled.png", content_type: "image/png")
    @vehicle.model.angled_view_colored.attach(io: file_fixture("test.png").open, filename: "angled-colored.png", content_type: "image/png")
    other = create(:vehicle, user: @user, location_id: @planet.id)
    sign_in @user

    assert_api_response :get, 200 do
      views = parsed_body["ships"].to_h { |ship| [ship["vehicleId"], ship["angledView"]] }
      assert_equal "angled-colored.png", views.dig(@vehicle.id, "name")
      assert_predicate views.dig(@vehicle.id, "smallUrl"), :present?
      assert_nil views[other.id]
    end
  end

  test "GET loads the models' views once, however many ships there are" do
    sign_in @user
    get "/api/v1/hangar/starmap"
    queries = count_queries('FROM "active_storage_attachments"') { get "/api/v1/hangar/starmap" }

    3.times { create(:vehicle, user: @user, location_id: @city.id) }

    assert_equal queries, count_queries('FROM "active_storage_attachments"') { get "/api/v1/hangar/starmap" }
  end

  test "GET reads each level of places once, however many ships there are" do
    5.times do
      station = create(:location, parent: @planet, system: @system)
      create(:vehicle, user: @user, location_id: station.id)
    end
    sign_in @user
    get "/api/v1/hangar/starmap"

    queries = count_location_queries { get "/api/v1/hangar/starmap" }
    create(:vehicle, user: @user, location_id: create(:location, parent: @planet, system: @system).id)

    assert_equal queries, count_location_queries { get "/api/v1/hangar/starmap" }
    assert_equal 7, parsed_body["ships"].size
  end

  private def count_location_queries(&)
    count_queries('FROM "locations"', &)
  end

  private def count_queries(table)
    count = 0
    counter = ->(*, payload) { count += 1 if payload[:sql].include?(table) }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { yield }
    count
  end

  test "GET needs a user" do
    assert_api_response :get, 401
  end
end
