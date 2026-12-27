# frozen_string_literal: true

class AddModelPaintToVehicleLoadouts < ActiveRecord::Migration[8.1]
  def change
    add_reference :vehicle_loadouts, :model_paint, type: :uuid, foreign_key: {on_delete: :nullify}
  end
end
