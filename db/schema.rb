# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.2].define(version: 2026_05_11_000006) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "plpgsql"

  create_table "customers", force: :cascade do |t|
    t.string "email", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_customers_on_email", unique: true
  end

  create_table "inventories", force: :cascade do |t|
    t.bigint "warehouse_id", null: false
    t.bigint "product_id", null: false
    t.integer "quantity", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_inventories_on_product_id"
    t.index ["warehouse_id", "product_id"], name: "index_inventories_on_warehouse_id_and_product_id", unique: true
    t.index ["warehouse_id"], name: "index_inventories_on_warehouse_id"
    t.check_constraint "quantity >= 0", name: "inventories_quantity_non_negative"
  end

  create_table "line_items", force: :cascade do |t|
    t.bigint "order_id", null: false
    t.bigint "product_id", null: false
    t.integer "quantity", null: false
    t.integer "unit_price_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["order_id"], name: "index_line_items_on_order_id"
    t.index ["product_id"], name: "index_line_items_on_product_id"
    t.check_constraint "quantity > 0", name: "line_items_quantity_positive"
    t.check_constraint "unit_price_cents >= 0", name: "line_items_unit_price_cents_non_negative"
  end

  create_table "orders", force: :cascade do |t|
    t.bigint "customer_id", null: false
    t.bigint "warehouse_id", null: false
    t.string "shipping_address", null: false
    t.decimal "shipping_latitude", precision: 9, scale: 6, null: false
    t.decimal "shipping_longitude", precision: 9, scale: 6, null: false
    t.string "status", default: "pending_payment", null: false
    t.integer "total_cents", null: false
    t.string "payment_idempotency_key", null: false
    t.string "request_idempotency_key"
    t.string "payment_transaction_id"
    t.datetime "paid_at"
    t.string "payment_error_code"
    t.string "payment_error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "request_idempotency_key"], name: "index_orders_on_customer_and_request_idempotency_key", unique: true, where: "(request_idempotency_key IS NOT NULL)"
    t.index ["customer_id"], name: "index_orders_on_customer_id"
    t.index ["payment_idempotency_key"], name: "index_orders_on_payment_idempotency_key", unique: true
    t.index ["status"], name: "index_orders_on_status"
    t.index ["warehouse_id"], name: "index_orders_on_warehouse_id"
    t.check_constraint "status::text = ANY (ARRAY['pending_payment'::character varying, 'paid'::character varying, 'payment_failed'::character varying]::text[])", name: "orders_status_valid"
    t.check_constraint "total_cents >= 0", name: "orders_total_cents_non_negative"
  end

  create_table "products", force: :cascade do |t|
    t.string "sku", null: false
    t.string "name", null: false
    t.integer "price_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sku"], name: "index_products_on_sku", unique: true
    t.check_constraint "price_cents >= 0", name: "products_price_cents_non_negative"
  end

  create_table "warehouses", force: :cascade do |t|
    t.string "name", null: false
    t.string "address", null: false
    t.decimal "latitude", precision: 9, scale: 6, null: false
    t.decimal "longitude", precision: 9, scale: 6, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["latitude", "longitude"], name: "index_warehouses_on_latitude_and_longitude"
  end

  add_foreign_key "inventories", "products"
  add_foreign_key "inventories", "warehouses"
  add_foreign_key "line_items", "orders"
  add_foreign_key "line_items", "products"
  add_foreign_key "orders", "customers"
  add_foreign_key "orders", "warehouses"
end
