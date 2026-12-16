# frozen_string_literal: true

# Each build's hull figure from the holds it already records, so a source other
# than the default does not wait for its next load. A build without holds says
# its hull holds none.
#
# `updated_at` moves with it because the model and vehicle payloads are cached
# on the build, and would go on serving the figure from before.
class BackfillModelBuildCargo < ActiveRecord::Migration[8.1]
  class Build < ApplicationRecord
    self.table_name = "model_builds"

    serialize :cargo_holds, coder: YAML
  end

  def up
    Build.where(cargo: nil).find_each do |build|
      capacity = (build.cargo_holds || []).sum { |hold| hold["capacity"].to_f }

      build.update_columns(cargo: capacity, updated_at: Time.current)
    end
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
