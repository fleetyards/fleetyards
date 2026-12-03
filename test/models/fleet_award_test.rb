# frozen_string_literal: true

require "test_helper"

class FleetAwardTest < ActiveSupport::TestCase
  setup do
    @fleet = create(:fleet)
  end

  test "a rank needs a track" do
    award = build(:fleet_award, fleet: @fleet, kind: "rank")

    refute award.valid?
    assert award.errors.added?(:fleet_award_track, :blank)
  end

  test "a qualification cannot sit on a track" do
    track = create(:fleet_award_track, fleet: @fleet)
    award = build(:fleet_award, fleet: @fleet, kind: "qualification", fleet_award_track: track)

    refute award.valid?
    assert award.errors.added?(:fleet_award_track, :only_for_ranks)
  end

  test "a rank cannot sit on another fleet's track" do
    award = build(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: create(:fleet_award_track))

    refute award.valid?
    assert award.errors.added?(:fleet_award_track, :not_this_fleets)
  end

  test "two tracks may each have a rank of the same name" do
    navy = create(:fleet_award_track, fleet: @fleet, name: "Navy")
    marines = create(:fleet_award_track, fleet: @fleet, name: "Marines")

    create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: navy, name: "Lieutenant")
    other = build(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: marines, name: "lieutenant")

    assert other.valid?, other.errors.full_messages.to_sentence
  end

  test "names are unique among a fleet's awards outside tracks" do
    create(:fleet_award, fleet: @fleet, name: "Combat Medic")

    refute build(:fleet_award, fleet: @fleet, kind: "commendation", name: "combat medic").valid?
  end

  test "a symbol outside the list is refused" do
    refute build(:fleet_award, fleet: @fleet, symbol: "fa-solid fa-poo").valid?
    assert build(:fleet_award, fleet: @fleet, symbol: "valkyrie").valid?
  end

  test "each kind and each track is ordered on its own" do
    track = create(:fleet_award_track, fleet: @fleet)
    first = create(:fleet_award, fleet: @fleet)
    commendation = create(:fleet_award, :commendation, fleet: @fleet)
    second = create(:fleet_award, fleet: @fleet)
    step = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track)

    assert_equal [first, second], @fleet.fleet_awards.where(kind: "qualification").order(:rank).to_a
    refute_equal commendation.rank_group, first.rank_group
    assert_equal "track:#{track.id}", step.rank_group
  end

  test "moving a rank reorders it within its track" do
    track = create(:fleet_award_track, fleet: @fleet)
    low = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track, name: "Low")
    high = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track, name: "High")

    high.move_to!(0)

    assert_equal [high, low], track.fleet_awards.reload.to_a
  end

  test "the kind and track are fixed once created" do
    award = create(:fleet_award, fleet: @fleet)

    assert_raises(ActiveRecord::ReadonlyAttributeError) { award.update!(kind: "commendation") }
  end
end
