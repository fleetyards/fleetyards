# frozen_string_literal: true

require "test_helper"

class Api::V1::PublicUsersFleetAwardsTest < ActionDispatch::IntegrationTest
  setup do
    Flipper.enable("fleet_awards")
    @admin = create(:user)
    @pilot = create(:user, public_fleet_awards: true)
    @fleet = create(:fleet, admins: [@admin], members: [@pilot], public_awards: true)
    award = create(:fleet_award, fleet: @fleet, name: "Dropship Pilot", symbol: "valkyrie")
    create(:fleet_membership_award, fleet_membership: @fleet.fleet_memberships.find_by!(user: @pilot), fleet_award: award)
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  def profile
    get "/api/v1/public/users/#{@pilot.username}"
    assert_response :ok
    response.parsed_body
  end

  test "the profile shows awards when the fleet and the member both share them" do
    entry = profile["fleetAwards"].sole

    assert_equal @fleet.slug, entry.dig("fleet", "slug")
    assert_equal ["Dropship Pilot"], entry["awards"].map { |held| held.dig("award", "name") }
  end

  test "ranks come first, each track's steps together, then qualifications and commendations" do
    membership = @fleet.fleet_memberships.find_by!(user: @pilot)
    navy = create(:fleet_award_track, fleet: @fleet, name: "Navy")
    marines = create(:fleet_award_track, fleet: @fleet, name: "Marines")
    ranks = [
      create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: navy, name: "Ensign"),
      create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: marines, name: "Private")
    ]
    medal = create(:fleet_award, fleet: @fleet, kind: "commendation", name: "Medal of Valor")
    [*ranks, medal].each { |award| create(:fleet_membership_award, fleet_membership: membership, fleet_award: award) }

    names = profile["fleetAwards"].sole["awards"].map { |held| held.dig("award", "name") }

    assert_equal ["Dropship Pilot", "Medal of Valor"], names.last(2)
    assert_equal %w[Ensign Private].sort, names.first(2).sort
  end

  test "nothing shows while the member keeps them private" do
    @pilot.update!(public_fleet_awards: false)

    refute profile.key?("fleetAwards")
  end

  test "a fleet that keeps its awards private stays off the profile" do
    @fleet.update_columns(public_awards: false)

    assert_empty profile["fleetAwards"]
  end
end
