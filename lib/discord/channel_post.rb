# frozen_string_literal: true

require "discord/message_length"
require "discord/api_client"

module Discord
  # One message to one guild channel, posted by the bot.
  #
  # The channel is looked up first and has to belong to the fleet's own guild.
  # An id is only ever a string somebody saved: it can name a channel in
  # another server the bot is in, or one left behind when the fleet moved to a
  # new server, and either would hand the fleet's events to strangers.
  #
  # A channel that is gone, locked to the bot or not a channel at all answers
  # 404, 403 or 400. None of them changes on a retry, so the post is dropped and
  # the fleet finds out from its Discord settings rather than from a job that
  # fails every time an event is announced.
  class ChannelPost
    UNDELIVERABLE_STATUSES = [400, 403, 404].freeze

    THREAD_NAME_MAX = 100
    # A week, the longest Discord offers: events are announced days ahead, and
    # the thread should still be listed when the questions come.
    THREAD_ARCHIVE_MINUTES = 10_080

    def initialize(channel_id, guild_id:, api: nil)
      @channel_id = channel_id
      @guild_id = guild_id
      @api = api
    end

    # The message Discord created, or false when the post was dropped.
    def deliver(content, components: nil, image_url: nil, ping_role_id: nil, thread_name: nil)
      return skip("no guild bound") if @guild_id.blank?
      return skip("channel belongs to another guild") unless api.get_channel(@channel_id)&.dig("guild_id") == @guild_id

      pinged = ping_role_id.present? && role_exists?(ping_role_id)
      content = "<@&#{ping_role_id}> #{content}" if pinged

      payload = {content: MessageLength.truncate(content), allowed_mentions: {parse: []}}
      payload[:allowed_mentions][:roles] = [ping_role_id] if pinged
      payload[:components] = components if components.present?
      payload[:embeds] = [{image: {url: image_url}}] if image_url.present?

      message = api.create_message(@channel_id, payload)
      open_thread(message, thread_name) if thread_name.present?
      message
    rescue ApiClient::Error => e
      raise unless UNDELIVERABLE_STATUSES.include?(e.status)

      skip(e.status)
    end

    # The message is already out, so nothing that goes wrong here may be raised:
    # a retry of the job would announce the event a second time.
    private def open_thread(message, name)
      api.create_message_thread(@channel_id, message["id"], {
        name: MessageLength.truncate(name, THREAD_NAME_MAX, omission: "…"),
        auto_archive_duration: THREAD_ARCHIVE_MINUTES
      })
    rescue ApiClient::Error, Faraday::Error => e
      Rails.logger.warn("[Discord::ChannelPost] channel=#{@channel_id} thread not opened: #{e.message}")
    end

    # Only the pinged role may notify anybody, whatever else the text happens
    # to contain. A role deleted since it was picked would show as
    # "@deleted-role", so the message goes out without it instead.
    private def role_exists?(role_id)
      Array(api.get_guild_roles(@guild_id)).any? { |role| role["id"] == role_id }
    rescue ApiClient::Error => e
      raise unless UNDELIVERABLE_STATUSES.include?(e.status)

      false
    end

    private def skip(reason)
      Rails.logger.warn("[Discord::ChannelPost] channel=#{@channel_id} not delivered: #{reason}")
      false
    end

    private def api
      @api ||= ApiClient.new
    end
  end
end
