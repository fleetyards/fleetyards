# frozen_string_literal: true

class AddFabricatorToModels < ActiveRecord::Migration[8.1]
  def change
    add_column :models, :fabricator, :jsonb
    add_column :model_builds, :fabricator, :jsonb
  end
end
