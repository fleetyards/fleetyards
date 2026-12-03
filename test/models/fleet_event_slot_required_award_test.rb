# frozen_string_literal: true

require "test_helper"

class FleetEventSlotRequiredAwardTest < ActiveSupport::TestCase
  setup do
    @admin = create(:user)
    @pilot = create(:user)
    @fleet = create(:fleet, admins: [@admin], members: [@pilot])
    @membership = @fleet.fleet_memberships.find_by!(user: @pilot)
    event = create(:fleet_event, :open, fleet: @fleet, created_by: @admin)
    @slot = create(:fleet_event_slot, slottable: create(:fleet_event_team, fleet_event: event))
    @dropship = create(:fleet_award, fleet: @fleet, name: "Dropship Pilot")
    @navy = create(:fleet_award_track, fleet: @fleet)
    @ensign = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: @navy, name: "Ensign")
    @lieutenant = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: @navy, name: "Lieutenant")
    @commander = create(:fleet_award, fleet: @fleet, kind: "rank", fleet_award_track: @navy, name: "Commander")
    Flipper.enable_actor("fleet_awards", @fleet)
  end

  teardown do
    Flipper.disable("fleet_awards")
  end

  def grant(award, **options)
    FleetMembershipAward.grant!(membership: @membership, award:, awarded_by: @admin, **options)
  end

  def sign_up
    @slot.fleet_event_signups.new(fleet_event: @slot.fleet_event, fleet_membership: @membership, status: "confirmed")
  end

  test "a member without the qualification cannot sign up" do
    @slot.update!(required_award_ids: [@dropship.id])

    signup = sign_up
    refute signup.valid?
    assert signup.errors.added?(:fleet_event_slot_id, :missing_awards, names: "Dropship Pilot")
  end

  test "requirements do not gate a fleet without the feature" do
    @slot.update!(required_award_ids: [@dropship.id])
    Flipper.disable_actor("fleet_awards", @fleet)

    assert sign_up.valid?
  end

  test "a member holding the qualification can" do
    @slot.update!(required_award_ids: [@dropship.id])
    grant(@dropship)

    assert sign_up.valid?
  end

  test "an expired qualification no longer opens the slot" do
    @slot.update!(required_award_ids: [@dropship.id])
    grant(@dropship, expires_at: 1.day.from_now)

    travel 2.days do
      refute sign_up.valid?
    end
  end

  test "a rank requirement is met by that step or a higher one on the track" do
    @slot.update!(required_award_ids: [@lieutenant.id])

    grant(@ensign)
    refute sign_up.valid?

    grant(@commander)
    assert sign_up.valid?
  end

  test "an officer can still place a member who lacks the award" do
    @slot.update!(required_award_ids: [@dropship.id])

    signup = sign_up
    signup.placed_by_officer = true

    assert signup.valid?, signup.errors.full_messages.to_sentence
  end

  test "a slot cannot require another fleet's award" do
    refute @slot.update(required_award_ids: [create(:fleet_award).id])
    assert @slot.errors.of_kind?(:required_awards, :not_this_fleets)
  end
end
