# frozen_string_literal: true

class CreateOrders < ActiveRecord::Migration[7.2]
  def change
    create_table :orders do |t|
      t.references :customer, null: false, foreign_key: true
      t.references :warehouse, null: false, foreign_key: true

      t.string :shipping_address, null: false
      t.decimal :shipping_latitude, precision: 9, scale: 6, null: false
      t.decimal :shipping_longitude, precision: 9, scale: 6, null: false

      t.string :status, null: false, default: "pending_payment"
      t.integer :total_cents, null: false

      t.string :payment_idempotency_key, null: false
      t.string :request_idempotency_key

      t.string :payment_transaction_id
      t.datetime :paid_at

      t.string :payment_error_code
      t.string :payment_error_message

      t.timestamps
    end

    add_index :orders, :payment_idempotency_key, unique: true
    add_index :orders, %i[customer_id request_idempotency_key],
      unique: true,
      where: "request_idempotency_key IS NOT NULL",
      name: "index_orders_on_customer_and_request_idempotency_key"
    add_index :orders, :status
    add_check_constraint :orders, "total_cents >= 0", name: "orders_total_cents_non_negative"
    add_check_constraint :orders,
      "status IN ('pending_payment', 'paid', 'payment_failed')",
      name: "orders_status_valid"
  end
end
