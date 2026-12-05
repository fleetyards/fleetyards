# frozen_string_literal: true

require "openapi_helper"

class Api::V1::LocationsPeopleAnywhereTest < ActionDispatch::IntegrationTest
  include OpenapiRuby::Adapters::Minitest::DSL

  openapi_schema :"v1/schema"

  api_path "/locations/people" do
    get("People anywhere") do
      operationId "locationPeopleAnywhere"
      description "The reader's friends and fleet mates with a place set, wherever it is. A token lists fleet mates only with the fleet or fleet:read scope"
      tags "Locations"
      produces "application/json"

      parameter name: "limit", in: :query, required: false, schema: {type: :integer, minimum: 1, maximum: 200},
        description: "How many to list, online first, then by name. Defaults to 50; totalCount says how many there are in all"
      parameter name: "fleetSlug", in: :query, required: false, schema: {type: :string},
        description: "Only that fleet's members, where the reader may read its roster"

      security [
        {SessionCookie: []},
        {Oauth2: ["public"]},
        {OpenId: ["public"]}
      ]

      response(200, "successful") do
        schema ::V1::Schemas::LocationPeople
      end

      response(401, "unauthorized") do
        schema ::Shared::V1::Schemas::StandardError
      end

      response(404, "not found") do
        schema ::Shared::V1::Schemas::StandardError
      end
    end
  end

  setup do
    @stanton = create(:location, name: "Stanton System", kind: "system")
    @hurston = create(:location, name: "Hurston", kind: "planet", parent: @stanton, system: @stanton)
    @lorville = create(:location, name: "Lorville", kind: "city", parent: @hurston, system: @stanton)
    @pyro = create(:location, name: "Pyro System", kind: "system")
    @ruin = create(:location, name: "Ruin Station", kind: "station", parent: @pyro, system: @pyro)

    @reader = create(:user, username: "reader")
    @fleet = create(:fleet, name: "Ninetails Hunters")
    create(:fleet_membership, :accepted, fleet: @fleet, user: @reader)
  end

  test "GET /locations/people lists friends and fleet mates in every system, each with the places it lies in" do
    friend = create(:user, username: "alpha", current_location: @lorville)
    create(:friendship, :accepted, requester: @reader, addressee: friend)
    mate = create(:user, username: "bravo", current_location: @ruin)
    create(:fleet_membership, :accepted, fleet: @fleet, user: mate)
    unset = create(:user, username: "charlie")
    create(:friendship, :accepted, requester: @reader, addressee: unset)
    @reader.update!(current_location: @hurston)

    sign_in @reader

    assert_api_response :get, 200 do
      people = parsed_body["people"]

      assert_equal %w[reader alpha bravo], people.pluck("username")
      assert_equal [@hurston.id, @stanton.id], people[0]["path"]
      assert_equal [@lorville.id, @hurston.id, @stanton.id], people[1]["path"]
      assert_equal [@ruin.id, @pyro.id], people[2]["path"]
    end
  end

  test "GET /locations/people with a fleet lists that fleet's members alone" do
    friend = create(:user, username: "alpha", current_location: @lorville)
    create(:friendship, :accepted, requester: @reader, addressee: friend)
    mate = create(:user, username: "bravo", current_location: @ruin)
    create(:fleet_membership, :accepted, fleet: @fleet, user: mate)
    other_fleet = create(:fleet)
    create(:fleet_membership, :accepted, fleet: other_fleet, user: @reader)
    other_mate = create(:user, username: "delta", current_location: @ruin)
    create(:fleet_membership, :accepted, fleet: other_fleet, user: other_mate)
    @reader.update!(current_location: @hurston)

    sign_in @reader

    assert_api_response :get, 200, params: {fleetSlug: @fleet.slug} do
      assert_equal %w[reader bravo], parsed_body["people"].pluck("username")
      assert_equal 2, parsed_body["totalCount"]
    end
  end

  test "GET /locations/people with a fleet whose roster the reader may not read lists nobody" do
    stranger_fleet = create(:fleet)
    stranger = create(:user, current_location: @ruin)
    create(:fleet_membership, :accepted, fleet: stranger_fleet, user: stranger)

    sign_in @reader

    assert_api_response :get, 200, params: {fleetSlug: stranger_fleet.slug} do
      assert_empty parsed_body["people"]
    end
  end

  test "GET /locations/people answers 404 for an unknown fleet" do
    sign_in @reader

    assert_api_response :get, 404, params: {fleetSlug: "nobody"}
  end

  test "GET /locations/people answers 401 to an anonymous reader" do
    assert_api_response :get, 401
  end
end
