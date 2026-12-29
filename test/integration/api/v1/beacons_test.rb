# frozen_string_literal: true

require "openapi_helper"

class Api::V1::BeaconsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["game:beacons"]},
    {OpenId: ["game:beacons"]}
  ].freeze

  api_path "/beacons" do
    get("The user's own beacon, and the open ones of their squad, fleets and friends") do
      operationId "beacons"
      tags "Beacons"
      produces "application/json"
      security SECURITY

      response(200, "successful") { schema ::V1::Schemas::Beacons::BeaconBoard }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end

    post("Call for help") do
      operationId "createBeacon"
      tags "Beacons"
      consumes "application/json"
      produces "application/json"
      security SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::BeaconInput

      response(201, "successful") { schema ::V1::Schemas::Beacons::Beacon }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/beacons/{id}/close" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true

    put("End the user's own beacon") do
      operationId "closeBeacon"
      tags "Beacons"
      consumes "application/json"
      produces "application/json"
      security SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::BeaconCloseInput

      response(200, "successful") { schema ::V1::Schemas::SuccessResponse }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
      response(404, "not found, or over") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/beacons/{id}/response" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true

    post("Be on the way to a beacon") do
      operationId "respondToBeacon"
      tags "Beacons"
      produces "application/json"
      security SECURITY

      response(200, "successful, also if the user already was") { schema ::V1::Schemas::Beacons::Beacon }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
      response(404, "not found, or over") { schema ::Shared::V1::Schemas::StandardError }
      response(409, "enough helpers, or sent away by the caller") { schema ::Shared::V1::Schemas::StandardError }
    end

    delete("No longer be on the way") do
      operationId "withdrawFromBeacon"
      tags "Beacons"
      produces "application/json"
      security SECURITY

      response(200, "successful, also if the user was not") { schema ::V1::Schemas::SuccessResponse }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/beacons/{id}/helpers/{userId}" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true
    parameter name: "userId", in: :path, schema: {type: :string, format: :uuid}, required: true

    delete("Send a helper away from the user's own beacon") do
      operationId "declineBeaconHelper"
      tags "Beacons"
      produces "application/json"
      security SECURITY

      response(200, "successful") { schema ::V1::Schemas::SuccessResponse }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
      response(404, "not found, or over") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  PLACE = {id: "Nyx1", displayName: "Nyx I", hierarchy: [{id: "NyxSolarSystem", displayName: "Nyx System"}, {id: "Nyx1", displayName: "Nyx I"}]}.freeze
  POSITION = {system: "nyx", body: "Nyx1", at: "2026-12-29T10:00:00.950Z", gameTime: 32_244_422_057_991, pos: [-1.5, 2000.25, 3e9]}.freeze

  setup do
    ::Squad.reset!
    @user = create(:user)
    @caller = create(:user)
    @fleet = create(:fleet)
    [@user, @caller].each { |user| create(:fleet_membership, :accepted, fleet: @fleet, user:) }
  end

  teardown { ::Squad.reset! }

  def headers(user = @user, scopes: "game:beacons")
    oauth_headers_for(user, scopes:)
  end

  def board(user = @user)
    get "/api/v1/beacons", headers: headers(user)
    assert_response :ok
    response.parsed_body
  end

  test "GET lists open beacons of the user's fleets, and the fleets to choose from" do
    beacon = create(:beacon, user: @caller, to: [@fleet], reward: 50_000, place: PLACE, position: POSITION)
    create(:beacon, to: [create(:fleet)])

    assert_api_response :get, 200, headers: headers, path_params: {}
    seen = parsed_body["beacons"].sole
    assert_equal [beacon.id, 50_000, "Nyx I"], [seen["id"], seen["reward"], seen.dig("place", "displayName")]
    assert_nil seen["position"], "the exact position is for helpers only"
    assert_equal [@fleet.id], parsed_body["fleets"].pluck("id")
    assert_nil parsed_body["own"]
  end

  test "GET names only the fleets the reader shares with the caller" do
    secret = create(:fleet)
    create(:fleet_membership, :accepted, fleet: secret, user: @caller)
    create(:beacon, user: @caller, to: [@fleet, secret])

    assert_equal [@fleet.id], board["beacons"].sole["fleets"].pluck("id")
    assert_equal [@fleet.id, secret.id].sort, board(@caller)["own"]["fleets"].pluck("id").sort
  end

  test "GET hides a beacon once either side has left the fleet, and from whoever is only invited" do
    create(:beacon, user: @caller, to: [@fleet])
    invited = create(:user)
    create(:fleet_membership, :invited, fleet: @fleet, user: invited)

    assert_equal 1, board["beacons"].size
    assert_empty board(invited)["beacons"]

    @caller.fleet_memberships.sole.update_columns(discarded_at: Time.current)
    assert_empty board["beacons"]

    @caller.fleet_memberships.sole.update_columns(discarded_at: nil)
    @user.fleet_memberships.sole.update_columns(discarded_at: Time.current)
    assert_empty board["beacons"]
  end

  test "GET shows a squad's beacon while both are in the squad" do
    squad = ::Squad.create!(@caller)
    stranger = create(:user)
    create(:beacon, user: @caller, squad_code: squad.code)
    assert_empty board(stranger)["beacons"]

    ::Squad.join(squad.code, stranger)
    assert_equal 1, board(stranger)["beacons"].size

    ::Squad.leave(@caller)
    assert_empty board(stranger)["beacons"]
  end

  test "a beacon to friends is for accepted friends only, and ends with the friendship" do
    friend, asked, ignored, stranger = create_list(:user, 4)
    friendship = create(:friendship, :accepted, requester: friend, addressee: @caller)
    create(:friendship, requester: @caller, addressee: asked)
    create(:friendship, :ignored, requester: @caller, addressee: ignored)
    beacon = create(:beacon, user: @caller, friends: true, to: [@fleet])

    assert board(friend)["beacons"].sole["friends"]
    [asked, ignored, stranger].each { |user| assert_empty board(user)["beacons"] }
    assert_equal false, board["beacons"].sole["friends"], "a fleet member isn't told that friends got it too"
    assert_equal [true, 1], [board(@caller)["own"]["friends"], board(@caller)["friendCount"]]

    post "/api/v1/beacons/#{beacon.id}/response", headers: headers(friend)
    assert_response :ok
    friendship.destroy!
    assert_empty board(friend)["beacons"]
    assert_empty beacon.reload.helpers
  end

  test "GET names helpers only to the caller and whoever knows them" do
    friend, mate, helper = create_list(:user, 3)
    create(:friendship, :accepted, requester: friend, addressee: @caller)
    [mate, helper].each { |user| create(:fleet_membership, :accepted, fleet: @fleet, user:) }
    beacon = create(:beacon, user: @caller, friends: true, to: [@fleet], helpers_wanted: 3)
    beacon.respond(friend)
    beacon.respond(mate)

    seen = board["beacons"].sole
    assert_equal [[mate.id], 2], [seen["helpers"].pluck("id"), seen["helperCount"]]
    assert_equal [friend.id, mate.id], board(@caller)["own"]["helpers"].pluck("id")
    assert_equal [friend.id], board(friend)["beacons"].sole["helpers"].pluck("id")

    post "/api/v1/beacons/#{beacon.id}/response", headers: headers
    assert_equal [mate.id, @user.id], response.parsed_body["helpers"].pluck("id"), "answering tells no names either"

    create(:friendship, :accepted, requester: @user, addressee: friend)
    assert_equal [friend.id, mate.id, @user.id], board["beacons"].sole["helpers"].pluck("id")
  end

  test "a friend doesn't see a beacon that wasn't sent to friends" do
    friend = create(:user)
    create(:friendship, :accepted, requester: @caller, addressee: friend)
    create(:beacon, user: @caller, to: [@fleet])

    assert_empty board(friend)["beacons"]
  end

  test "POST sends a beacon to friends alone, if there are any" do
    post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "medical", friends: true}
    assert_response :bad_request

    create(:friendship, :accepted, requester: @user, addressee: create(:user))
    post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "medical", friends: true}
    assert_response :created
    assert response.parsed_body["friends"]
  end

  test "GET leaves out what has expired or was closed" do
    create(:beacon, user: @caller, to: [@fleet], expires_at: 1.second.ago)
    assert_empty board["beacons"]

    create(:beacon, to: [@fleet], closed_at: Time.current)
    assert_empty board["beacons"]
  end

  test "POST sends a beacon to the squad and fleets" do
    ::Squad.create!(@user)

    post "/api/v1/beacons", headers: headers, as: :json, params: {
      kind: "medical", note: " bleeding out ", reward: 25_000, helpersWanted: 2, squad: true, fleetIds: [@fleet.id],
      place: PLACE, position: POSITION, shard: "pub_euw1b_1_110"
    }

    assert_response :created
    body = response.parsed_body
    assert_equal ["medical", "bleeding out", 25_000, 2, true, [@fleet.id], "pub_euw1b_1_110"],
      body.values_at("kind", "note", "reward", "helpersWanted", "squad") + [body["fleets"].pluck("id"), body["shard"]]
    assert_equal PLACE.deep_stringify_keys, body["place"]
    assert_equal POSITION.stringify_keys, body["position"]
  end

  test "POST refuses a beacon nobody would get" do
    theirs = create(:fleet)

    post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "medical", squad: true, fleetIds: [theirs.id]}

    assert_response :bad_request
    assert_empty Beacon.all
  end

  test "POST refuses a second open beacon, but not after one that expired" do
    create(:beacon, user: @user, to: [@fleet])
    post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "refuel", fleetIds: [@fleet.id]}
    assert_response :bad_request

    travel 2.hours do
      post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "refuel", fleetIds: [@fleet.id]}
      assert_response :created
    end
  end

  test "POST refuses an unknown kind and a reward that is none" do
    [{kind: "party"}, {kind: "medical", reward: 0}, {kind: "medical", reward: -5}].each do |params|
      post "/api/v1/beacons", headers: headers, as: :json, params: params.merge(fleetIds: [@fleet.id])
      assert_response :bad_request
    end
  end

  test "a helper gets the exact position, is listed, and can step back" do
    beacon = create(:beacon, user: @caller, to: [@fleet], position: POSITION)

    2.times do
      post "/api/v1/beacons/#{beacon.id}/response", headers: headers
      assert_response :ok
    end
    assert_equal POSITION[:pos], response.parsed_body.dig("position", "pos")
    assert_equal [@user.id], board(@caller)["own"]["helpers"].pluck("id")

    delete "/api/v1/beacons/#{beacon.id}/response", headers: headers
    assert_response :ok
    assert_empty board(@caller)["own"]["helpers"]
    assert_nil board["beacons"].sole["position"]

    post "/api/v1/beacons/#{beacon.id}/response", headers: headers
    assert_response :ok
    again = response.parsed_body
    assert again["helping"]
    assert_equal [POSITION[:pos], [@user.id]], [again.dig("position", "pos"), again["helpers"].pluck("id")]
  end

  test "GET leaves out a deleted fleet and what was sent to it" do
    create(:beacon, user: @caller, to: [@fleet])
    @fleet.update_columns(discarded_at: Time.current)

    assert_empty board["beacons"]
    assert_empty board["fleets"]

    post "/api/v1/beacons", headers: headers, as: :json, params: {kind: "medical", fleetIds: [@fleet.id]}
    assert_response :bad_request
  end

  test "a full beacon takes nobody else" do
    beacon = create(:beacon, user: @caller, to: [@fleet])
    beacon.respond(create(:user))

    post "/api/v1/beacons/#{beacon.id}/response", headers: headers

    assert_response :conflict
    assert_equal "beacon_full", response.parsed_body["code"]
  end

  test "a helper who was sent away cannot come back, and the place is free again" do
    beacon = create(:beacon, user: @caller, to: [@fleet])
    beacon.respond(@user)

    delete "/api/v1/beacons/#{beacon.id}/helpers/#{@user.id}", headers: headers(@caller)
    assert_response :ok
    assert board["beacons"].sole["declined"]

    post "/api/v1/beacons/#{beacon.id}/response", headers: headers
    assert_response :conflict
    assert_equal "beacon_declined", response.parsed_body["code"]
    assert_nil beacon.reload.respond(create(:user))
  end

  test "a beacon the user may not see cannot be answered, nor their own" do
    hidden = create(:beacon, to: [create(:fleet)])
    own = create(:beacon, user: @user, to: [@fleet])

    [hidden, own].each do |beacon|
      post "/api/v1/beacons/#{beacon.id}/response", headers: headers
      assert_response :not_found
    end
  end

  test "only the caller closes a beacon or sends helpers away" do
    beacon = create(:beacon, user: @caller, to: [@fleet])
    helper = create(:user)
    beacon.respond(helper)

    put "/api/v1/beacons/#{beacon.id}/close", params: {outcome: "done"}, headers: headers, as: :json
    assert_response :not_found
    delete "/api/v1/beacons/#{beacon.id}/helpers/#{helper.id}", headers: headers
    assert_response :not_found
    assert beacon.reload.helper?(helper)

    put "/api/v1/beacons/#{beacon.id}/close", params: {outcome: "exploded"}, headers: headers(@caller), as: :json
    assert_response :bad_request
    assert beacon.reload.active?

    put "/api/v1/beacons/#{beacon.id}/close", params: {outcome: "done"}, headers: headers(@caller), as: :json
    assert_response :ok
    assert_equal "done", beacon.reload.outcome
    assert_empty board["beacons"]
  end

  test "every action needs the game:beacons scope and a user" do
    beacon = create(:beacon, user: @caller, to: [@fleet])
    other = headers(scopes: "public hangar fleet fleet:read fleet:write game:write game:live game:enemies")

    [[other, :forbidden], [{}, :unauthorized]].each do |headers, status|
      get("/api/v1/beacons", headers:)
      assert_response status
      post("/api/v1/beacons", params: {kind: "medical"}, headers:, as: :json)
      assert_response status
      put("/api/v1/beacons/#{beacon.id}/close", params: {outcome: "done"}, headers:, as: :json)
      assert_response status
      post("/api/v1/beacons/#{beacon.id}/response", headers:)
      assert_response status
      delete("/api/v1/beacons/#{beacon.id}/response", headers:)
      assert_response status
      delete("/api/v1/beacons/#{beacon.id}/helpers/#{@user.id}", headers:)
      assert_response status
    end
  end

  test "GET works from a browser session" do
    sign_in @user

    get "/api/v1/beacons"

    assert_response :ok
  end
end
