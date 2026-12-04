# frozen_string_literal: true

class AddLocationSyncedAtToVehicles < ActiveRecord::Migration[8.1]
  def change
    add_column :vehicles, :location_synced_at, :datetime
  end
end
