# frozen_string_literal: true

require "test_helper"

class FleetMembershipCapabilitiesTest < ActiveSupport::TestCase
  setup do
    @fleet = create(:fleet)
  end

  def membership_with(resource_access)
    role = create(:fleet_role, fleet: @fleet,
      name: "Capability Test #{resource_access.join("-").presence || "none"} #{SecureRandom.hex(3)}",
      resource_access: resource_access)
    create(:fleet_membership, fleet: @fleet, fleet_role: role)
  end

  test "no privileges grants no capabilities" do
    capabilities = membership_with([]).capabilities

    assert capabilities.values.none?, "expected every capability to be false"
  end

  test "fleet:manage grants every capability" do
    capabilities = membership_with(["fleet:manage"]).capabilities

    assert capabilities.values.all?, "expected every capability to be true"
  end

  test "a group manage privilege grants that group's capabilities" do
    capabilities = membership_with(["fleet:memberships:manage"]).capabilities

    assert capabilities[:read_members]
    assert capabilities[:create_members]
    assert capabilities[:update_members]
    assert capabilities[:destroy_members]
    refute capabilities[:read_inventories]
    refute capabilities[:manage_fleet]
  end

  test "a specific privilege grants only its capability" do
    capabilities = membership_with(["fleet:inventories:read"]).capabilities

    assert capabilities[:read_inventories]
    refute capabilities[:create_inventories]
    refute capabilities[:read_members]
  end

  test "renaming squadron ranks needs the squadrons manage privilege" do
    assert membership_with(["fleet:squadrons:manage"]).capabilities[:manage_squadrons]
    refute membership_with(["fleet:squadrons:members:manage"]).capabilities[:manage_squadrons]
    assert_equal FleetSquadron::MANAGE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:manage_squadrons]
  end

  # The switch is a fleet attribute, so it follows FleetPolicy#params_filter
  # rather than the squadron privileges.
  test "switching squadrons on needs the fleet update privilege" do
    assert membership_with(["fleet:update"]).capabilities[:enable_squadrons]
    refute membership_with(["fleet:squadrons:manage"]).capabilities[:enable_squadrons]
  end

  # The health page is gated on reading and updating members, so the endpoint
  # behind it must answer the same readers.
  test "the member health check follows reading and updating members" do
    [["fleet:memberships:read", "fleet:memberships:update"], ["fleet:memberships:update"], ["fleet:memberships:manage"], ["fleet:memberships:read"], []].each do |access|
      membership = membership_with(access)
      membership.update!(aasm_state: :accepted)
      allowed = FleetMembershipPolicy.new(user: membership.user, fleet: @fleet).apply(:health?)

      expected = membership.capabilities[:read_members] && membership.capabilities[:update_members]

      assert_equal expected, allowed, "for #{access.inspect}"
    end
  end

  test "renaming roles follows FleetRolePolicy" do
    assert membership_with(["fleet:roles:update"]).capabilities[:update_roles]
    refute membership_with(["fleet:roles:read"]).capabilities[:update_roles]
    assert_equal FleetRolePolicy::UPDATE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:update_roles]
  end

  test "reading contracts follows FleetContractPolicy" do
    assert membership_with(["fleet:contracts:read"]).capabilities[:read_contracts]
    refute membership_with(["fleet:missions:read"]).capabilities[:read_contracts]
    assert_equal FleetContractPolicy::READ, FleetMembership::CAPABILITY_PRIVILEGES[:read_contracts]
  end

  test "reading events follows FleetEventPolicy" do
    [["fleet:events:read"], ["fleet:events:manage"], ["fleet:missions:read"], []].each do |access|
      membership = membership_with(access)
      membership.update!(aasm_state: :accepted)
      allowed = FleetEventPolicy.new(user: membership.user, fleet: @fleet).apply(:index?)

      assert_equal allowed, membership.capabilities[:read_events], "for #{access.inspect}"
    end
  end

  test "creating events and contracts follows their policies' create?" do
    [true, false].each do |personal_contracts|
      @fleet.update_columns(personal_contracts_enabled: personal_contracts)

      [["fleet:events:create"], ["fleet:contracts:create"], ["fleet:events:read", "fleet:contracts:read"], []].each do |access|
        membership = membership_with(access)
        membership.update!(aasm_state: :accepted)
        label = "#{access.inspect}, personal contracts #{personal_contracts ? "on" : "off"}"

        assert_equal FleetEventPolicy.new(user: membership.user, fleet: @fleet).apply(:create?),
          membership.capabilities[:create_events], "events for #{label}"
        assert_equal FleetContractPolicy.new(user: membership.user, fleet: @fleet).apply(:create?),
          membership.capabilities[:create_contracts], "contracts for #{label}"
      end
    end
  end

  test "reading missions follows MissionPolicy" do
    [["fleet:missions:read"], ["fleet:missions:manage"], ["fleet:events:read"], []].each do |access|
      membership = membership_with(access)
      membership.update!(aasm_state: :accepted)
      allowed = MissionPolicy.new(user: membership.user, fleet: @fleet).apply(:index?)

      assert_equal allowed, membership.capabilities[:read_missions], "for #{access.inspect}"
    end
  end

  test "managing awards follows FleetAwardPolicy" do
    assert membership_with(["fleet:awards:manage"]).capabilities[:manage_awards]
    refute membership_with(["fleet:memberships:manage"]).capabilities[:manage_awards]
    assert_equal FleetAward::MANAGE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:manage_awards]
  end

  test "managing announcements follows FleetAnnouncementPolicy" do
    assert membership_with(["fleet:announcements:manage"]).capabilities[:manage_announcements]
    refute membership_with(["fleet:memberships:manage"]).capabilities[:manage_announcements]
    assert_equal FleetAnnouncement::MANAGE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:manage_announcements]
  end

  test "managing task forces follows FleetTaskForcePolicy" do
    assert membership_with(["fleet:task_forces:manage"]).capabilities[:manage_task_forces]
    refute membership_with(["fleet:memberships:manage"]).capabilities[:manage_task_forces]
    assert_equal FleetTaskForce::MANAGE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:manage_task_forces]
  end

  test "managing the handbook follows FleetHandbookPagePolicy" do
    assert membership_with(["fleet:handbook:manage"]).capabilities[:manage_handbook]
    refute membership_with(["fleet:memberships:manage"]).capabilities[:manage_handbook]
    assert_equal FleetHandbookPage::MANAGE_PRIVILEGES, FleetMembership::CAPABILITY_PRIVILEGES[:manage_handbook]
  end

  test "capability keys mirror CAPABILITY_PRIVILEGES" do
    assert_equal FleetMembership::CAPABILITY_PRIVILEGES.keys.sort,
      membership_with([]).capabilities.keys.sort
  end

  test "aiming an event's ping needs the events or the notifications manage privilege" do
    assert membership_with(["fleet:events:manage"]).capabilities[:set_event_discord_pings]
    assert membership_with(["fleet:notifications:manage"]).capabilities[:set_event_discord_pings]
    refute membership_with(["fleet:events:update"]).capabilities[:set_event_discord_pings]
  end
end
