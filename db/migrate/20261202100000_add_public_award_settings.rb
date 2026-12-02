# frozen_string_literal: true

class AddPublicAwardSettings < ActiveRecord::Migration[8.1]
  def change
    add_column :fleets, :public_awards, :boolean, default: false, null: false
    # The member's own say: a fleet sharing its awards would otherwise reveal
    # who belongs to it, which its roster never does.
    add_column :users, :public_fleet_awards, :boolean, default: false, null: false
  end
end
