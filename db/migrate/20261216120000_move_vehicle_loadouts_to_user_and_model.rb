# frozen_string_literal: true

# A loadout belongs to its owner and a ship model, and a vehicle points at the
# one it flies. `vehicle_id` and `active` stay a release longer, ignored, so the
# code still running while this migrates keeps working.
class MoveVehicleLoadoutsToUserAndModel < ActiveRecord::Migration[8.1]
  def up
    add_reference :vehicle_loadouts, :user, type: :uuid, foreign_key: true, index: false
    add_reference :vehicle_loadouts, :model, type: :uuid, foreign_key: true, index: false
    add_reference :vehicles, :active_loadout, type: :uuid, index: true,
      foreign_key: {to_table: :vehicle_loadouts, on_delete: :nullify}

    execute <<~SQL.squish
      UPDATE vehicle_loadouts
         SET user_id = vehicles.user_id, model_id = vehicles.model_id
        FROM vehicles
       WHERE vehicles.id = vehicle_loadouts.vehicle_id
    SQL

    # A ship without an owner or a model has nobody to keep its loadouts for.
    execute "DELETE FROM vehicle_loadouts WHERE user_id IS NULL OR model_id IS NULL"

    execute <<~SQL.squish
      UPDATE vehicles
         SET active_loadout_id = vehicle_loadouts.id
        FROM vehicle_loadouts
       WHERE vehicle_loadouts.vehicle_id = vehicles.id
         AND vehicle_loadouts.active = TRUE
    SQL

    rename_clashing_names

    change_column_null :vehicle_loadouts, :user_id, false
    change_column_null :vehicle_loadouts, :model_id, false
    change_column_null :vehicle_loadouts, :vehicle_id, true
    remove_foreign_key :vehicle_loadouts, :vehicles

    remove_index :vehicle_loadouts, %i[vehicle_id name], name: "index_vehicle_loadouts_on_vehicle_id_and_name"
    add_index :vehicle_loadouts, %i[user_id model_id name], unique: true
    add_index :vehicle_loadouts, :model_id
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end

  # Two ships of one model each had a loadout of the same name. The oldest keeps
  # it; the others get the first free number after it.
  private def rename_clashing_names
    rows = select_rows(<<~SQL.squish)
      SELECT id, user_id, model_id, name FROM vehicle_loadouts ORDER BY created_at, id
    SQL

    rows.group_by { |_id, user_id, model_id, _name| [user_id, model_id] }.each_value do |loadouts|
      taken = Set.new
      loadouts.each do |id, _user_id, _model_id, name|
        next taken << name if taken.exclude?(name)

        counter = 2
        counter += 1 while taken.include?("#{name} #{counter}")
        renamed = "#{name} #{counter}"
        taken << renamed
        execute "UPDATE vehicle_loadouts SET name = #{quote(renamed)} WHERE id = #{quote(id)}"
      end
    end
  end
end
