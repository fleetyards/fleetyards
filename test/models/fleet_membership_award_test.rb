# frozen_string_literal: true

require "test_helper"

class FleetMembershipAwardTest < ActiveSupport::TestCase
  setup do
    @officer = create(:user)
    @pilot = create(:user)
    @fleet = create(:fleet, officers: [@officer], members: [@pilot])
    @membership = @fleet.fleet_memberships.find_by!(user: @pilot)
  end

  def grant(award, **options)
    FleetMembershipAward.grant!(membership: @membership, award:, awarded_by: @officer, **options)
  end

  test "a qualification granted again is renewed, not duplicated" do
    helmsman = create(:fleet_award, fleet: @fleet, name: "Helmsman")

    grant(helmsman, expires_at: 1.week.from_now)
    renewed = grant(helmsman, expires_at: 1.year.from_now)

    assert_equal 1, @membership.fleet_membership_awards.count
    assert_in_delta 1.year.from_now, renewed.expires_at, 5
  end

  test "a commendation can be given more than once" do
    ace = create(:fleet_award, :commendation, fleet: @fleet)

    2.times { grant(ace, note: "Five kills over Daymar") }

    assert_equal 2, @membership.fleet_membership_awards.count
  end

  test "a promotion replaces the step on that track and leaves other tracks alone" do
    navy = create(:fleet_award_track, fleet: @fleet)
    marines = create(:fleet_award_track, fleet: @fleet)
    ensign = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: navy, name: "Ensign")
    lieutenant = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: navy, name: "Lieutenant")
    corporal = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: marines, name: "Corporal")

    grant(ensign)
    grant(corporal)
    grant(lieutenant)

    assert_equal [corporal, lieutenant].map(&:id).sort, @membership.fleet_membership_awards.pluck(:fleet_award_id).sort
  end

  test "the database holds a member to one step per track" do
    track = create(:fleet_award_track, fleet: @fleet)
    first = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track)
    second = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: track)
    create(:fleet_membership_award, fleet_membership: @membership, fleet_award: first)

    assert_raises(ActiveRecord::RecordNotUnique) do
      create(:fleet_membership_award, fleet_membership: @membership, fleet_award: second)
    end
  end

  test "only a qualification can expire" do
    ace = create(:fleet_award, :commendation, fleet: @fleet)

    error = assert_raises(ActiveRecord::RecordInvalid) { grant(ace, expires_at: 1.week.from_now) }
    assert error.record.errors.added?(:expires_at, :only_for_qualifications)
  end

  test "an award of another fleet cannot be given" do
    error = assert_raises(ActiveRecord::RecordInvalid) { grant(create(:fleet_award)) }
    assert error.record.errors.added?(:fleet_award, :not_this_fleets)
  end

  test "an expired qualification stays on record but is not current" do
    helmsman = create(:fleet_award, fleet: @fleet)
    held = grant(helmsman, expires_at: 1.day.from_now)

    travel 2.days do
      assert held.reload.expired?
      assert_empty @membership.fleet_membership_awards.current
    end
  end

  test "deleting an award takes it from every member" do
    ace = create(:fleet_award, :commendation, fleet: @fleet)
    grant(ace)

    ace.destroy!

    assert_empty @membership.fleet_membership_awards.reload
  end
end
