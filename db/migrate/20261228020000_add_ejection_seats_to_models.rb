# frozen_string_literal: true

class AddEjectionSeatsToModels < ActiveRecord::Migration[8.1]
  def change
    add_column :models, :ejection_seats, :integer
    add_column :model_builds, :ejection_seats, :integer
  end
end
