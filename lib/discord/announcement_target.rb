# frozen_string_literal: true

require "discord/api_client"
require "discord/channel_post"
require "discord/webhook_post"

module Discord
  # One place an announcement goes, small enough to be a job's arguments. Each
  # is posted by its own job, so a retry repeats only the post that failed and
  # never one that already landed in another channel.
  #
  # Every target but a squadron's is resolved when it is posted, not when it is
  # queued. The fleet's is the announcement channel if the
  # bot can post there, the webhook otherwise -- including when the channel has
  # gone or been locked, so a fleet that set up both still hears about its
  # events. The public one falls back to the fleet's in the same way.
  class AnnouncementTarget
    FLEET = "fleet"
    PUBLIC = "public"
    OFFICERS = "officers"
    SQUADRON = "squadron"

    attr_reader :kind, :channel_id

    def self.fleet
      new(FLEET)
    end

    def self.public_events
      new(PUBLIC)
    end

    def self.officers
      new(OFFICERS)
    end

    def self.squadron(channel_id)
      new(SQUADRON, channel_id)
    end

    def initialize(kind, channel_id = nil)
      @kind = kind
      @channel_id = channel_id
    end

    # Read by the whole fleet, so an event open to all of it may go to either.
    def fleet_wide?
      [FLEET, PUBLIC].include?(kind)
    end

    def to_args
      [kind, channel_id]
    end

    def ==(other)
      other.is_a?(self.class) && other.to_args == to_args
    end
    alias_method :eql?, :==

    def hash
      to_args.hash
    end

    def deliver(fleet, content, components: nil, image_url: nil, ping_role_id: nil, thread_name: nil)
      setting = fleet.fleet_notification_setting
      return false if setting.blank?

      case kind
      when SQUADRON then squadron_post(setting, content, image_url, ping_role_id, thread_name)
      when FLEET then fleet_post(setting, content, image_url, ping_role_id, thread_name)
      when PUBLIC then public_post(setting, content, image_url, ping_role_id, thread_name)
      when OFFICERS then officers_post(setting, content, components, image_url, ping_role_id, thread_name)
      else false
      end
    end

    # The webhook never pings: it can post into another server than the one
    # the fleet linked, where the role picked from that server means nothing.
    # Nor does it open a thread, which only a bot can do.
    private def fleet_post(setting, content, image_url, ping_role_id, thread_name)
      if ApiClient.configured? && setting.discord_announcement_channel_id.present?
        return true if channel_post(setting, setting.discord_announcement_channel_id, content, image_url: image_url, ping_role_id: ping_role_id, thread_name: thread_name)
      end

      return false if setting.discord_webhook_url.blank?

      WebhookPost.new(setting.discord_webhook_url).deliver(content, image_url: image_url)
    end

    # The fleet may read a public event too, so its channel is a safe fallback.
    private def public_post(setting, content, image_url, ping_role_id, thread_name)
      if setting.discord_public_channel_id.present?
        return true if channel_post(setting, setting.discord_public_channel_id, content, image_url: image_url, ping_role_id: ping_role_id, thread_name: thread_name)
      end

      fleet_post(setting, content, image_url, ping_role_id, thread_name)
    end

    # Never the fleet's channel or webhook as a fallback: both are read by
    # every member.
    private def officers_post(setting, content, components, image_url, ping_role_id, thread_name)
      return false if setting.discord_officers_channel_id.blank?

      id = setting.discord_officers_channel_id
      return false if shared_with_fleet?(setting, id)
      return false if setting.fleet.fleet_squadrons.exists?(discord_channel_id: id)

      channel_post(setting, id, content, components: components, image_url: image_url, ping_role_id: ping_role_id, thread_name: thread_name)
    end

    # Squadrons may share a channel with each other -- both read it anyway --
    # but not with the fleet or the officers, whose readers the squadron's
    # events are kept from.
    private def squadron_post(setting, content, image_url, ping_role_id, thread_name)
      return false if shared_with_fleet?(setting, channel_id)
      return false if channel_id == setting.discord_officers_channel_id

      channel_post(setting, channel_id, content, image_url: image_url, ping_role_id: ping_role_id, thread_name: thread_name)
    end

    # A restricted audience's channel that another audience reads is refused
    # here and named on the settings page, rather than posted to.
    private def shared_with_fleet?(setting, id)
      [setting.discord_announcement_channel_id, setting.discord_public_channel_id].include?(id)
    end

    private def channel_post(setting, id, content, components: nil, image_url: nil, ping_role_id: nil, thread_name: nil)
      return false unless ApiClient.configured?

      ChannelPost.new(id, guild_id: setting.discord_guild_id).deliver(content, components: components, image_url: image_url, ping_role_id: ping_role_id, thread_name: thread_name)
    end
  end
end
