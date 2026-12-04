# frozen_string_literal: true

module GameSync
  # Removes everything the game sync wrote for a user: synced log entries, the
  # stored wallet and contract, and ship locations the sync set and the owner
  # has not edited since.
  class Eraser
    def initialize(user)
      @user = user
    end

    def call
      VehicleLogEntry.transaction do
        # One by one, so a synced entry the owner made public still updates the
        # ship's public count.
        VehicleLogEntry.source_game_sync.where(vehicle_id: @user.vehicles.select(:id)).find_each(&:destroy!)

        @user.vehicles.where.not(location_synced_at: nil)
          .update_all(location: nil, location_id: nil, location_synced_at: nil, updated_at: Time.current)

        @user.game_state&.destroy!
      end
    end
  end
end
