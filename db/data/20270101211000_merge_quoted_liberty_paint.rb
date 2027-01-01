# frozen_string_literal: true

# The game files spell the L-21 Wolf's Liberty paint with quotation marks, so
# it stood beside the one the store sells.
class MergeQuotedLibertyPaint < ActiveRecord::Migration[8.1]
  def up
    paints = ModelPaint.joins(:model).where(models: {name: "L-21 Wolf"})
    kept = paints.find_by(name: "Liberty")
    duplicate = paints.find_by(name: "\"Liberty\"")
    return if kept.nil? || duplicate.nil?

    vehicle_ids = ModelPaintMerger.new(kept, duplicate).run

    Vehicle.where(id: vehicle_ids).update_all(updated_at: Time.current)
    Vehicle.schedule_fleet_vehicle_updates(vehicle_ids)
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
