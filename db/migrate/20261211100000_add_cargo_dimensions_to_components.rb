# frozen_string_literal: true

class AddCargoDimensionsToComponents < ActiveRecord::Migration[8.1]
  def change
    add_column :components, :cargo_dimensions, :jsonb
    add_column :component_builds, :cargo_dimensions, :jsonb
  end
end
