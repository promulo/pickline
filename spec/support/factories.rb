# frozen_string_literal: true

FactoryBot.define do
  factory :customer do
    sequence(:email) { |n| "customer#{n}@example.com" }
    name { "Test Customer" }
  end

  factory :product do
    sequence(:sku) { |n| "SKU-#{n}" }
    name { "Test Product" }
    price_cents { 1_000 }
  end

  factory :warehouse do
    sequence(:name) { |n| "Warehouse #{n}" }
    address { "123 Test St" }
    latitude { 40.0 }
    longitude { -74.0 }
  end

  factory :inventory do
    warehouse
    product
    quantity { 100 }
  end

  factory :order do
    customer
    warehouse
    shipping_address { "1 Test Way" }
    shipping_latitude { 40.0 }
    shipping_longitude { -74.0 }
    status { "pending_payment" }
    total_cents { 1_000 }
    payment_idempotency_key { SecureRandom.uuid }
  end

  factory :line_item do
    order
    product
    quantity { 1 }
    unit_price_cents { 1_000 }
  end
end
