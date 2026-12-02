# frozen_string_literal: true

require "openapi_helper"

class Api::V1::PublicFleetsAwardsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/public/fleets/{fleetSlug}/awards" do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"

    get("Public Fleet Awards") do
      operationId "publicFleetAwards"
      tags "FleetAwards"
      produces "application/json"
      security [{}, {SessionCookie: []}, {Oauth2: ["fleet", "fleet:read"]}, {OpenId: ["fleet", "fleet:read"]}]

      response(200, "successful - the awards and how many members hold each, never who") do
        schema ::V1::Schemas::Fleets::Awards::PublicFleetAwardsList
      end

      response(404, "not found - the fleet does not share its awards") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_awards")
    @admin = create(:user)
    @pilot = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@pilot], public_awards: true)
    @helmsman = create(:fleet_award, fleet: @fleet, name: "Capital Ship Helmsman")
    create(:fleet_award, :commendation, fleet: @fleet, name: "Ace")
    create(:fleet_membership_award, fleet_membership: @fleet.fleet_memberships.find_by!(user: @pilot), fleet_award: @helmsman)
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  test "anyone sees what the fleet hands out and how many hold each" do
    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug} do
      counts = parsed_body["items"].to_h { |item| [item["name"], item["holderCount"]] }

      assert_equal({"Capital Ship Helmsman" => 1, "Ace" => 0}, counts)
      refute_includes response.body, @pilot.username
    end
  end

  test "a fleet that keeps its awards to itself answers not found" do
    @fleet.update_columns(public_awards: false)

    assert_api_response :get, 404, path_params: {fleetSlug: @fleet.slug}
  end

  test "its own members still see the list" do
    @fleet.update_columns(public_awards: false)

    sign_in @pilot
    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug}
  end
end
