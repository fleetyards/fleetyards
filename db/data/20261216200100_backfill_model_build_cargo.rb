# frozen_string_literal: true

# Each build's hull figure from the holds it already records, so a source other
# than the default does not wait for its next load. A build without holds says
# its hull holds none. A grid a fitted module carries is named after the
# module's slot, and is the module's cargo rather than the hull's.
#
# `updated_at` moves with it because the model and vehicle payloads are cached
# on the build, and would go on serving the figure from before.
class BackfillModelBuildCargo < ActiveRecord::Migration[8.1]
  GAME_FILES = 1

  class Build < ApplicationRecord
    self.table_name = "model_builds"

    serialize :cargo_holds, coder: YAML
  end

  def up
    Build.where(cargo: nil).find_each do |build|
      slots = module_slots(build)
      holds = (build.cargo_holds || []).reject { |hold| slots.include?(slot_of(hold)) }
      capacity = holds.sum { |hold| hold["capacity"].to_f }

      build.update_columns(cargo: capacity, updated_at: Time.current)
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  private def slot_of(hold)
    name = hold["name"].to_s

    name.split("-", 2).first if name.include?("-")
  end

  private def module_slots(build)
    return [] if (build.cargo_holds || []).none? { |hold| slot_of(hold) }

    select_values(sanitize([<<~SQL.squish, build.model_id, GAME_FILES, build.environment, build.version]))
      SELECT hardpoints.sc_name FROM hardpoints
        JOIN hardpoint_builds ON hardpoint_builds.hardpoint_id = hardpoints.id
        JOIN components ON components.id = hardpoint_builds.component_id
       WHERE hardpoints.parent_type = 'Model' AND hardpoints.parent_id = ?
         AND hardpoints.source = ?
         AND hardpoint_builds.environment = ? AND hardpoint_builds.version = ?
         AND components.component_type = 'Module'
    SQL
  end

  private def sanitize(statement)
    ActiveRecord::Base.sanitize_sql_array(statement)
  end
end
