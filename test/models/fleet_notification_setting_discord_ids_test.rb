# frozen_string_literal: true

require "test_helper"

class FleetNotificationSettingDiscordIdsTest < ActiveSupport::TestCase
  setup do
    @setting = create(:fleet).create_fleet_notification_setting!
  end

  test "rejects a server's name where its id belongs" do
    FleetNotificationSetting::DISCORD_ID_ATTRIBUTES.each do |attribute|
      @setting.assign_attributes(attribute => "Stanton Haulers [SHL]")

      assert_not @setting.valid?, "#{attribute} accepted a name"
      assert_includes @setting.errors[attribute], I18n.t("activerecord.errors.models.fleet_notification_setting.not_a_discord_id")

      @setting.restore_attributes
    end
  end

  test "accepts an id and strips the whitespace a paste brings along" do
    @setting.update!(discord_guild_id: " 123456789012345678\n", discord_member_role_id: "234567890123456789")

    assert_equal "123456789012345678", @setting.discord_guild_id
  end

  test "stores a cleared id as nil" do
    @setting.update!(discord_guild_id: "123456789012345678")
    @setting.update!(discord_guild_id: "")

    assert_nil @setting.discord_guild_id
  end

  test "rejects @everyone as a role to ping" do
    @setting.update!(discord_guild_id: "123456789012345678")
    @setting.discord_publish_ping_role_id = "123456789012345678"
    @setting.discord_reminder_ping_role_id = "123456789012345678"

    assert_not @setting.valid?
    assert_includes @setting.errors.details[:discord_publish_ping_role_id], {error: :everyone_role}
    assert_includes @setting.errors.details[:discord_reminder_ping_role_id], {error: :everyone_role}
  end

  test "rejects @everyone as the member role" do
    @setting.update!(discord_guild_id: "123456789012345678")
    @setting.discord_member_role_id = "123456789012345678"

    assert_not @setting.valid?
    assert_includes @setting.errors.details[:discord_member_role_id], {error: :everyone_role}
  end

  test "rejects @everyone as the join role" do
    @setting.discord_guild_id = "123456789012345678"
    @setting.discord_join_role_id = "123456789012345678"

    refute_predicate @setting, :valid?
    assert_includes @setting.errors.details[:discord_join_role_id], {error: :everyone_role}
  end

  test "discord_webhook_url only accepts a Discord webhook" do
    setting = create(:fleet).fleet_notification_setting || FleetNotificationSetting.new(fleet: create(:fleet))

    ["http://169.254.169.254/latest/meta-data", "https://example.com/api/webhooks/1/x", "https://discord.com:8443/api/webhooks/1/x"].each do |url|
      setting.discord_webhook_url = url
      assert_not setting.valid?, url
      assert setting.errors.added?(:discord_webhook_url, :invalid), url
    end

    setting.discord_webhook_url = "https://discord.com/api/webhooks/1/token"
    setting.valid?
    assert_not setting.errors.key?(:discord_webhook_url)
  end

  test "WebhookPost refuses to call a URL that is not a Discord webhook" do
    Discordrb::Webhooks::Client.expects(:new).never

    assert_equal false, ::Discord::WebhookPost.new("http://127.0.0.1:6379/").deliver("hi")
  end
end
