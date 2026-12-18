# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetsMyTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/fleets/my" do
    get("Fleets for current User") do
      operationId "myFleets"
      tags "Fleets"
      produces "application/json"

      security [
        {SessionCookie: []},
        {Oauth2: ["fleet", "fleet:read"]},
        {OpenId: ["fleet", "fleet:read"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::FleetsList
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
  end

  test "GET /fleets/my returns the user's admin and member fleets" do
    create(:fleet, admins: [@user])
    create(:fleet, members: [@user])
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal 2, parsed_body.size
    end
  end

  test "GET /fleets/my leaves out a fleet the user only asked to join or was invited to" do
    member_fleet = create(:fleet, members: [@user])
    create(:fleet_membership, :requested, fleet: create(:fleet, members: [create(:user)]), user: @user)
    create(:fleet_membership, :invited, fleet: create(:fleet, members: [create(:user)]), user: @user)
    sign_in @user

    assert_api_response :get, 200 do
      assert_equal [member_fleet.slug], parsed_body.pluck("slug")
    end
  end

  test "GET /fleets/my returns 401 when not signed in" do
    assert_api_response :get, 401
  end

  test "GET /fleets/my with OAuth bearer token" do
    create(:fleet, admins: [@user])

    assert_api_response :get, 200, headers: oauth_headers_for(@user, scopes: ["fleet", "fleet:read"])
  end

  test "GET /fleets/my returns 403 for OAuth token with wrong scope" do
    assert_api_response :get, 403, headers: oauth_headers_for(@user, scopes: ["public"])
  end
end
