# frozen_string_literal: true

require "openapi_helper"

class Api::V1::EnemiesTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["game:enemies"]},
    {OpenId: ["game:enemies"]}
  ].freeze

  api_path "/enemies" do
    get("The user's own kill-on-sight list") do
      operationId "enemies"
      tags "Enemies"
      produces "application/json"
      security SECURITY

      response(200, "successful") { schema ::V1::Schemas::Enemies::EnemiesList }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  api_path "/enemies/{name}" do
    parameter name: "name", in: :path, schema: {type: :string}, required: true,
      description: "The player's RSI handle, in any case"

    put("Put a player on the kill-on-sight list, or change the note") do
      operationId "updateEnemy"
      tags "Enemies"
      consumes "application/json"
      produces "application/json"
      security SECURITY

      request_body required: true, schema: ::V1::Schemas::Inputs::EnemyInput

      response(200, "successful") { schema ::V1::Schemas::Enemies::Enemy }
      response(400, "validation error") { schema ::Shared::V1::Schemas::ValidationError }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end

    delete("Take a player off the kill-on-sight list") do
      operationId "destroyEnemy"
      tags "Enemies"
      produces "application/json"
      security SECURITY

      response(200, "successful, also if the player was not on it") { schema ::V1::Schemas::SuccessResponse }
      response(401, "unauthorized") { schema ::Shared::V1::Schemas::StandardError }
      response(403, "insufficient scope") { schema ::Shared::V1::Schemas::StandardError }
    end
  end

  setup do
    @user = create(:user)
  end

  def headers(scopes: "game:enemies")
    oauth_headers_for(@user, scopes:)
  end

  test "GET lists only the user's own entries, newest first" do
    create(:enemy, user: @user, name: "Older", added_at: 2.days.ago)
    create(:enemy, user: @user, name: "Newer", added_at: 1.day.ago)
    create(:enemy, name: "Somebody_Elses")

    assert_api_response :get, 200, headers: headers, path_params: {}
    assert_equal %w[Newer Older], parsed_body.pluck("name")
  end

  test "GET works from a browser session" do
    sign_in @user

    get "/api/v1/enemies"

    assert_response :ok
  end

  test "every action needs the game:enemies scope and a user" do
    create(:enemy, user: @user, name: "Some_Pilot")
    other = headers(scopes: "public hangar hangar:read hangar:write game:write game:live")

    [[other, :forbidden], [{}, :unauthorized]].each do |headers, status|
      get("/api/v1/enemies", headers:)
      assert_response status
      put("/api/v1/enemies/Some_Pilot", params: {note: "x"}, headers:, as: :json)
      assert_response status
      delete("/api/v1/enemies/Some_Pilot", headers:)
      assert_response status
    end
    assert_equal "", @user.enemies.sole.note
  end

  test "PUT adds a player with the time the client added them" do
    added_at = 3.days.ago.change(usec: 0)
    put "/api/v1/enemies/Some_Pilot", params: {note: " camps the station ", addedAt: added_at.iso8601}, headers: headers, as: :json

    assert_response :ok
    assert_equal({"name" => "Some_Pilot", "note" => "camps the station", "addedAt" => added_at.utc.iso8601}, response.parsed_body)
  end

  test "PUT does not take a time in the future" do
    put "/api/v1/enemies/Some_Pilot", params: {addedAt: 1.year.from_now.iso8601}, headers: headers, as: :json

    assert_response :ok
    assert_operator @user.enemies.sole.added_at, :<=, Time.current
  end

  test "PUT again changes the note, and keeps it when none is sent" do
    enemy = create(:enemy, user: @user, name: "Some_Pilot", note: "pirate", added_at: 1.day.ago)

    put "/api/v1/enemies/some_pilot", params: {addedAt: Time.current.iso8601}, headers: headers, as: :json
    assert_equal "pirate", response.parsed_body["note"]
    assert_equal "Some_Pilot", response.parsed_body["name"]
    assert_equal enemy.added_at.to_i, enemy.reload.added_at.to_i

    put "/api/v1/enemies/some_pilot", params: {note: ""}, headers: headers, as: :json
    assert_equal "", enemy.reload.note
    assert_equal 1, @user.enemies.count
  end

  test "PUT refuses what is no player name" do
    put "/api/v1/enemies/two%20words", params: {}, headers: headers, as: :json

    assert_response :bad_request
    assert_empty @user.enemies
  end

  test "PUT and DELETE leave another user's entry alone" do
    theirs = create(:enemy, name: "Some_Pilot", note: "theirs")

    put "/api/v1/enemies/Some_Pilot", params: {note: "mine"}, headers: headers, as: :json
    delete "/api/v1/enemies/Some_Pilot", headers: headers

    assert_response :ok
    assert_equal "theirs", theirs.reload.note
    assert_empty @user.enemies
  end

  test "DELETE can be repeated" do
    create(:enemy, user: @user, name: "Some_Pilot")

    2.times do
      delete "/api/v1/enemies/SOME_PILOT", headers: headers
      assert_response :ok
    end
    assert_empty @user.enemies
  end
end
