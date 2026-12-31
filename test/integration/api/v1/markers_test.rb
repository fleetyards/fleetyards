# frozen_string_literal: true

require "openapi_helper"

class Api::V1::MarkersTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["game:markers"]},
    {OpenId: ["game:markers"]}
  ].freeze

  api_path "/markers" do
    get("The user's in-game markers, and those their squad shares") do
      operationId "markers"
      tags "Markers"
      produces "application/json"
      security SECURITY

      response(200, "successful") { schema ::V1::Schemas::Markers::MarkerBoard }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/markers/{id}" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true,
      description: "Picked by the client that saved the marker"

    put("Save a marker, or change it") do
      operationId "updateMarker"
      tags "Markers"
      consumes "application/json"
      produces "application/json"
      security SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::MarkerInput

      response(200, "successful") { schema ::V1::Schemas::Markers::Marker }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end

    delete("Remove a marker") do
      operationId "destroyMarker"
      tags "Markers"
      produces "application/json"
      security SECURITY

      response(200, "successful, also if there was none") { schema ::V1::Schemas::SuccessResponse }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/markers/{id}/squad" do
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}, required: true

    put("Share a marker with the squad the user is in") do
      operationId "shareMarker"
      tags "Markers"
      produces "application/json"
      security SECURITY

      response(200, "successful") { schema ::V1::Schemas::Markers::Marker }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
      response(404, "not found") { schema ::Shared::V1::Schemas::StandardError }
      response(409, "not in a squad, or too many shared") { schema ::Shared::V1::Schemas::StandardError }
    end

    delete("Stop sharing a marker") do
      operationId "unshareMarker"
      tags "Markers"
      produces "application/json"
      security SECURITY

      response(200, "successful, also if it was not shared") { schema ::V1::Schemas::SuccessResponse }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  setup do
    Squad.reset!
    @user = create(:user)
    @id = SecureRandom.uuid
  end

  teardown { Squad.reset! }

  POSITION = {system: "nyx", body: "Nyx1", at: "2026-12-30T12:00:00.123Z", gameTime: 32_244_422_057_991, pos: [6469339219.5, -3794425469.25, 1000012.345]}.freeze
  BODY = {name: "Loot cave", note: "two boxes", kind: "cave", near: "Levski · Nyx I", ship: nil, received: false, position: POSITION}.freeze

  def headers(user = @user, scopes: "game:markers")
    oauth_headers_for(user, scopes:)
  end

  def put_marker(id = @id, body = {})
    put "/api/v1/markers/#{id}", params: BODY.merge(body), headers: headers, as: :json
  end

  test "GET lists the user's own markers and what their squad shares" do
    mate, stranger = create_list(:user, 2)
    squad = Squad.create!(@user)
    Squad.join(squad.code, mate)
    mine = create(:marker, user: @user, ship: "ANVL_Carrack")
    theirs = create(:marker, user: mate, ship: "ANVL_Carrack", received: true)
    theirs.share
    create(:marker, user: mate, name: "Private")
    create(:marker, user: stranger)

    assert_api_response :get, 200, headers: headers, path_params: {}
    assert_equal [mine.id], parsed_body["markers"].pluck("id")
    assert_equal "ANVL_Carrack", parsed_body.dig("markers", 0, "ship")
    assert_equal [theirs.id], parsed_body["squad"].pluck("id")
    assert_equal mate.username, parsed_body.dig("squad", 0, "user", "username")
    assert_equal [nil, false], parsed_body["squad"][0].values_at("ship", "received")

    Squad.leave(@user)
    get("/api/v1/markers", headers:)
    assert_empty response.parsed_body["squad"]
  end

  test "GET works from a browser session, and names the way to the place" do
    system = create(:location, sc_key: "NyxSolarSystem", name: "Nyx", kind: "system")
    planet = create(:location, sc_key: "Nyx1", name: "Nyx I", kind: "planet", parent: system)
    create(:marker, user: @user)
    sign_in @user

    get "/api/v1/markers"

    assert_response :ok
    marker = response.parsed_body["markers"].sole
    assert_equal planet.id, marker.dig("location", "id")
    assert_equal [planet.id, system.id], marker["path"]
  end

  test "every action needs the game:markers scope and a user" do
    marker = create(:marker, user: @user)
    other = headers(scopes: "public hangar hangar:read hangar:write game:write game:live game:beacons")

    [[other, :forbidden], [{}, :unauthorized]].each do |headers, status|
      path = "/api/v1/markers/#{marker.id}"
      get("/api/v1/markers", headers:)
      assert_response status
      put(path, params: BODY, headers:, as: :json)
      assert_response status
      delete(path, headers:)
      assert_response status
      put("#{path}/squad", headers:)
      assert_response status
      delete("#{path}/squad", headers:)
      assert_response status
    end
    assert_equal "", marker.reload.note
  end

  test "PUT keeps everything the client sent, and can be repeated" do
    2.times do
      put_marker
      assert_response :ok
    end

    marker = @user.markers.sole
    assert_equal @id, marker.id
    assert_equal BODY.except(:position).stringify_keys, response.parsed_body.slice(*BODY.except(:position).keys.map(&:to_s))
    assert_equal POSITION.stringify_keys, response.parsed_body["position"]
    assert_not response.parsed_body["squad"]
  end

  test "PUT again changes the marker, and leaves it shared" do
    Squad.create!(@user)
    put_marker
    put("/api/v1/markers/#{@id}/squad", headers:)
    put_marker(@id, note: "empty by now")

    assert_response :ok
    assert_equal ["empty by now", true], response.parsed_body.values_at("note", "squad")
  end

  test "PUT refuses what is no marker" do
    [{name: " "}, {kind: "nonsense"}, {note: "x" * 201}, {ship: "a b"}, {position: nil},
      {position: POSITION.merge(system: "terra")}, {position: POSITION.merge(pos: [1, 2])}].each do |change|
      put_marker(@id, change)
      assert_response :bad_request, change.inspect
    end
    put_marker("not-a-uuid")
    assert_response :not_found
    assert_empty @user.markers
  end

  test "another user's marker is out of reach, also when it is shared" do
    mate = create(:user)
    Squad.join(Squad.create!(@user).code, mate)
    theirs = create(:marker, user: mate, note: "theirs")
    theirs.share

    put_marker(theirs.id)
    assert_response :bad_request
    delete("/api/v1/markers/#{theirs.id}", headers:)
    assert_response :ok
    delete("/api/v1/markers/#{theirs.id}/squad", headers:)
    assert_response :ok
    put("/api/v1/markers/#{theirs.id}/squad", headers:)
    assert_response :not_found
    assert_equal ["theirs", true], [theirs.reload.note, theirs.squad_code.present?]
  end

  test "sharing needs a squad" do
    create(:marker, user: @user, id: @id)

    put("/api/v1/markers/#{@id}/squad", headers:)
    assert_response :conflict
    assert_equal "marker_no_squad", response.parsed_body["code"]

    Squad.create!(@user)
    put("/api/v1/markers/#{@id}/squad", headers:)
    assert_response :ok
    assert response.parsed_body["squad"]

    delete("/api/v1/markers/#{@id}/squad", headers:)
    assert_response :ok
    assert_nil @user.markers.sole.squad_code
  end

  test "DELETE can be repeated" do
    create(:marker, user: @user, id: @id)

    2.times do
      delete("/api/v1/markers/#{@id}", headers:)
      assert_response :ok
    end
    assert_empty @user.markers
  end
end
