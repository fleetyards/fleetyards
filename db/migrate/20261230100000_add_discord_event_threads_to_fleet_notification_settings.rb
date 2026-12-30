# frozen_string_literal: true

class AddDiscordEventThreadsToFleetNotificationSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :fleet_notification_settings, :discord_event_threads, :boolean, default: false, null: false
  end
end
