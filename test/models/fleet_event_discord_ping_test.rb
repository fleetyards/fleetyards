# frozen_string_literal: true

require "test_helper"

class FleetEventDiscordPingTest < ActiveSupport::TestCase
  GUILD = "900000000000000000"
  DEFAULT_ROLE = "222222222222222222"
  OWN_ROLE = "333333333333333333"

  setup do
    @fleet = create(:fleet)
    @setting = @fleet.create_fleet_notification_setting!(
      discord_guild_id: GUILD,
      discord_publish_ping_role_id: DEFAULT_ROLE
    )
    @event = create(:fleet_event, fleet: @fleet)
  end

  test "follows the fleet's default" do
    assert_equal DEFAULT_ROLE, @event.discord_ping_role_id(:publish)
    assert_nil @event.discord_ping_role_id(:reminder)
  end

  test "a role of its own replaces the default" do
    @event.update!(discord_publish_ping: "role", discord_publish_ping_role_id: OWN_ROLE)

    assert_equal OWN_ROLE, @event.discord_ping_role_id(:publish)
  end

  test "off pings nobody" do
    @event.update!(discord_publish_ping: "off")

    assert_nil @event.discord_ping_role_id(:publish)
  end

  test "a role of its own needs a role" do
    @event.discord_publish_ping = "role"

    assert_not @event.valid?
    assert @event.errors.added?(:discord_publish_ping_role_id, :blank)
  end

  test "refuses @everyone and anything that is not an id" do
    @event.discord_publish_ping = "role"
    @event.discord_publish_ping_role_id = GUILD
    assert_not @event.valid?
    assert @event.errors.added?(:discord_publish_ping_role_id, :everyone_role)

    @event.discord_publish_ping_role_id = "Pilots"
    assert_not @event.valid?
    assert_includes @event.errors[:discord_publish_ping_role_id], I18n.t("activerecord.errors.models.fleet_event.not_a_discord_id")
  end

  test "refuses an unknown mode" do
    @event.discord_reminder_ping = "everyone"

    assert_not @event.valid?
  end

  test "drops a role it no longer uses" do
    @event.update!(discord_publish_ping: "role", discord_publish_ping_role_id: OWN_ROLE)
    @event.update!(discord_publish_ping: "fleet")

    assert_nil @event.reload.discord_publish_ping_role_id
  end

  test "another guild sends its events back to the fleet's default" do
    @event.update!(discord_publish_ping: "role", discord_publish_ping_role_id: OWN_ROLE, discord_reminder_ping: "off")

    @setting.update!(discord_guild_id: "800000000000000000")
    @event.reload

    assert_equal "fleet", @event.discord_publish_ping
    assert_nil @event.discord_publish_ping_role_id
    assert_equal "off", @event.discord_reminder_ping
    assert_nil @setting.reload.discord_publish_ping_role_id
  end
end
