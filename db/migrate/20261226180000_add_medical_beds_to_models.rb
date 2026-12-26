# frozen_string_literal: true

class AddMedicalBedsToModels < ActiveRecord::Migration[8.1]
  def change
    add_column :models, :medical_beds, :string
    add_column :model_builds, :medical_beds, :string
  end
end
