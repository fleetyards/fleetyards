# frozen_string_literal: true

class AddOwnerNotifiedAtToFleetEventShips < ActiveRecord::Migration[8.1]
  def change
    add_column :fleet_event_ships, :owner_notified_at, :datetime
  end
end
