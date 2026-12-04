# frozen_string_literal: true

class CreateUserGameStates < ActiveRecord::Migration[8.1]
  def change
    create_table :user_game_states, id: :uuid do |t|
      t.references :user, type: :uuid, null: false, foreign_key: {on_delete: :cascade}, index: {unique: true}
      t.bigint :uec_balance
      t.datetime :uec_balance_at
      t.jsonb :contract
      t.datetime :contract_at
      t.timestamps
    end
  end
end
