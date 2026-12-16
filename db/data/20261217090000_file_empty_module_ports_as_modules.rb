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

    # The loadout endpoints cache on the ship. A port can change only in one
    # build's row -- the Tractor's is empty on PTU alone -- so the ships are
    # found through either table.
    execute <<~SQL.squish
      UPDATE models SET updated_at = NOW()
       WHERE id IN (
         SELECT hardpoints.parent_id FROM hardpoints
          WHERE hardpoints.parent_type = 'Model'
            AND (
              (#{refiled("hardpoints")})
              OR EXISTS (
                SELECT 1 FROM hardpoint_builds
                 WHERE hardpoint_builds.hardpoint_id = hardpoints.id
                   AND #{refiled("hardpoint_builds")}
              )
            )
       )
    SQL
  end

  private def refiled(table)
    "#{table}.category = #{MODULE} AND #{table}.component_id IS NULL " \
      "AND #{table}.types LIKE '%\"Module\"%' AND #{table}.flags LIKE '%\"editable\"%'"
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
