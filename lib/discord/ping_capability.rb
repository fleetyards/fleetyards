# frozen_string_literal: true

require "discord/api_client"

module Discord
  # Answers "will mentioning these roles notify anybody?" before an event
  # announcement tries to.
  #
  # A role nobody may mention still shows in the message, so the post looks
  # fine and nobody is told. It only pings when the role is set to be
  # mentionable or the bot holds Mention @everyone, and Discord says neither
  # at the time of posting.
  class PingCapability
    MENTION_EVERYONE = 1 << 17
    ADMINISTRATOR = 1 << 3

    Result = Struct.new(:code, :detail) do
      def ok?
        code == :ok
      end
    end

    def initialize(guild_id, api: nil)
      @guild_id = guild_id
      @api = api
    end

    def check(role_ids)
      wanted = Array(role_ids).compact_blank.uniq
      roles = api.get_guild_roles(@guild_id)
      return Result.new(:discord_error, "no roles returned") if roles.blank?

      known = roles.map { |role| role["id"] }
      unknown = wanted - known
      return Result.new(:unknown_role, unknown.join(", ")) if unknown.any?

      return Result.new(:ok) if mention_everyone?(roles)

      silent = roles.select { |role| wanted.include?(role["id"]) && !role["mentionable"] }
      return Result.new(:not_mentionable, silent.map { |role| role["name"] }.join(", ")) if silent.any?

      Result.new(:ok)
    rescue ApiClient::Error => e
      Result.new(:discord_error, e.message)
    end

    # The bot's own membership carries its role ids, and its user id is the
    # application id. @everyone's permissions apply to every member, the bot
    # included.
    private def mention_everyone?(roles)
      own = Array(api.get_guild_member(@guild_id, ApiClient.application_id)&.dig("roles")) + [@guild_id]
      permissions = roles.select { |role| own.include?(role["id"]) }.map { |role| role["permissions"].to_i }.reduce(0, :|)

      permissions.anybits?(ADMINISTRATOR | MENTION_EVERYONE)
    end

    private def api
      @api ||= ApiClient.new
    end
  end
end
