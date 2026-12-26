# frozen_string_literal: true

# What a build's hull holds, as one figure. `models.cargo` stays the curated
# column, derived from the default environment only, so another environment
# needs its own figure for ships whose hull changed between the two.
class AddCargoToModelBuilds < ActiveRecord::Migration[8.1]
  def change
    add_column :model_builds, :cargo, :decimal, precision: 15, scale: 2
  end
end
