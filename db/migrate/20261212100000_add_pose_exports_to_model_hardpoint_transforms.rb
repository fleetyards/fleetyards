# frozen_string_literal: true

# Each pose's export is kept whole, as the flight one is. The extended cargo
# grids kept on their own until now move into it, so holds stay measured.
#
# Every ship with a hull export is read again on the next sync: one whose
# listing has not changed is skipped, and its listing may already hold pose
# exports the import used to pass over, or the extended one it kept only the
# grids of.
class AddPoseExportsToModelHardpointTransforms < ActiveRecord::Migration[8.1]
  def up
    add_column :model_hardpoint_transforms, :extended_data, :jsonb
    add_column :model_hardpoint_transforms, :extended_doors, :jsonb
    add_column :model_hardpoint_transforms, :landed_data, :jsonb
    add_column :model_hardpoint_transforms, :landed_doors, :jsonb

    execute <<~SQL
      UPDATE model_hardpoint_transforms
      SET extended_data = jsonb_build_object('cargo_grids', extended_cargo_grids)
      WHERE extended_cargo_grids IS NOT NULL
    SQL

    execute <<~SQL
      UPDATE models
      SET ship_views_digest = NULL, ship_view_md5s = ship_view_md5s - 'extended_cargo_grids'
      WHERE id IN (SELECT model_id FROM model_hardpoint_transforms)
    SQL

    remove_column :model_hardpoint_transforms, :extended_cargo_grids
  end

  def down
    add_column :model_hardpoint_transforms, :extended_cargo_grids, :jsonb

    execute <<~SQL
      UPDATE model_hardpoint_transforms
      SET extended_cargo_grids = extended_data -> 'cargo_grids'
      WHERE extended_data ? 'cargo_grids'
    SQL

    remove_column :model_hardpoint_transforms, :landed_doors
    remove_column :model_hardpoint_transforms, :landed_data
    remove_column :model_hardpoint_transforms, :extended_doors
    remove_column :model_hardpoint_transforms, :extended_data
  end
end
