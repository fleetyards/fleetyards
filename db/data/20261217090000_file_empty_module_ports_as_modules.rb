# frozen_string_literal: true

# Empty editable ports that take only a module were filed `unknown`, so the
# loadout left them out and a module fitted there had no slot to sit in. The
# rule now files them as module slots; this brings the slots and builds already
# loaded in line without waiting for the next load. Ports a turret also fits
# were filed as turrets and stay so.
class FileEmptyModulePortsAsModules < ActiveRecord::Migration[8.1]
  UNKNOWN = 999
  MODULE = 13

  def up
    %w[hardpoints hardpoint_builds].each do |table|
      execute <<~SQL.squish
        UPDATE #{table}
           SET category = #{MODULE}, updated_at = NOW()
         WHERE component_id IS NULL
           AND category = #{UNKNOWN}
           AND types LIKE '%"Module"%'
           AND flags LIKE '%"editable"%'
      SQL
    end

    # The loadout endpoints cache on the ship.
    execute <<~SQL.squish
      UPDATE models SET updated_at = NOW()
       WHERE id IN (
         SELECT parent_id FROM hardpoints
          WHERE parent_type = 'Model' AND category = #{MODULE} AND component_id IS NULL
            AND types LIKE '%"Module"%' AND flags LIKE '%"editable"%'
       )
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
