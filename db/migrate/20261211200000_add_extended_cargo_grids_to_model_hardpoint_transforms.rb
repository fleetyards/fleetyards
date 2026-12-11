# frozen_string_literal: true

class AddExtendedCargoGridsToModelHardpointTransforms < ActiveRecord::Migration[8.1]
  def change
    add_column :model_hardpoint_transforms, :extended_cargo_grids, :jsonb
  end
end
