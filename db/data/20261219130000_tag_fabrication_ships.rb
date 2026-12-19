# frozen_string_literal: true

# The game files' "Fabrication" had no key when it was loaded, so the wording
# was stored without one. Ships that already have keys keep them.
class TagFabricationShips < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE models
      SET foci = ARRAY['fabrication']::varchar[], updated_at = NOW()
      WHERE LOWER(TRIM(sc_role)) = 'fabrication' AND foci = '{}'
    SQL
  end

  def down
    raise ActiveRecord::IrreversibleMigration
  end
end
