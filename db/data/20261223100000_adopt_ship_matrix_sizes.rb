# frozen_string_literal: true

# RSI resized ships without moving `time_modified`, and the loader recorded the
# new size in `rsi_size` without adopting it. The two only meet again when RSI
# resizes the ship once more, so these ships would keep their old size. Vehicles
# and snubs differ from the matrix on purpose and stay as they are.
class AdoptShipMatrixSizes < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE models
      SET size = LOWER(TRIM(rsi_size)), updated_at = NOW()
      WHERE size IN ('small', 'medium', 'large', 'extra_large', 'capital')
        AND LOWER(TRIM(rsi_size)) IN ('small', 'medium', 'large', 'extra_large', 'capital')
        AND size <> LOWER(TRIM(rsi_size))
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
