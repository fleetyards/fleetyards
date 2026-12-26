# frozen_string_literal: true

require "openapi_helper"

class Api::V1::SquadsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL
  include ActionCable::TestHelper

  openapi_schema :"v1/schema"

  SECURITY = [
    {SessionCookie: []},
    {Oauth2: ["game:live"]},
    {OpenId: ["game:live"]}
  ].freeze

  api_path "/squads" do
    post("Create a squad") do
      operationId "createSquad"
      tags "Squads"
      produces "application/json"
      security SECURITY

      response(201, "created") do
        schema ::V1::Schemas::Squads::Squad
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "insufficient scope") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/squads/current" do
    get("The squad the user is in") do
      operationId "currentSquad"
      tags "Squads"
      produces "application/json"
      security SECURITY

      response(200, "successful") do
        schema ::V1::Schemas::Squads::Squad
      end

      response(204, "not in a squad")

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/squads/{code}" do
    get("A squad the user is in, with every member's latest status") do
      operationId "squad"
      tags "Squads"
      produces "application/json"
      security SECURITY

      parameter name: :code, in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::Squads::Squad
      end

      response(404, "not found, or not a member") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/squads/{code}/members" do
    post("Join a squad by its code") do
      operationId "joinSquad"
      tags "Squads"
      produces "application/json"
      security SECURITY

      parameter name: :code, in: :path, schema: {type: :string}, required: true

      response(200, "successful") do
        schema ::V1::Schemas::Squads::Squad
      end

      response(404, "unknown or expired code") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path "/squads/{code}/members/me" do
    delete("Leave a squad") do
      operationId "leaveSquad"
      tags "Squads"
      security SECURITY

      parameter name: :code, in: :path, schema: {type: :string}, required: true

      response(204, "successful")
    end
  end

  setup do
    Squad.reset!
    @user = create(:user)
    @other = create(:user)
  end

  teardown do
    Squad.reset!
  end

  def headers(user = @user, scopes: "game:live")
    oauth_headers_for(user, scopes:)
  end

  test "POST creates a squad with the creator as its first member" do
    assert_api_response :post, 201, headers: headers do
      assert_match Squad::CODE_FORMAT, parsed_body["code"]
      assert_equal @user.id, parsed_body["createdById"]
      assert_equal [@user.id], parsed_body["members"].map { it["user"]["id"] }
      assert_nil parsed_body["members"].first["status"]
      assert_predicate parsed_body["expiresAt"], :present?
    end
  end

  test "POST works from a browser session" do
    sign_in @user

    assert_api_response :post, 201
  end

  test "POST needs the game:live scope" do
    assert_api_response :post, 403, headers: headers(scopes: "game:write")
  end

  test "POST needs a user" do
    assert_api_response :post, 401
  end

  test "creating a second squad leaves the first" do
    first = Squad.create!(@user)

    assert_api_response :post, 201, headers: headers

    assert_not first.member?(@user.id)
    assert_not first.exists?
  end

  test "POST join adds the user and announces them" do
    squad = Squad.create!(@other)

    assert_broadcasts(squad.stream, 1) do
      assert_api_response :post, 200, params: {code: squad.code.downcase}, headers: headers do
        assert_equal squad.code, parsed_body["code"]
        assert_equal [@other.id, @user.id].sort, parsed_body["members"].map { it["user"]["id"] }.sort
      end
    end
    assert squad.member?(@user.id)
  end

  test "joining another squad leaves the previous one" do
    previous = Squad.create!(@user)
    create(:user).then { Squad.join(previous.code, it) }
    other = Squad.create!(@other)

    assert_api_response :post, 200, params: {code: other.code}, headers: headers

    assert_not previous.member?(@user.id)
    assert previous.member?(Squad.find(previous.code).member_ids.first)
    assert_equal other.code, Squad.current_code(@user.id)
  end

  test "a wrong code and an expired one get the same 404" do
    expired = Squad.create!(@other)
    Squad.redis.del(expired.squad_key)

    assert_api_response :post, 404, params: {code: "ZZZZZZ"}, headers: headers
    wrong = parsed_body

    assert_api_response :post, 404, params: {code: expired.code}, headers: headers
    assert_equal wrong, parsed_body
  end

  test "there is no member cap" do
    squad = Squad.create!(@other)
    20.times { Squad.join(squad.code, create(:user)) }

    assert_api_response :post, 200, params: {code: squad.code}, headers: headers do
      assert_equal 22, parsed_body["members"].size
    end
  end

  test "GET shows members with their latest status" do
    squad = Squad.create!(@user)
    Squad.join(squad.code, @other)
    status = SquadStatus.sanitize({"condition" => "downed", "health" => {"current" => 8, "max" => 100}})
    squad.publish_status(@other.id, Squad.user_payload(@other), status)

    assert_api_response :get, 200, params: {code: squad.code}, headers: headers do
      member = parsed_body["members"].find { it["user"]["id"] == @other.id }
      assert_equal "downed", member["status"]["condition"]
      assert_equal 8, member["status"]["health"]["current"]
      assert_predicate member["at"], :present?
    end
  end

  test "GET current finds the squad the user is in" do
    squad = Squad.create!(@other)
    Squad.join(squad.code, @user)

    assert_api_response :get, 200, headers: headers do
      assert_equal squad.code, parsed_body["code"]
    end
  end

  test "GET current answers 204 outside any squad" do
    assert_api_response :get, 204, headers: headers
  end

  test "GET current answers 204 once the squad has gone" do
    squad = Squad.create!(@user)
    Squad.redis.del(squad.squad_key)

    assert_api_response :get, 204, headers: headers
  end

  test "GET current works from a browser session" do
    sign_in @user
    Squad.create!(@user)

    assert_api_response :get, 200
  end

  test "GET current needs a user" do
    assert_api_response :get, 401
  end

  test "GET is refused to someone outside the squad as if it did not exist" do
    squad = Squad.create!(@other)

    assert_api_response :get, 404, params: {code: squad.code}, headers: headers
  end

  test "DELETE leaves, removes the status and announces it" do
    squad = Squad.create!(@user)
    Squad.join(squad.code, @other)
    squad.publish_status(@user.id, Squad.user_payload(@user), SquadStatus.sanitize({"condition" => "ok"}))

    assert_broadcasts(squad.stream, 1) do
      assert_api_response :delete, 204, params: {code: squad.code}, headers: headers
    end

    assert_not squad.member?(@user.id)
    assert_not_includes squad.statuses.keys, @user.id
    assert_nil Squad.current_code(@user.id)
  end

  test "the last member leaving deletes the squad" do
    squad = Squad.create!(@user)

    assert_api_response :delete, 204, params: {code: squad.code}, headers: headers

    assert_nil Squad.find(squad.code)
  end

  test "a session does not stand in for a bearer token's missing scope" do
    sign_in @user

    assert_api_response :post, 403, headers: headers(scopes: "public")
  end

  test "joining a squad that vanished after the lookup adds nobody" do
    squad = Squad.create!(@other)
    Squad.leave(@other)

    assert_not squad.add(@user)
    assert_empty squad.member_ids
    assert_nil Squad.current_code(@user.id)
  end
end
