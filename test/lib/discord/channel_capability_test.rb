# frozen_string_literal: true

require "test_helper"
require "discord/channel_capability"

module Discord
  class ChannelCapabilityTest < ActiveSupport::TestCase
    GUILD = "900000000000000000"
    BOT = "800000000000000000"
    BOT_ROLE = "700000000000000000"
    OFFICERS = "600000000000000000"

    setup do
      ApiClient.stubs(:application_id).returns(BOT)
      @api = mock("Discord::ApiClient")
      @api.stubs(:get_guild_member).with(GUILD, BOT).returns({"roles" => [BOT_ROLE]})
    end

    def roles(bot_permissions)
      @api.stubs(:get_guild_roles).returns([
        {"id" => GUILD, "permissions" => ChannelCapability::VIEW_CHANNEL.to_s},
        {"id" => BOT_ROLE, "permissions" => bot_permissions.to_s},
        {"id" => OFFICERS, "permissions" => "0"}
      ])
    end

    def channels(*list)
      @api.stubs(:get_guild_channels).with(GUILD).returns(list)
    end

    def check(*ids)
      ChannelCapability.new(GUILD, api: @api).check(ids)
    end

    test "a channel the bot may post in is ok" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => []})

      assert check("c1").ok?
    end

    test "an install without Send Messages has to re-authorise" do
      roles(0)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => []})

      result = check("c1")

      assert_equal :missing_send_messages, result.code
    end

    # Posting works there, so re-authorising would fix nothing.
    test "a channel that grants Send Messages itself needs no new install" do
      roles(0)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => [
        {"id" => BOT, "type" => 1, "allow" => ChannelCapability::SEND_MESSAGES.to_s, "deny" => "0"}
      ]})

      assert check("c1").ok?
    end

    test "a channel hidden from @everyone and not reopened for the bot is locked" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels(
        {"id" => "c1", "type" => 0, "permission_overwrites" => [
          {"id" => GUILD, "type" => 0, "allow" => "0", "deny" => ChannelCapability::VIEW_CHANNEL.to_s},
          {"id" => OFFICERS, "type" => 0, "allow" => ChannelCapability::VIEW_CHANNEL.to_s, "deny" => "0"}
        ]},
        {"id" => "c2", "type" => 0, "permission_overwrites" => []}
      )

      result = check("c1", "c2")

      assert_equal :channel_locked, result.code
      assert_equal ["c1"], result.channel_ids
    end

    test "an overwrite for the bot itself reopens a locked channel" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => [
        {"id" => GUILD, "type" => 0, "allow" => "0", "deny" => ChannelCapability::VIEW_CHANNEL.to_s},
        {"id" => BOT, "type" => 1, "allow" => ChannelCapability::VIEW_CHANNEL.to_s, "deny" => "0"}
      ]})

      assert check("c1").ok?
    end

    test "a channel that no longer exists is named" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => []})

      result = check("c1", "gone")

      assert_equal :unknown_channel, result.code
      assert_equal ["gone"], result.channel_ids
    end

    test "a voice channel takes no posts, whatever its permissions" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels({"id" => "c1", "type" => 2, "permission_overwrites" => []})

      result = check("c1")

      assert_equal :unknown_channel, result.code
      assert_equal ["c1"], result.channel_ids
    end

    # Re-authorising adds Send Messages, never View Channel in a hidden one.
    test "a hidden channel is locked even when the install also lacks Send Messages" do
      roles(0)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => [
        {"id" => GUILD, "type" => 0, "allow" => "0", "deny" => ChannelCapability::VIEW_CHANNEL.to_s}
      ]})

      result = check("c1")

      assert_equal :channel_locked, result.code
    end

    test "Administrator overrides every overwrite" do
      roles(ChannelCapability::ADMINISTRATOR)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => [
        {"id" => GUILD, "type" => 0, "allow" => "0", "deny" => ChannelCapability::POST.to_s}
      ]})

      assert check("c1").ok?
    end

    test "threads are only asked about when they are wanted" do
      roles(ChannelCapability::SEND_MESSAGES)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => []})

      assert check("c1").ok?
      assert_equal :missing_create_threads, ChannelCapability.new(GUILD, api: @api).check(["c1"], threads: true).code
    end

    test "a bot that may open threads is ok" do
      roles(ChannelCapability::SEND_MESSAGES | ChannelCapability::CREATE_PUBLIC_THREADS)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => []})

      assert ChannelCapability.new(GUILD, api: @api).check(["c1"], threads: true).ok?
    end

    test "a channel that denies threads itself is named" do
      roles(ChannelCapability::SEND_MESSAGES | ChannelCapability::CREATE_PUBLIC_THREADS)
      channels({"id" => "c1", "type" => 0, "permission_overwrites" => [
        {"id" => GUILD, "type" => 0, "allow" => "0", "deny" => ChannelCapability::CREATE_PUBLIC_THREADS.to_s}
      ]})

      result = ChannelCapability.new(GUILD, api: @api).check(["c1"], threads: true)

      assert_equal :threads_locked, result.code
      assert_equal ["c1"], result.channel_ids
    end

    test "nothing to check is ok without asking Discord" do
      @api.expects(:get_guild_channels).never

      assert check.ok?
    end
  end
end
