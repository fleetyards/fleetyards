# frozen_string_literal: true

require "openapi_helper"

class Api::V1::HangarGameStateTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/hangar/game-state" do
    get("The wallet and tracked contract synced from the game") do
      operationId "hangarGameState"
      tags "Hangar"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["game:wallet", "game:contract"]},
        {OpenId: ["game:wallet", "game:contract"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Hangar::GameState
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @user = create(:user)
    create(:user_game_state, user: @user, uec_balance: 42_000, contract: {"title" => "Deliver cargo", "objectives_total" => 3}, contract_at: 1.hour.ago)
  end

  test "GET shows the owner both" do
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal 42_000, parsed_body["uecBalance"]
      assert_equal "Deliver cargo", parsed_body.dig("contract", "title")
      assert_equal 3, parsed_body.dig("contract", "objectivesTotal")
    end
  end

  test "GET answers with nothing for a user who never synced" do
    sign_in create(:user)

    assert_api_response :get, 200 do
      assert_nil parsed_body["uecBalance"]
      assert_nil parsed_body["contract"]
    end
  end

  test "GET shows an OAuth client only what its scopes cover" do
    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: "game:contract") do
      assert_nil parsed_body["uecBalance"]
      assert_equal "Deliver cargo", parsed_body.dig("contract", "title")
    end
  end

  test "GET is refused to a client with hangar access alone" do
    assert_api_response :get, 403, headers: oauth_headers_for(@user, scopes: "hangar hangar:read")
  end

  test "GET needs a user" do
    assert_api_response :get, 401
  end
end
