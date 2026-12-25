# frozen_string_literal: true

class AddLoadoutNameToScDataUnlistedModels < ActiveRecord::Migration[8.1]
  def change
    add_column :sc_data_unlisted_models, :loadout_name, :string
  end
end
