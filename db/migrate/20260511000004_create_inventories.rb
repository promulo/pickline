# frozen_string_literal: true

class CreateInventories < ActiveRecord::Migration[7.2]
  def change
    create_table :inventories do |t|
      t.references :warehouse, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.integer :quantity, null: false, default: 0
      t.timestamps
    end

    add_index :inventories, %i[warehouse_id product_id], unique: true
    add_check_constraint :inventories, "quantity >= 0", name: "inventories_quantity_non_negative"
  end
end
