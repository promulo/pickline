# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::Serializer do
  let(:customer) { create(:customer, name: "Test Customer", email: "test@example.com") }
  let(:warehouse) { create(:warehouse, name: "NYC DC", address: "350 5th Ave, New York, NY") }
  let(:product) { create(:product, sku: "WIDGET-A", name: "Standard Widget", price_cents: 1_500) }
  let(:order) do
    create(:order,
      customer: customer,
      warehouse: warehouse,
      shipping_address: "1 Test Way",
      total_cents: 3_000,
      status: "paid",
      payment_transaction_id: "txn_abc",
      paid_at: Time.utc(2026, 5, 11, 20, 0, 0),
    )
  end

  before do
    create(:line_item, order: order, product: product, quantity: 2, unit_price_cents: 1_500)
  end

  it "serializes the order with nested customer, warehouse, and line items" do
    payload = described_class.new(order).as_json

    expect(payload).to include(
      id: order.id,
      status: "paid",
      shipping_address: "1 Test Way",
      total_cents: 3_000,
      payment_transaction_id: "txn_abc",
    )
    expect(payload[:customer]).to eq(id: customer.id, name: "Test Customer", email: "test@example.com")
    expect(payload[:warehouse]).to eq(id: warehouse.id, name: "NYC DC", address: "350 5th Ave, New York, NY")
    expect(payload[:line_items]).to contain_exactly(
      product: { id: product.id, sku: "WIDGET-A", name: "Standard Widget" },
      quantity: 2,
      unit_price_cents: 1_500,
      subtotal_cents: 3_000,
    )
    expect(payload[:paid_at]).to eq("2026-05-11T20:00:00Z")
  end

  it "returns nil for paid_at when the order is not yet paid" do
    order.update!(status: "pending_payment", paid_at: nil)

    payload = described_class.new(order).as_json
    expect(payload[:paid_at]).to be_nil
  end
end
