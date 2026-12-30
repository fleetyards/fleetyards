# frozen_string_literal: true

require "discord/api_client"
require "discord/channel_post"
require "discord/message_length"

module Discord
  # Opens a discussion thread on a message that is already posted.
  #
  # Its own job, so that nothing that goes wrong here can run the post again and
  # announce an event twice.
  class OpenThreadJob < ::ApplicationJob
    sidekiq_options retry: 3, queue: "notifications"

    NAME_MAX = 100
    # A week, the longest Discord offers: events are announced days ahead, and
    # the thread should still be listed when the questions come.
    ARCHIVE_MINUTES = 10_080

    # Positional on purpose: Sidekiq replays arguments positionally.
    def perform(channel_id, message_id, name)
      ApiClient.new.create_message_thread(channel_id, message_id, {
        name: MessageLength.truncate(name, NAME_MAX, omission: "…"),
        auto_archive_duration: ARCHIVE_MINUTES
      })
    rescue ApiClient::Error => e
      # Includes a retry finding the thread already there, which answers 400.
      raise unless ChannelPost::UNDELIVERABLE_STATUSES.include?(e.status)

      Rails.logger.warn("[Discord::OpenThreadJob] channel=#{channel_id} thread not opened: #{e.message}")
    end
  end
end
