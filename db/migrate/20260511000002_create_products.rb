# frozen_string_literal: true

class CreateProducts < ActiveRecord::Migration[7.2]
  def change
    create_table :products do |t|
      t.string :sku, null: false
      t.string :name, null: false
      t.integer :price_cents, null: false
      t.timestamps
    end

    add_index :products, :sku, unique: true
    add_check_constraint :products, "price_cents >= 0", name: "products_price_cents_non_negative"
  end
end
