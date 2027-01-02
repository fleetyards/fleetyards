# frozen_string_literal: true

# The game names the livery for the Ironclad Assault but it fits the plain
# Ironclad too, where "Assault" stayed in the paint's name and it stood beside
# the one the hangar import knows.
class MergeIroncladBestInShowPaint < ActiveRecord::Migration[8.1]
  def up
    paints = ModelPaint.joins(:model).where(models: {name: "Ironclad"})
    kept = paints.find_by(name: "2956 Best in Show")
    duplicate = paints.find_by(name: "Assault 2956 Best In Show")
    return if kept.nil? || duplicate.nil?

    vehicle_ids = ModelPaintMerger.new(kept, duplicate).run

    Vehicle.where(id: vehicle_ids).update_all(updated_at: Time.current)
    Vehicle.schedule_fleet_vehicle_updates(vehicle_ids)
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
