# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::Submit do
  let(:customer) { create(:customer) }
  let(:product_a) { create(:product, sku: "A", price_cents: 1_500) }
  let(:product_b) { create(:product, sku: "B", price_cents: 2_500) }
  let(:warehouse) { create(:warehouse, latitude: 40.75, longitude: -74.0) }
  let(:product_quantities) { { product_a => 2, product_b => 1 } }
  let(:coords) { GeocodingClient::Result.new(latitude: 40.748817, longitude: -73.985428) }
  let(:shipping_address) { "350 5th Ave, New York, NY" }
  let(:successful_card) { "4242424242424242" }
  let(:declined_card) { "4000000000000002" }
  let(:network_failure_card) { "0000000000000000" }

  def stock_warehouse(wh, qty: 100)
    create(:inventory, warehouse: wh, product: product_a, quantity: qty)
    create(:inventory, warehouse: wh, product: product_b, quantity: qty)
  end

  def place_order(card_number: successful_card, quantities: product_quantities)
    described_class.call(
      customer: customer,
      shipping_address: shipping_address,
      product_quantities: quantities,
      coords: coords,
      card_number: card_number,
    )
  end

  describe ".call" do
    context "happy path" do
      before { stock_warehouse(warehouse) }

      it "persists the order in paid state with a transaction id" do
        order = place_order

        expect(order).to be_a(Order)
        expect(order.status).to eq("paid")
        expect(order.payment_transaction_id).to be_present
        expect(order.paid_at).to be_present
      end

      it "calculates the total from product prices and quantities" do
        order = place_order
        expect(order.total_cents).to eq(5_500)
      end

      it "decrements inventory by the ordered quantities" do
        expect { place_order }
          .to change { Inventory.find_by(warehouse: warehouse, product: product_a).quantity }.by(-2)
          .and change { Inventory.find_by(warehouse: warehouse, product: product_b).quantity }.by(-1)
      end

      it "persists line items with snapshotted unit prices" do
        order = place_order

        line_items = order.line_items.order(:id)
        expect(line_items.size).to eq(2)
        expect(line_items.map(&:unit_price_cents)).to contain_exactly(1_500, 2_500)
      end
    end

    context "when no warehouse can fulfill the order" do
      it "raises NoEligibleWarehouse and does not persist anything" do
        expect { place_order }.to raise_error(Orders::Submit::NoEligibleWarehouse)
        expect(Order.count).to eq(0)
      end

      it "raises NoEligibleWarehouse when a warehouse has insufficient stock" do
        create(:inventory, warehouse: warehouse, product: product_a, quantity: 1)
        create(:inventory, warehouse: warehouse, product: product_b, quantity: 1)

        expect {
          place_order(quantities: { product_a => 5 })
        }.to raise_error(Orders::Submit::NoEligibleWarehouse)
      end
    end

    context "when stock is depleted between selection and lock acquisition" do
      it "raises InsufficientStock and does not persist an order" do
        stock_warehouse(warehouse)
        allow(Warehouses::Select).to receive(:call).and_return(warehouse)
        Inventory.where(warehouse: warehouse).update_all(quantity: 0)

        expect { place_order }
          .to raise_error(Orders::Submit::InsufficientStock)
        expect(Order.count).to eq(0)
      end
    end

    context "when the payment is declined" do
      before { stock_warehouse(warehouse) }

      it "raises PaymentDeclined carrying the order and payment result" do
        expect { place_order(card_number: declined_card) }
          .to raise_error(Orders::Submit::PaymentDeclined) do |error|
            expect(error.order).to be_a(Order)
            expect(error.order.status).to eq("payment_failed")
            expect(error.payment_result.error_code).to eq("card_declined")
          end
      end

      it "restores inventory and persists the error on the order" do
        a_before = Inventory.find_by(warehouse: warehouse, product: product_a).quantity
        b_before = Inventory.find_by(warehouse: warehouse, product: product_b).quantity

        expect { place_order(card_number: declined_card) }
          .to raise_error(Orders::Submit::PaymentDeclined)

        expect(Inventory.find_by(warehouse: warehouse, product: product_a).quantity).to eq(a_before)
        expect(Inventory.find_by(warehouse: warehouse, product: product_b).quantity).to eq(b_before)

        order = Order.last
        expect(order.payment_error_code).to eq("card_declined")
        expect(order.payment_error_message).to eq("Card was declined.")
      end
    end

    context "when the payment provider is unreachable" do
      before { stock_warehouse(warehouse) }

      it "raises PaymentUnavailable carrying the pending order" do
        expect { place_order(card_number: network_failure_card) }
          .to raise_error(Orders::Submit::PaymentUnavailable) do |error|
            expect(error.order).to be_a(Order)
            expect(error.order.status).to eq("pending_payment")
          end
      end

      it "does not compensate (inventory stays decremented)" do
        a_before = Inventory.find_by(warehouse: warehouse, product: product_a).quantity

        expect { place_order(card_number: network_failure_card) }
          .to raise_error(Orders::Submit::PaymentUnavailable)

        expect(Inventory.find_by(warehouse: warehouse, product: product_a).quantity).to eq(a_before - 2)
      end
    end

    context "warehouse selection across multiple eligible warehouses" do
      it "picks the closest warehouse to the shipping address" do
        far = create(:warehouse, name: "Far", latitude: -23.561, longitude: -46.656)
        near = create(:warehouse, name: "Near", latitude: 40.748, longitude: -73.985)
        [ far, near ].each { |wh| stock_warehouse(wh) }

        order = place_order
        expect(order.warehouse).to eq(near)
      end
    end
  end
end
