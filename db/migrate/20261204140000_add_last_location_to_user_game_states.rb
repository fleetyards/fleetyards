# frozen_string_literal: true

class AddLastLocationToUserGameStates < ActiveRecord::Migration[8.1]
  def change
    add_reference :user_game_states, :last_location, type: :uuid, foreign_key: {to_table: :locations, on_delete: :nullify}
    add_column :user_game_states, :last_location_at, :datetime
  end
end
