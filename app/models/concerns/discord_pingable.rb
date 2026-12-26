# frozen_string_literal: true

# The Discord role an event's announcements mention. Each message either
# follows the fleet's default for it, names a role of its own, or pings
# nobody.
module DiscordPingable
  extend ActiveSupport::Concern

  PING_MESSAGES = %i[publish reminder].freeze
  PING_MODES = %w[fleet role off].freeze

  included do
    PING_MESSAGES.each do |message|
      mode = :"discord_#{message}_ping"
      role = :"discord_#{message}_ping_role_id"

      normalizes role, with: ->(value) { value.strip.presence }

      validates mode, inclusion: {in: PING_MODES}
      validates role, format: {with: ::Discord::ApiClient::SNOWFLAKE_FORMAT, message: :not_a_discord_id}, allow_nil: true
      validates role, presence: true, if: -> { self[mode] == "role" }

      # Only a role picked here is kept: one left over from before the event
      # went back to the default would come back unseen on the next switch.
      before_validation -> { self[role] = nil }, unless: -> { self[mode] == "role" }

      validate do
        errors.add(role, :everyone_role) if self[role].present? && self[role] == fleet&.fleet_notification_setting&.discord_guild_id
      end
    end
  end

  def discord_ping_role_id(message)
    case self[:"discord_#{message}_ping"]
    when "role" then self[:"discord_#{message}_ping_role_id"]
    when "off" then nil
    else fleet&.fleet_notification_setting&.public_send(:"discord_#{message}_ping_role_id")
    end
  end
end
