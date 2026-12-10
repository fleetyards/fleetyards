class CreateCargoContainers < ActiveRecord::Migration[8.1]
  def change
    create_table :cargo_containers, id: :uuid do |t|
      t.string :sc_key, null: false
      t.string :name, null: false
      t.decimal :size, precision: 16, scale: 8, null: false
      t.boolean :default, null: false, default: false
      t.string :item_views_digest
      t.jsonb :item_view_md5s, null: false, default: {}
      t.timestamps
    end
    add_index :cargo_containers, :sc_key, unique: true

    create_table :cargo_container_commodities, id: :uuid do |t|
      t.references :cargo_container, type: :uuid, null: false, foreign_key: true, index: false
      t.references :commodity, type: :uuid, null: false, foreign_key: true
      t.timestamps
    end
    add_index :cargo_container_commodities, %i[cargo_container_id commodity_id], unique: true,
      name: "index_cargo_container_commodities_on_container_and_commodity"
  end
end
