# frozen_string_literal: true

require "test_helper"
require "discord/ping_capability"

module Discord
  class PingCapabilityTest < ActiveSupport::TestCase
    GUILD = "100000000000000001"
    MENTION_EVERYONE = ::Discord::PingCapability::MENTION_EVERYONE

    setup do
      @api = mock("Discord::ApiClient")
      ::Discord::ApiClient.stubs(:application_id).returns("bot-app-id")
    end

    def roles(*entries)
      @api.stubs(:get_guild_roles).returns([role(id: GUILD, name: "@everyone"), *entries])
    end

    def bot_in(*role_ids)
      @api.stubs(:get_guild_member).with(GUILD, "bot-app-id").returns({"roles" => role_ids})
    end

    def role(id:, name: id, mentionable: false, permissions: 0)
      {"id" => id, "name" => name, "mentionable" => mentionable, "permissions" => permissions.to_s}
    end

    def check(*wanted)
      ::Discord::PingCapability.new(GUILD, api: @api).check(wanted)
    end

    test "ok for a role anybody may mention" do
      roles(role(id: "pilots", mentionable: true), role(id: "bot"))
      bot_in("bot")

      assert check("pilots").ok?
    end

    test "ok for any role once the bot may mention everyone" do
      roles(role(id: "pilots"), role(id: "bot", permissions: MENTION_EVERYONE))
      bot_in("bot")

      assert check("pilots").ok?
    end

    # Two roles sharing a bit must not carry into the next one: twice Connect
    # (1 << 16) added up is Mention @everyone.
    test "combines the bot's roles bit by bit" do
      roles(role(id: "pilots"), role(id: "a", permissions: 1 << 16), role(id: "b", permissions: 1 << 16))
      bot_in("a", "b")

      assert_equal :not_mentionable, check("pilots").code
    end

    test "names the roles that would show but notify nobody" do
      roles(role(id: "pilots", name: "Pilots"), role(id: "crew", name: "Crew", mentionable: true), role(id: "bot"))
      bot_in("bot")

      result = check("pilots", "crew")

      assert_equal :not_mentionable, result.code
      assert_equal "Pilots", result.detail
    end

    test "reports a role the guild no longer has" do
      roles(role(id: "pilots", mentionable: true))

      result = check("gone")

      assert_equal :unknown_role, result.code
      assert_equal "gone", result.detail
    end

    test "a failed request is a Discord error" do
      @api.stubs(:get_guild_roles).raises(::Discord::ApiClient::Error.new(500, "boom"))

      assert_equal :discord_error, check("pilots").code
    end
  end
end
