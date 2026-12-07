# frozen_string_literal: true

# The ores players mine and the rocks they come in.
#
# Everything a patch can rewrite lives on the builds, because live and ptu load
# separately. A rock's ores and spawn points hang off its build, and the cascade
# carries them away when `prune_builds` or `retire_absent_builds` drop one with
# `delete_all`.
class CreateOresAndDeposits < ActiveRecord::Migration[8.1]
  def change
    create_table :ores, id: :uuid do |t|
      t.string :sc_ref, null: false
      t.string :sc_key, null: false
      t.string :slug, null: false
      t.string :name
      t.string :version
      t.references :commodity, type: :uuid, foreign_key: {on_delete: :nullify}

      t.timestamps
    end

    add_index :ores, :sc_ref, unique: true
    add_index :ores, :sc_key, unique: true
    add_index :ores, :slug, unique: true

    create_table :ore_builds, id: :uuid do |t|
      t.references :ore, type: :uuid, null: false, foreign_key: {on_delete: :cascade}

      t.string :environment, null: false
      t.string :version, null: false

      t.string :name
      t.decimal :instability, precision: 15, scale: 4
      t.decimal :resistance, precision: 15, scale: 4
      t.decimal :optimal_window_midpoint, precision: 15, scale: 4
      t.decimal :optimal_window_randomness, precision: 15, scale: 4
      t.decimal :optimal_window_thinness, precision: 15, scale: 4
      t.decimal :explosion_multiplier, precision: 15, scale: 4
      t.decimal :cluster_factor, precision: 15, scale: 4

      t.timestamps
    end

    add_index :ore_builds, [:ore_id, :environment, :version], unique: true
    add_index :ore_builds, [:environment, :version]

    create_table :deposits, id: :uuid do |t|
      t.string :sc_ref, null: false
      t.string :sc_key, null: false
      t.string :name
      t.string :version

      t.timestamps
    end

    add_index :deposits, :sc_ref, unique: true
    add_index :deposits, :sc_key, unique: true

    create_table :deposit_builds, id: :uuid do |t|
      t.references :deposit, type: :uuid, null: false, foreign_key: {on_delete: :cascade}

      t.string :environment, null: false
      t.string :version, null: false

      t.string :name
      t.string :category
      t.string :setting

      t.timestamps
    end

    add_index :deposit_builds, [:deposit_id, :environment, :version], unique: true
    add_index :deposit_builds, [:environment, :version]

    create_table :deposit_ores, id: :uuid do |t|
      t.references :deposit_build, type: :uuid, null: false,
        foreign_key: {on_delete: :cascade}, index: false
      t.references :ore, type: :uuid, null: false, foreign_key: {on_delete: :cascade}

      t.decimal :min_percentage, precision: 7, scale: 3, null: false
      t.decimal :max_percentage, precision: 7, scale: 3, null: false
      t.integer :position, null: false

      t.timestamps
    end

    add_index :deposit_ores, [:deposit_build_id, :ore_id], unique: true

    create_table :deposit_spawns, id: :uuid do |t|
      t.references :deposit_build, type: :uuid, null: false,
        foreign_key: {on_delete: :cascade}
      t.references :location, type: :uuid, foreign_key: {on_delete: :nullify}

      t.string :provider_key, null: false
      t.string :name
      t.decimal :share, precision: 7, scale: 4, null: false

      t.timestamps
    end
  end
end
