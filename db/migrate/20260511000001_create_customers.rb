# frozen_string_literal: true

class CreateCustomers < ActiveRecord::Migration[7.2]
  def change
    create_table :customers do |t|
      t.string :email, null: false
      t.string :name, null: false
      t.timestamps
    end

    add_index :customers, :email, unique: true
  end
end
