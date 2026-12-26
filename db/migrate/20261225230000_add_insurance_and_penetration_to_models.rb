# frozen_string_literal: true

class AddInsuranceAndPenetrationToModels < ActiveRecord::Migration[8.1]
  def change
    %i[models model_builds].each do |table|
      add_column table, :insurance, :jsonb
      add_column table, :penetration_multipliers, :jsonb
    end
  end
end
