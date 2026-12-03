# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetMembershipAwardsTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/members/{username}/awards"
  MEMBER_PATH = "/fleets/{fleetSlug}/members/{username}/awards/{id}"

  SECURITY_READ = [
    {SessionCookie: []},
    {Oauth2: ["fleet", "fleet:read"]},
    {OpenId: ["fleet", "fleet:read"]}
  ].freeze

  SECURITY_WRITE = [
    {SessionCookie: []},
    {Oauth2: ["fleet", "fleet:write"]},
    {OpenId: ["fleet", "fleet:write"]}
  ].freeze

  api_path COLLECTION_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "username", in: :path, schema: {type: :string}, description: "The member's username"

    get("Fleet Member Awards") do
      operationId "fleetMemberAwards"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - what the member holds, current ones first") do
        schema ::V1::Schemas::Fleets::Awards::FleetMembershipAwardsList
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Award Fleet Member") do
      operationId "awardFleetMember"
      tags "FleetAwards"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetMembershipAwardInput

      response(201, "successful - a qualification is renewed in place and a rank replaces the member's step on its track") do
        schema ::V1::Schemas::Fleets::Awards::FleetMembershipAward
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MEMBER_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "username", in: :path, schema: {type: :string}, description: "The member's username"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    delete("Revoke Fleet Member Award") do
      operationId "revokeFleetMemberAward"
      tags "FleetAwards"
      produces "application/json"
      security SECURITY_WRITE

      response(204, "successful")

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_awards")
    @officer = create(:user)
    @member = create(:user)
    @pilot = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@member, @pilot])
    @membership = @fleet.fleet_memberships.find_by!(user: @pilot)
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  test "GET awards shows a fellow member what the pilot holds, lapsed ones last" do
    helmsman = create(:fleet_award, fleet: @fleet, name: "Helmsman")
    ace = create(:fleet_award, :commendation, fleet: @fleet, name: "Ace")
    create(:fleet_membership_award, fleet_membership: @membership, fleet_award: helmsman, expires_at: 1.day.ago)
    create(:fleet_membership_award, fleet_membership: @membership, fleet_award: ace, note: "Five kills over Daymar")

    sign_in @member
    assert_api_response :get, 200, path_params: {fleetSlug: @fleet.slug, username: @pilot.username} do
      assert_equal %w[Ace Helmsman], parsed_body["items"].map { |item| item.dig("award", "name") }
      assert_equal [false, true], parsed_body["items"].map { |item| item["expired"] }
      assert_equal "Five kills over Daymar", parsed_body["items"].first["note"]
    end
  end

  test "GET awards is refused to somebody outside the fleet" do
    sign_in create(:user)

    get "/api/v1/fleets/#{@fleet.slug}/members/#{@pilot.username}/awards"

    assert_includes [403, 404], response.status
  end

  test "POST awards lets an officer certify a pilot" do
    helmsman = create(:fleet_award, fleet: @fleet, name: "Capital Ship Helmsman")

    sign_in @officer
    assert_api_response :post, 201, path_params: {fleetSlug: @fleet.slug, username: @pilot.username},
      body: {awardId: helmsman.id, expiresAt: 6.months.from_now.iso8601, note: "Passed the Idris checkride"} do
      assert_equal "Capital Ship Helmsman", parsed_body.dig("award", "name")
      assert_equal @officer.username, parsed_body.dig("awardedBy", "username")
      refute parsed_body["expired"]
    end
  end

  test "POST awards promotes a pilot on a track" do
    track = create(:fleet_award_track, fleet: @fleet)
    ensign = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track, name: "Ensign")
    lieutenant = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track, name: "Lieutenant")
    create(:fleet_membership_award, fleet_membership: @membership, fleet_award: ensign)

    sign_in @officer
    assert_api_response :post, 201, path_params: {fleetSlug: @fleet.slug, username: @pilot.username},
      body: {awardId: lieutenant.id}

    assert_equal [lieutenant.id], @membership.fleet_membership_awards.pluck(:fleet_award_id)
  end

  test "POST awards refuses an expiry on a commendation" do
    ace = create(:fleet_award, :commendation, fleet: @fleet)

    sign_in @officer
    assert_api_response :post, 400, path_params: {fleetSlug: @fleet.slug, username: @pilot.username},
      body: {awardId: ace.id, expiresAt: 1.week.from_now.iso8601}
  end

  test "POST awards refuses a plain member" do
    ace = create(:fleet_award, :commendation, fleet: @fleet)

    sign_in @member
    assert_api_response :post, 403, path_params: {fleetSlug: @fleet.slug, username: @pilot.username},
      body: {awardId: ace.id}
  end

  test "DELETE award revokes it" do
    held = create(:fleet_membership_award, fleet_membership: @membership)

    sign_in @officer
    assert_api_response :delete, 204, path_params: {fleetSlug: @fleet.slug, username: @pilot.username, id: held.id}

    refute FleetMembershipAward.exists?(held.id)
  end
end
