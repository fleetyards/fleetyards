# frozen_string_literal: true

require "openapi_helper"

class Api::V1::FleetHandbookPagesTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  COLLECTION_PATH = "/fleets/{fleetSlug}/handbook"
  MEMBER_PATH = "/fleets/{fleetSlug}/handbook/{id}"
  MOVE_PATH = "/fleets/{fleetSlug}/handbook/{id}/move"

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

    get("Fleet Handbook Pages") do
      operationId "fleetHandbookPages"
      tags "FleetHandbook"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful - the pages the reader's rank opens, in the fleet's order") do
        schema ::V1::Schemas::Fleets::Handbook::FleetHandbookPagesList
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    post("Create Fleet Handbook Page") do
      operationId "createFleetHandbookPage"
      tags "FleetHandbook"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetHandbookPageInput

      response(201, "successful") do
        schema ::V1::Schemas::Fleets::Handbook::FleetHandbookPage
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
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    get("Fleet Handbook Page") do
      operationId "fleetHandbookPage"
      tags "FleetHandbook"
      produces "application/json"
      security SECURITY_READ

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Handbook::FleetHandbookPage
      end

      response(404, "not found - also for a page the reader's rank does not open") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    put("Update Fleet Handbook Page") do
      operationId "updateFleetHandbookPage"
      tags "FleetHandbook"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetHandbookPageInput

      response(200, "successful") do
        schema ::V1::Schemas::Fleets::Handbook::FleetHandbookPage
      end

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end

    delete("Delete Fleet Handbook Page") do
      operationId "destroyFleetHandbookPage"
      tags "FleetHandbook"
      produces "application/json"
      security SECURITY_WRITE

      response(204, "successful")

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  api_path MOVE_PATH do
    parameter name: "fleetSlug", in: :path, schema: {type: :string}, description: "Fleet slug"
    parameter name: "id", in: :path, schema: {type: :string, format: :uuid}

    put("Move Fleet Handbook Page") do
      operationId "moveFleetHandbookPage"
      tags "FleetHandbook"
      consumes "application/json"
      produces "application/json"
      security SECURITY_WRITE

      request_body required: true, schema: ::V1::Schemas::Inputs::FleetHandbookPageMoveInput

      response(204, "successful")

      response(400, "bad request") do
        schema ::Shared::V1::Schemas::ValidationError
      end

      response(403, "forbidden") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    Flipper.enable("fleet_handbook")
    @admin = create(:user)
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], officers: [@officer], members: [@member])
    @track = create(:fleet_award_track, fleet: @fleet)
    @recruit = create(:fleet_award, kind: "rank", fleet: @fleet, fleet_award_track: @track, name: "Recruit")
    @specialist = create(:fleet_award, kind: "rank", fleet: @fleet, fleet_award_track: @track, name: "Specialist")
    FleetMembershipAward.grant!(membership: @fleet.fleet_memberships.find_by(user: @member), award: @recruit, awarded_by: @admin)
  end

  teardown do
    Flipper.disable("fleet_handbook")
  end

  test "GET handbook leaves out pages above the reader's rank" do
    create(:fleet_handbook_page, fleet: @fleet, title: "Code of conduct")
    create(:fleet_handbook_page, fleet: @fleet, title: "Recruit test answers", min_fleet_award: @specialist)

    sign_in @member

    assert_api_response :get, 200, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug} do
      assert_equal ["Code of conduct"], parsed_body["items"].map { |item| item["title"] }
    end
  end

  test "GET handbook shows a manager every page with its restriction" do
    create(:fleet_handbook_page, fleet: @fleet, title: "Code of conduct")
    create(:fleet_handbook_page, fleet: @fleet, title: "Recruit test answers", min_fleet_award: @specialist)

    sign_in @officer

    assert_api_response :get, 200, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug} do
      items = parsed_body["items"]

      assert_equal ["Code of conduct", "Recruit test answers"], items.map { |item| item["title"] }
      assert_equal "Specialist", items.last.dig("minFleetAward", "name")
      assert_equal @track.name, items.last.dig("minFleetAward", "trackName")
    end
  end

  test "GET handbook is refused while the feature is off" do
    Flipper.disable("fleet_handbook")
    sign_in @member

    assert_api_response :get, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug}
  end

  test "GET handbook is refused outside the fleet" do
    sign_in create(:user)

    get "/api/v1/fleets/#{@fleet.slug}/handbook", as: :json

    assert_includes [403, 404], response.status
  end

  test "GET page returns the body to a reader of high enough rank" do
    page = create(:fleet_handbook_page, fleet: @fleet, body: "# Welcome", min_fleet_award: @recruit)

    sign_in @member

    assert_api_response :get, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id} do
      assert_equal "# Welcome", parsed_body["body"]
    end
  end

  test "GET page answers as not found below its rank" do
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)

    sign_in @member

    assert_api_response :get, 404, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id}
  end

  test "GET page restricted to officers is hidden from members" do
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_role: @fleet.fleet_roles.ranked.second)

    sign_in @member
    get "/api/v1/fleets/#{@fleet.slug}/handbook/#{page.id}", as: :json
    assert_response :not_found

    sign_in @officer
    get "/api/v1/fleets/#{@fleet.slug}/handbook/#{page.id}", as: :json
    assert_response :success
  end

  test "POST handbook lets an officer write a restricted page" do
    sign_in @officer

    assert_api_response :post, 201, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {title: "Recruit test answers", body: "1. B", minFleetAwardId: @specialist.id} do
      assert_equal @specialist.id, parsed_body.dig("minFleetAward", "id")
      assert_nil parsed_body["minFleetRole"]
      assert_equal @officer.username, parsed_body.dig("author", "username")
    end
  end

  test "POST handbook refuses a page without a title" do
    sign_in @officer

    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {title: ""}
  end

  test "POST handbook refuses a restriction that does not exist" do
    sign_in @officer

    assert_api_response :post, 400, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {title: "Gone", minFleetAwardId: SecureRandom.uuid}
  end

  test "POST handbook refuses a plain member" do
    sign_in @member

    assert_api_response :post, 403, api_path: COLLECTION_PATH, path_params: {fleetSlug: @fleet.slug},
      body: {title: "Mine"}
  end

  test "PUT page moves its restriction from a step to a role" do
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)
    role = @fleet.fleet_roles.ranked.second

    sign_in @officer

    assert_api_response :put, 200, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id},
      body: {minFleetAwardId: nil, minFleetRoleId: role.id} do
      assert_nil parsed_body["minFleetAward"]
      assert_equal role.name, parsed_body.dig("minFleetRole", "name")
    end
  end

  test "PUT page refuses a plain member" do
    page = create(:fleet_handbook_page, fleet: @fleet)

    sign_in @member

    assert_api_response :put, 403, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id},
      body: {title: "Mine now"}
  end

  test "DELETE page removes it" do
    page = create(:fleet_handbook_page, fleet: @fleet)

    sign_in @officer

    assert_api_response :delete, 204, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id}

    refute FleetHandbookPage.exists?(page.id)
  end

  test "DELETE page refuses a plain member" do
    page = create(:fleet_handbook_page, fleet: @fleet)

    sign_in @member

    assert_api_response :delete, 403, api_path: MEMBER_PATH, path_params: {fleetSlug: @fleet.slug, id: page.id}
  end

  test "PUT move reorders the pages" do
    first = create(:fleet_handbook_page, fleet: @fleet)
    second = create(:fleet_handbook_page, fleet: @fleet)

    sign_in @officer

    assert_api_response :put, 204, api_path: MOVE_PATH, path_params: {fleetSlug: @fleet.slug, id: second.id},
      body: {position: 0}

    assert_equal [second, first], @fleet.fleet_handbook_pages.reload.to_a
  end

  test "PUT move says so when the page cannot be saved" do
    create(:fleet_handbook_page, fleet: @fleet)
    broken = create(:fleet_handbook_page, fleet: @fleet)
    broken.update_column(:title, "x" * (FleetHandbookPage::TITLE_LIMIT + 1))

    sign_in @officer

    put "/api/v1/fleets/#{@fleet.slug}/handbook/#{broken.id}/move", params: {position: 0}, as: :json

    assert_response :bad_request
  end
end
