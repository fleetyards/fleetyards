# frozen_string_literal: true

class AddDiscordPingRoles < ActiveRecord::Migration[8.1]
  def change
    add_column :fleet_notification_settings, :discord_publish_ping_role_id, :string
    add_column :fleet_notification_settings, :discord_reminder_ping_role_id, :string

    add_column :fleet_events, :discord_publish_ping, :string, default: "fleet", null: false
    add_column :fleet_events, :discord_publish_ping_role_id, :string
    add_column :fleet_events, :discord_reminder_ping, :string, default: "fleet", null: false
    add_column :fleet_events, :discord_reminder_ping_role_id, :string
  end
end
