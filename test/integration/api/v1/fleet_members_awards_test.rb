# frozen_string_literal: true

require "test_helper"

class Api::V1::FleetMembersAwardsTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_awards")
    @officer = create(:user)
    @pilot = create(:user)
    @gunner = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@pilot, @gunner])
    @helmsman = create(:fleet_award, fleet: @fleet, name: "Helmsman")
    @gunnery = create(:fleet_award, fleet: @fleet, name: "Turret Gunner")
    pilot = @fleet.fleet_memberships.find_by!(user: @pilot)
    gunner = @fleet.fleet_memberships.find_by!(user: @gunner)
    create(:fleet_membership_award, fleet_membership: pilot, fleet_award: @helmsman)
    create(:fleet_membership_award, fleet_membership: pilot, fleet_award: @gunnery)
    create(:fleet_membership_award, fleet_membership: gunner, fleet_award: @gunnery)
    create(:fleet_membership_award, fleet_membership: gunner, fleet_award: @helmsman, expires_at: 1.day.ago)
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  def roster(query = {})
    get "/api/v1/fleets/#{@fleet.slug}/members", params: {q: query}
    assert_response :ok
    response.parsed_body["items"].index_by { |item| item["username"] }
  end

  test "each row carries the member's awards by id" do
    sign_in @officer

    rows = roster
    assert_equal [@helmsman.id, @gunnery.id].sort, rows[@pilot.username]["awards"].map { |award| award["awardId"] }.sort
    assert(rows[@gunner.username]["awards"].any? { |award| award["expired"] })
  end

  test "the filter finds members holding every award, ignoring lapsed ones" do
    sign_in @officer

    assert_equal [@pilot.username], roster(withAwards: [@helmsman.id]).keys
    assert_equal [@pilot.username], roster(withAwards: [@helmsman.id, @gunnery.id]).keys
    assert_equal [@gunner.username, @pilot.username].sort, roster(withAwards: [@gunnery.id]).keys.sort
  end

  test "rows leave the awards out while the feature is off" do
    Flipper.disable("fleet_awards")

    sign_in @officer
    refute roster[@pilot.username].key?("awards")
  end
end
