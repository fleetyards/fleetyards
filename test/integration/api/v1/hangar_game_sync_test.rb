# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarGameSyncTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/game-sync" do
    post("Sync what the overlay read from the game") do
      operationId "syncGame"
      tags "Hangar"
      consumes "application/json"
      produces "application/json"

      request_body required: true, schema: ::V1::Schemas::Inputs::GameSyncInput

      security [
        {Oauth2: ["game:write"]},
        {OpenId: ["game:write"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Hangar::GameSyncResult
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "insufficient scope") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Remove everything synced from the game") do
      operationId "destroyGameSync"
      tags "Hangar"

      security [
        {Oauth2: ["game:write"]},
        {OpenId: ["game:write"]}
      ]

      response(204, "successful")

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "insufficient scope") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    @model = create(:model, sc_key: "drak_cutlass_black")
    @vehicle = create(:vehicle, user: @user, model: @model)
  end

  def session_body(**overrides)
    {
      id: SecureRandom.uuid,
      className: "DRAK_Cutlass_Black",
      crewRole: "pilot",
      startedAt: "2026-12-04T18:00:00Z",
      endedAt: "2026-12-04T19:38:00Z",
      startLocation: {id: "a", displayName: "Lorville", hierarchy: [{id: "s", displayName: "Stanton"}]},
      endLocation: {id: "b", displayName: "Port Tressler"}
    }.merge(overrides)
  end

  def headers(scopes = "game:write")
    oauth_headers_for(@user, scopes:)
  end

  test "POST logs a session and reports what it did with each" do
    body = {
      client: {name: "fy-overlay", version: "0.3.0"},
      gameVersion: "5.0.203.36261",
      channel: "live",
      sessions: [session_body, session_body(className: "XNAA_SanTokYai")]
    }

    assert_api_response :post, 200, body:, headers: headers do
      logged, unmatched = parsed_body["sessions"]

      assert_equal "logged", logged["outcome"]
      assert_equal @vehicle.id, logged["vehicleId"]
      assert_equal "unmatched", unmatched["outcome"]
      assert_equal false, parsed_body["walletStored"]
    end

    entry = @vehicle.log_entries.sole

    assert_equal "fy-overlay", entry.data.dig("client", "name")
    assert_not entry.public?
  end

  test "POST answers with the ships to pick from when the model is in the hangar twice" do
    second = create(:vehicle, user: @user, model: @model)

    assert_api_response :post, 200, body: {channel: "live", sessions: [session_body]}, headers: headers do
      result = parsed_body["sessions"].first

      assert_equal "ambiguous", result["outcome"]
      assert_equal [@vehicle.id, second.id].sort, result["vehicleIds"].sort
    end
  end

  # What the overlay sends, field for field: the build on each session instead
  # of the batch, and only an end location for where the ship was left.
  def overlay_session(**overrides)
    place = {
      id: "b", displayName: "Lorville",
      hierarchy: [{id: "s", displayName: "Stanton"}, {id: "b", displayName: "Lorville"}],
      jurisdiction: {id: "h", displayName: "Hurston Dynamics"},
      armisticeZone: true
    }

    {
      id: SecureRandom.uuid,
      className: "DRAK_Cutlass_Black",
      name: "Drake Cutlass Black",
      manufacturer: "Drake Interplanetary",
      vehicleType: "spaceship",
      crewRole: "pilot",
      gameVersion: "5.0.205.46557",
      channel: "live",
      startedAt: "2026-12-04T18:02:11.123456789Z",
      endedAt: "2026-12-04T19:40:03.987654321Z",
      startLocation: place,
      endLocation: place,
      quantumJumps: [{at: "2026-12-04T18:40:00Z", destination: {id: "c", displayName: "Crusader"}}, {at: "2026-12-04T18:50:00Z"}]
    }.merge(overrides)
  end

  test "POST takes the overlay's batch and answers with names" do
    lorville = create(:location, name: "Lorville", kind: "city")
    aurora = create(:model, sc_key: "rsi_aurora_mr")
    sessions = [
      overlay_session,
      overlay_session(className: "RSI_Aurora_MR", channel: "ptu"),
      overlay_session(className: "XNAA_SanTokYai")
    ]
    body = {
      client: {name: "fy-overlay", version: "0.1.0"},
      sessions:,
      contract: {
        contractId: "c1", title: "Deliver cargo", giverName: "Covalex",
        objectivesCompleted: 0, objectivesTotal: 2, at: "2026-12-04T19:40:03.987654321Z"
      }
    }

    assert_api_response :post, 200, body:, headers: headers("game:write game:contract") do
      logged, missing, unmatched = parsed_body["results"]

      assert_equal sessions.pluck(:id), parsed_body["results"].pluck("sessionId")
      assert_equal "logged", logged["status"]
      assert_equal @vehicle.id, logged["vehicleId"]
      assert_equal [], logged["candidates"]
      assert_equal "notInHangar", missing["status"]
      assert_equal({"id" => aurora.id, "name" => aurora.name, "slug" => aurora.slug}, missing["model"])
      assert_equal "unmatched", unmatched["status"]
      assert_not unmatched.key?("model")
    end

    entry = @vehicle.log_entries.sole

    assert_equal "5.0.205.46557", entry.data["game_version"]
    assert_equal "spaceship", entry.data["vehicle_type"]
    assert_equal lorville.id, @vehicle.reload.location_id
  end

  test "POST names the ships to pick from" do
    named = create(:vehicle, user: @user, model: @model, name: "Valkyrie")

    assert_api_response :post, 200, body: {sessions: [overlay_session]}, headers: headers do
      result = parsed_body["results"].first

      assert_equal "ambiguous", result["status"]
      assert_includes result["candidates"], {"id" => named.id, "name" => %(#{@model.name} "Valkyrie")}
      assert_equal 2, result["candidates"].size
    end
  end

  test "POST stores the wallet and contract only with their scopes" do
    body = {
      channel: "live",
      wallet: {uecBalance: 1_234_567, at: "2026-12-04T19:00:00Z"},
      contract: {contractId: "c1", title: "Deliver cargo", objectivesCompleted: 2, objectivesTotal: 5, at: "2026-12-04T19:00:00Z"}
    }

    assert_api_response :post, 200, body:, headers: headers("game:write game:wallet") do
      assert parsed_body["walletStored"]
      assert_equal false, parsed_body["contractStored"]
    end

    state = @user.reload.game_state

    assert_equal 1_234_567, state.uec_balance
    assert_nil state.contract
  end

  test "POST clears the tracked contract when it is sent as null" do
    create(:user_game_state, user: @user, contract: {"title" => "Old"}, contract_at: 1.day.ago)

    assert_api_response :post, 200, body: {channel: "live", contract: nil}, headers: headers("game:write game:contract") do
      assert parsed_body["contractStored"]
    end

    assert_nil @user.reload.game_state.contract
  end

  test "POST without the game:write scope is forbidden, not unauthorized" do
    assert_api_response :post, 403, body: {channel: "live"}, headers: headers("hangar hangar:write") do
      assert_equal "insufficient_scope", parsed_body["code"]
      assert_includes parsed_body["message"], "game:write"
      assert_includes response.headers["WWW-Authenticate"], %(error="insufficient_scope")
    end
  end

  test "POST with a revoked token is unauthorized" do
    token = create(:oauth_access_token, resource_owner_id: @user.id, scopes: "game:write", revoked_at: 1.minute.ago)

    assert_api_response :post, 401, body: {channel: "live"}, headers: {"Authorization" => "Bearer #{token.token}"}
  end

  test "POST is refused for a browser session" do
    sign_in @user

    assert_api_response :post, 401, body: {channel: "live"}
  end

  test "DELETE removes what the sync wrote and nothing else" do
    location = create(:location)
    synced = create(:vehicle_log_entry, :game_sync, vehicle: @vehicle)
    manual = create(:vehicle_log_entry, vehicle: @vehicle)
    @vehicle.update!(location: location.name, location_id: location.id, location_synced_at: 1.hour.ago)
    typed = create(:vehicle, user: @user, location: "Parked behind the hab")
    create(:user_game_state, user: @user)
    stranger_entry = create(:vehicle_log_entry, :game_sync)

    assert_api_response :delete, 204, headers: headers

    assert_not VehicleLogEntry.exists?(synced.id)
    assert VehicleLogEntry.exists?(manual.id)
    assert VehicleLogEntry.exists?(stranger_entry.id)
    assert_nil @vehicle.reload.location_id
    assert_nil @vehicle.location
    assert_equal "Parked behind the hab", typed.reload.location
    assert_nil @user.reload.game_state
  end

  test "DELETE needs a token" do
    assert_api_response :delete, 401
  end
end
