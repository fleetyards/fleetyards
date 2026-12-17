# frozen_string_literal: true

# What the ship-views import last took in for a paint's renders, as it records
# for a ship's own: the MD5 of each render and the digest of the paint's files.
class AddViewImportsToModelPaints < ActiveRecord::Migration[8.1]
  def change
    add_column :model_paints, :views_digest, :string
    add_column :model_paints, :view_md5s, :jsonb, default: {}, null: false
  end
end
