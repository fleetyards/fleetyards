# frozen_string_literal: true

# The ship matrix's "Cleaning" had no key when it was imported, so the wording
# was stored without one. The loader maps a wording only when it changes, so
# these ships would stay without the key. Ships that already have keys keep them.
class TagCleaningShips < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE models
      SET foci = ARRAY['cleaning']::varchar[], updated_at = NOW()
      WHERE LOWER(TRIM(rsi_focus)) = 'cleaning' AND foci = '{}'
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
