# frozen_string_literal: true

require "test_helper"

class Api::V1::FleetsNotificationsDiscordStatusBehaviourTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create(:user)
    @fleet = create(:fleet, admins: [@admin])
    @url = "/api/v1/fleets/#{@fleet.slug}/notifications/discord-status"
    sign_in @admin
    Discord::EventCapability.stubs(:new).returns(stub(check: Discord::EventCapability::Result.new(:ok)))
  end

  test "reports missing_token when the bot token isn't configured" do
    Discord::ApiClient.stubs(:configured?).returns(false)

    get @url, as: :json

    assert_response :ok
    body = JSON.parse(response.body)
    assert_equal false, body["ok"]
    assert_equal "missing_token", body["code"]
  end

  test "reports missing_guild when no guild id is set" do
    Discord::ApiClient.stubs(:configured?).returns(true)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal false, body["ok"]
    assert_equal "missing_guild", body["code"]
  end

  test "reports ok and the guild name on success" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal true, body["ok"]
    assert_equal "Test Server", body["guildName"]
  end

  test "reports bot_not_in_guild on a 403" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).raises(Discord::ApiClient::Error.new(403, "missing access"))
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal false, body["ok"]
    assert_equal "bot_not_in_guild", body["code"]
  end

  test "reports guild_not_found on a 404" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).raises(Discord::ApiClient::Error.new(404, "unknown guild"))
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal "guild_not_found", body["code"]
  end

  test "reports invalid_token on a 401" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).raises(Discord::ApiClient::Error.new(401, "unauthorized"))
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal "invalid_token", body["code"]
  end

  test "includes installUrl when the bot client_id is configured" do
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:application_id).returns("123456789")

    get @url, as: :json

    body = JSON.parse(response.body)
    assert body["installUrl"].start_with?("https://discord.com/oauth2/authorize?client_id=123456789")
    assert_includes body["installUrl"], "scope=bot+applications.commands"
  end

  test "omits installUrl when the bot client_id is not configured" do
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:application_id).returns(nil)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_nil body["installUrl"]
  end

  class RoleCapabilityTest < Api::V1::FleetsNotificationsDiscordStatusBehaviourTest
    setup do
      @api = mock("Discord::ApiClient")
      @api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
      Discord::ApiClient.stubs(:configured?).returns(true)
      Discord::ApiClient.stubs(:new).returns(@api)
    end

    def map_member_role!
      @fleet.create_fleet_notification_setting!(
        discord_guild_id: "100000000000000001",
        discord_member_role_id: "200000000000000001"
      )
    end

    def body
      get @url, as: :json
      JSON.parse(response.body)
    end

    # A fleet that never mapped a role is not told to re-authorise for a
    # feature it is not using.
    test "says nothing about roles when the fleet mapped none" do
      @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")

      payload = body

      assert_equal true, payload["ok"]
      assert_nil payload["rolesOk"]
      assert_nil payload["rolesCode"]
    end

    test "reports role management as ok once it works" do
      map_member_role!
      capability = mock
      capability.stubs(:check).returns(Discord::RoleCapability::Result.new(:ok))
      Discord::RoleCapability.stubs(:new).returns(capability)

      payload = body

      assert_equal true, payload["rolesOk"]
      assert_equal "ok", payload["rolesCode"]
    end

    # The point of the whole thing: an install from before Manage Roles was
    # requested keeps its old grant, and Discord never upgrades it.
    test "tells a fleet installed under the old mask that roles do not work" do
      map_member_role!
      capability = mock
      capability.stubs(:check).returns(Discord::RoleCapability::Result.new(:missing_manage_roles))
      Discord::RoleCapability.stubs(:new).returns(capability)

      payload = body

      assert_equal false, payload["rolesOk"]
      assert_equal "missing_manage_roles", payload["rolesCode"]
    end

    test "passes the offending role name through for a hierarchy problem" do
      map_member_role!
      capability = mock
      capability.stubs(:check).returns(Discord::RoleCapability::Result.new(:role_above_bot, "Officers"))
      Discord::RoleCapability.stubs(:new).returns(capability)

      payload = body

      assert_equal "role_above_bot", payload["rolesCode"]
      assert_equal "Officers", payload["rolesDetail"]
    end

    test "the install url now asks for Manage Roles" do
      Discord::ApiClient.stubs(:application_id).returns("123456789")

      assert_includes body["installUrl"], "permissions=#{Discord::ApiClient::INSTALL_PERMISSIONS}"
    end
  end

  class PingCapabilityTest < Api::V1::FleetsNotificationsDiscordStatusBehaviourTest
    setup do
      @api = mock("Discord::ApiClient")
      @api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
      Discord::ApiClient.stubs(:configured?).returns(true)
      Discord::ApiClient.stubs(:new).returns(@api)
    end

    def body
      get @url, as: :json
      JSON.parse(response.body)
    end

    test "says nothing about pings when no role is pinged" do
      @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
      Discord::PingCapability.expects(:new).never

      assert_nil body["pingOk"]
    end

    test "checks the fleet's defaults and its upcoming events' own roles" do
      @fleet.create_fleet_notification_setting!(
        discord_guild_id: "100000000000000001",
        discord_publish_ping_role_id: "200000000000000001"
      )
      create(:fleet_event, fleet: @fleet, starts_at: 2.days.from_now,
        discord_reminder_ping: "role", discord_reminder_ping_role_id: "200000000000000002")
      create(:fleet_event, fleet: @fleet, starts_at: 2.days.ago,
        discord_reminder_ping: "role", discord_reminder_ping_role_id: "200000000000000003")
      capability = mock("Discord::PingCapability")
      capability.expects(:check).with(%w[200000000000000001 200000000000000002])
        .returns(Discord::PingCapability::Result.new(:not_mentionable, "Pilots"))
      Discord::PingCapability.expects(:new).with("100000000000000001").returns(capability)

      payload = body

      assert_equal false, payload["pingOk"]
      assert_equal "not_mentionable", payload["pingCode"]
      assert_equal "Pilots", payload["pingDetail"]
    end
  end

  test "reports the squadrons whose channel the bot cannot post in" do
    setting = @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    create(:fleet_squadron, fleet: @fleet, name: "Alpha", discord_channel_id: "111111111111111111")
    Discord::ApiClient.stubs(:configured?).returns(true)
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:new).returns(api)
    capability = mock("Discord::ChannelCapability")
    capability.expects(:check).with(["111111111111111111"], threads: false)
      .returns(Discord::ChannelCapability::Result.new(:unknown_channel, ["111111111111111111"]))
    Discord::ChannelCapability.expects(:new).with(setting.discord_guild_id).returns(capability)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal false, body["postingOk"]
    assert_equal "unknown_channel", body["postingCode"]
    assert_equal "Alpha", body["postingDetail"]
  end

  test "says nothing about posting while no channel is picked" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    Discord::ApiClient.stubs(:configured?).returns(true)
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:new).returns(api)
    Discord::ChannelCapability.expects(:new).never

    get @url, as: :json

    assert_not JSON.parse(response.body).key?("postingOk")
  end

  test "names the officers sharing the channel for public events" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001",
      discord_public_channel_id: "111111111111111111", discord_officers_channel_id: "111111111111111111")
    Discord::ApiClient.stubs(:configured?).returns(true)
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal "channel_shared", body["postingCode"]
    assert_equal I18n.t("discord.channel_capability.officers"), body["postingDetail"]
  end

  test "names a squadron sharing the officers' channel" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_officers_channel_id: "111111111111111111")
    create(:fleet_squadron, fleet: @fleet, name: "Alpha", discord_channel_id: "111111111111111111")
    Discord::ApiClient.stubs(:configured?).returns(true)
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:new).returns(api)
    Discord::ChannelCapability.expects(:new).never

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal "channel_shared", body["postingCode"]
    assert_equal "Alpha, #{I18n.t("discord.channel_capability.officers")}", body["postingDetail"]
  end

  test "reports a join role the bot cannot apply without the Server Members intent" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_join_role_id: "300000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    api.stubs(:list_guild_members).raises(Discord::ApiClient::Error.new(403, '{"message": "Missing Access", "code": 50001}'))
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal true, body["ok"]
    assert_equal false, body["joinRoleOk"]
    assert_equal "members_intent_missing", body["joinRoleCode"]
  end

  test "reports a join role whose changes only arrive with the daily sweep" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_join_role_id: "300000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    api.stubs(:list_guild_members).returns([])
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::BotStatus.stubs(:current).returns({"members_intent" => false})
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    assert_equal "live_updates_off", JSON.parse(response.body)["joinRoleCode"]
  end

  test "reports a join role that is fully in effect" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_join_role_id: "300000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    api.stubs(:list_guild_members).returns([])
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::BotStatus.stubs(:current).returns({"members_intent" => true})
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal true, body["joinRoleOk"]
    refute body.key?("joinRoleCode")
  end

  test "reports a join role whose changes wait because the bot is not connected" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_join_role_id: "300000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    api.stubs(:list_guild_members).returns([])
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::BotStatus.stubs(:current).returns(nil)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    assert_equal "bot_offline", JSON.parse(response.body)["joinRoleCode"]
  end

  test "says nothing about members to a fleet without a join role" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001")
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    api.expects(:list_guild_members).never
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::ApiClient.stubs(:new).returns(api)

    get @url, as: :json

    refute JSON.parse(response.body).key?("joinRoleCode")
  end

  test "reports a server whose bot may not create scheduled events" do
    @fleet.create_fleet_notification_setting!(discord_guild_id: "100000000000000001", discord_channel_id: "400000000000000001")
    Discord::ApiClient.stubs(:configured?).returns(true)
    api = mock("Discord::ApiClient")
    api.stubs(:get_guild).returns({"id" => "100000000000000001", "name" => "Test Server"})
    Discord::ApiClient.stubs(:new).returns(api)
    capability = mock("Discord::EventCapability")
    capability.expects(:check).with("400000000000000001")
      .returns(Discord::EventCapability::Result.new(:missing_create_events))
    Discord::EventCapability.expects(:new).with("100000000000000001").returns(capability)

    get @url, as: :json

    body = JSON.parse(response.body)
    assert_equal true, body["ok"]
    assert_equal false, body["eventsOk"]
    assert_equal "missing_create_events", body["eventsCode"]
  end

  test "says nothing about events while no server is linked" do
    Discord::ApiClient.stubs(:configured?).returns(true)
    Discord::EventCapability.expects(:new).never

    get @url, as: :json

    assert_not JSON.parse(response.body).key?("eventsOk")
  end
end
