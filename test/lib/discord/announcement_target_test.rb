# frozen_string_literal: true

require "test_helper"
require "discord/announcement_target"

module Discord
  class AnnouncementTargetTest < ActiveSupport::TestCase
    GUILD = "900000000000000000"
    CHANNEL = "111111111111111111"

    setup do
      @fleet = create(:fleet)
      @setting = @fleet.create_fleet_notification_setting!(discord_guild_id: GUILD)
      ApiClient.stubs(:configured?).returns(true)
      @api = mock("Discord::ApiClient")
      ApiClient.stubs(:new).returns(@api)
    end

    def channel_in(guild_id)
      @api.stubs(:get_channel).with(CHANNEL).returns({"id" => CHANNEL, "guild_id" => guild_id})
    end

    test "posts to a squadron channel in the fleet's guild without pinging anybody" do
      channel_in(GUILD)
      @api.expects(:create_message).with(CHANNEL, {content: "hello", allowed_mentions: {parse: []}}).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    test "attaches an image as an embed" do
      channel_in(GUILD)
      @api.expects(:create_message).with(CHANNEL, {
        content: "hello",
        allowed_mentions: {parse: []},
        embeds: [{image: {url: "https://cdn.example/cover.jpg"}}]
      }).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", image_url: "https://cdn.example/cover.jpg")
    end

    test "hands the image to the webhook" do
      ApiClient.stubs(:configured?).returns(false)
      @setting.update!(discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      WebhookPost.any_instance.expects(:deliver).with("hello", image_url: "https://cdn.example/cover.jpg").returns(true)

      assert AnnouncementTarget.fleet.deliver(@fleet, "hello", image_url: "https://cdn.example/cover.jpg")
    end

    # A channel id is only what somebody saved; it may point at another server.
    test "never posts to a channel of another guild" do
      channel_in("800000000000000000")
      @api.expects(:create_message).never

      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    test "a deleted channel posts nothing and does not raise" do
      @api.stubs(:get_channel).raises(ApiClient::Error.new(404, '{"code": 10003}'))

      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    test "a rate limit is raised so the job retries" do
      channel_in(GUILD)
      @api.expects(:create_message).raises(ApiClient::Error.new(429, "slow down"))

      assert_raises(ApiClient::Error) { AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello") }
    end

    test "the fleet's channel wins over its webhook" do
      @setting.update!(discord_announcement_channel_id: CHANNEL, discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      channel_in(GUILD)
      @api.expects(:create_message).returns({"id" => "1"})
      WebhookPost.any_instance.expects(:deliver).never

      assert AnnouncementTarget.fleet.deliver(@fleet, "hello")
    end

    # A fleet that set up both still hears about its events.
    test "the fleet falls back to its webhook when the bot cannot post in its channel" do
      @setting.update!(discord_announcement_channel_id: CHANNEL, discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      @api.stubs(:get_channel).raises(ApiClient::Error.new(403, "missing access"))
      WebhookPost.any_instance.expects(:deliver).with("hello", image_url: nil).returns(true)

      assert AnnouncementTarget.fleet.deliver(@fleet, "hello")
    end

    test "the fleet posts through its webhook without a bot" do
      ApiClient.stubs(:configured?).returns(false)
      @setting.update!(discord_announcement_channel_id: CHANNEL, discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      @api.expects(:get_channel).never
      WebhookPost.any_instance.expects(:deliver).with("hello", image_url: nil).returns(true)

      assert AnnouncementTarget.fleet.deliver(@fleet, "hello")
    end

    test "the officers post to their own channel and never fall back to the webhook" do
      @setting.update!(discord_officers_channel_id: CHANNEL, discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      @api.stubs(:get_channel).raises(ApiClient::Error.new(404, "gone"))
      WebhookPost.any_instance.expects(:deliver).never

      assert_not AnnouncementTarget.officers.deliver(@fleet, "hello")
    end

    test "public events post to their own channel" do
      @setting.update!(discord_announcement_channel_id: "222222222222222222", discord_public_channel_id: CHANNEL)
      channel_in(GUILD)
      @api.expects(:create_message).with(CHANNEL, anything).returns({"id" => "1"})

      assert AnnouncementTarget.public_events.deliver(@fleet, "hello")
    end

    test "public events fall back to the fleet's channel" do
      announcement = "222222222222222222"
      @setting.update!(discord_announcement_channel_id: announcement, discord_public_channel_id: CHANNEL)
      @api.stubs(:get_channel).with(CHANNEL).raises(ApiClient::Error.new(403, "missing access"))
      @api.stubs(:get_channel).with(announcement).returns({"id" => announcement, "guild_id" => GUILD})
      @api.expects(:create_message).with(announcement, anything).returns({"id" => "1"})

      assert AnnouncementTarget.public_events.deliver(@fleet, "hello")
    end

    test "officers and squadrons post nothing into the channel for public events" do
      @setting.update!(discord_public_channel_id: CHANNEL, discord_officers_channel_id: CHANNEL)
      @api.expects(:get_channel).never

      assert_not AnnouncementTarget.officers.deliver(@fleet, "hello")
      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    # That channel is read by the whole fleet.
    test "a squadron channel that is also the fleet's channel gets no post" do
      @setting.update!(discord_announcement_channel_id: CHANNEL)
      @api.expects(:get_channel).never

      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    # Every member of that squadron reads it.
    test "the officers post nothing into a squadron's channel" do
      @setting.update!(discord_officers_channel_id: CHANNEL)
      create(:fleet_squadron, fleet: @fleet, discord_channel_id: CHANNEL)
      @api.expects(:get_channel).never

      assert_not AnnouncementTarget.officers.deliver(@fleet, "hello")
    end

    test "a squadron posts nothing into the officers' channel" do
      @setting.update!(discord_officers_channel_id: CHANNEL)
      @api.expects(:get_channel).never

      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    # They all read it anyway.
    test "squadrons may share a channel with each other" do
      create(:fleet_squadron, fleet: @fleet, name: "Alpha", discord_channel_id: CHANNEL)
      create(:fleet_squadron, fleet: @fleet, name: "Bravo", discord_channel_id: CHANNEL)
      channel_in(GUILD)
      @api.expects(:create_message).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello")
    end

    ROLE = "222222222222222222"

    test "pings the role it is given, and only that role" do
      channel_in(GUILD)
      @api.stubs(:get_guild_roles).with(GUILD).returns([{"id" => ROLE, "name" => "Pilots"}])
      @api.expects(:create_message).with(CHANNEL, {
        content: "<@&#{ROLE}> hello",
        allowed_mentions: {parse: [], roles: [ROLE]}
      }).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", ping_role_id: ROLE)
    end

    test "leaves out a role the guild no longer has" do
      channel_in(GUILD)
      @api.stubs(:get_guild_roles).with(GUILD).returns([{"id" => "333333333333333333", "name" => "Other"}])
      @api.expects(:create_message).with(CHANNEL, {content: "hello", allowed_mentions: {parse: []}}).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", ping_role_id: ROLE)
    end

    test "still posts when the roles cannot be read" do
      channel_in(GUILD)
      @api.stubs(:get_guild_roles).raises(ApiClient::Error.new(403, '{"code": 50013}'))
      @api.expects(:create_message).with(CHANNEL, {content: "hello", allowed_mentions: {parse: []}}).returns({"id" => "1"})

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", ping_role_id: ROLE)
    end

    test "the webhook never pings" do
      ApiClient.stubs(:configured?).returns(false)
      @setting.update!(discord_webhook_url: "https://discord.com/api/webhooks/1/token")
      WebhookPost.any_instance.expects(:deliver).with("hello", image_url: nil).returns(true)

      assert AnnouncementTarget.fleet.deliver(@fleet, "hello", ping_role_id: ROLE)
    end

    test "queues a thread on the message it posted" do
      channel_in(GUILD)
      @api.expects(:create_message).returns({"id" => "1"})
      OpenThreadJob.expects(:perform_async).with(CHANNEL, "1", "Strike Op")

      assert AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", thread_name: "Strike Op")
    end

    test "queues no thread for a post that was dropped" do
      @api.stubs(:get_channel).raises(ApiClient::Error.new(403, "missing access"))
      OpenThreadJob.expects(:perform_async).never

      assert_not AnnouncementTarget.squadron(CHANNEL).deliver(@fleet, "hello", thread_name: "Strike Op")
    end

    test "the job's arguments rebuild the same target" do
      target = AnnouncementTarget.squadron(CHANNEL)

      assert_equal target, AnnouncementTarget.new(*target.to_args)
    end
  end
end
