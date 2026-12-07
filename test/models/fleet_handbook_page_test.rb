# frozen_string_literal: true

require "test_helper"

class FleetHandbookPageTest < ActiveSupport::TestCase
  setup do
    @admin = create(:user)
    @officer = create(:user)
    @member = create(:user)
    @fleet = create(:fleet, admins: [@admin], officers: [@officer], members: [@member])
    @track = create(:fleet_award_track, fleet: @fleet)
    @recruit, @specialist, @corporal = %w[Recruit Specialist Corporal].map do |name|
      create(:fleet_award, kind: "rank", fleet: @fleet, fleet_award_track: @track, name:)
    end
  end

  def membership(user)
    @fleet.fleet_memberships.find_by(user:)
  end

  def holding(step)
    user = create(:user)
    @fleet.fleet_memberships.create!(user:, fleet_role: @fleet.fleet_roles.ranked.last, aasm_state: :accepted)
      .tap { |m| FleetMembershipAward.grant!(membership: m, award: step, awarded_by: @admin) if step }
  end

  test "an open page is read by every member" do
    page = create(:fleet_handbook_page, fleet: @fleet)

    assert page.readable_by?(membership(@member))
  end

  test "nobody outside the fleet reads a page" do
    page = create(:fleet_handbook_page, fleet: @fleet)

    refute page.readable_by?(nil)
  end

  test "a page restricted to a role is read by that role and above" do
    officers_only = @fleet.fleet_roles.ranked.second
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_role: officers_only)

    assert page.readable_by?(membership(@officer))
    assert page.readable_by?(membership(@admin))
    refute page.readable_by?(membership(@member))
  end

  test "a page restricted to a step is read from that step up the track" do
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)

    refute page.readable_by?(holding(nil))
    refute page.readable_by?(holding(@recruit))
    assert page.readable_by?(holding(@specialist))
    assert page.readable_by?(holding(@corporal))
  end

  test "a step on another track does not count" do
    other = create(:fleet_award, :rank, fleet: @fleet)
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @recruit)

    refute page.readable_by?(holding(other))
  end

  test "those who manage the handbook read every page" do
    page = create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @corporal)

    assert page.readable_by?(membership(@officer))
  end

  test "readable_by filters a list" do
    open = create(:fleet_handbook_page, fleet: @fleet)
    create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)

    assert_equal [open], FleetHandbookPage.readable_by(holding(@recruit), @fleet.fleet_handbook_pages)
  end

  test "a page takes a role or a step, not both" do
    page = build(:fleet_handbook_page, fleet: @fleet, min_fleet_role: @fleet.fleet_roles.first, min_fleet_award: @recruit)

    refute page.valid?
    assert page.errors.added?(:base, :one_restriction)
  end

  test "a page refuses another fleet's role or step" do
    other = create(:fleet)

    assert build(:fleet_handbook_page, fleet: @fleet, min_fleet_role: create(:fleet_role, fleet: other, name: "X")).invalid?
    assert build(:fleet_handbook_page, fleet: @fleet, min_fleet_award: create(:fleet_award, :rank, fleet: other)).invalid?
  end

  test "a page refuses a role or step that does not exist" do
    assert build(:fleet_handbook_page, fleet: @fleet, min_fleet_role_id: SecureRandom.uuid).invalid?
    assert build(:fleet_handbook_page, fleet: @fleet, min_fleet_award_id: SecureRandom.uuid).invalid?
  end

  test "a page refuses an award that is not a rank step" do
    page = build(:fleet_handbook_page, fleet: @fleet, min_fleet_award: create(:fleet_award, fleet: @fleet))

    refute page.valid?
    assert page.errors.added?(:min_fleet_award, :not_a_rank)
  end

  test "a restricting role cannot be deleted" do
    role = create(:fleet_role, fleet: @fleet, name: "Instructor")
    create(:fleet_handbook_page, fleet: @fleet, min_fleet_role: role)

    refute role.destroy
    assert role.errors.added?(:base, :restricts_handbook_pages)
  end

  test "a restricting step cannot be deleted, nor its track" do
    create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)

    refute @specialist.destroy
    assert @specialist.errors.added?(:base, :restricts_handbook_pages)
    refute @track.destroy
    assert FleetAward.exists?(@recruit.id)
  end

  test "a fleet with restricted pages can still be deleted" do
    create(:fleet_handbook_page, fleet: @fleet, min_fleet_award: @specialist)
    create(:fleet_handbook_page, fleet: @fleet, min_fleet_role: @fleet.fleet_roles.ranked.second)

    assert @fleet.destroy
    refute FleetHandbookPage.exists?(fleet_id: @fleet.id)
  end
end
