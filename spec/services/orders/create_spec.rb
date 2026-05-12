# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::Create do
  let(:customer) { create(:customer) }
  let(:product_a) { create(:product, sku: "A", price_cents: 1_500) }
  let(:product_b) { create(:product, sku: "B", price_cents: 2_500) }
  let(:warehouse) { create(:warehouse, latitude: 40.75, longitude: -74.0) }

  let(:items) do
    [
      { product_id: product_a.id, quantity: 2 },
      { product_id: product_b.id, quantity: 1 }
    ]
  end

  let(:shipping_address) { "350 5th Ave, New York, NY" }
  let(:successful_card) { "4242424242424242" }

  def stock_warehouse(wh, qty: 100)
    create(:inventory, warehouse: wh, product: product_a, quantity: qty)
    create(:inventory, warehouse: wh, product: product_b, quantity: qty)
  end

  describe ".call" do
    context "happy path" do
      before { stock_warehouse(warehouse) }

      it "returns a successful Result wrapping the persisted order" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
        )

        expect(result).to be_success
        expect(result.http_status).to eq(:created)
        expect(result.order).to be_a(Order)
        expect(result.order.status).to eq("paid")
      end

      it "aggregates quantities when the same product appears twice" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [
            { product_id: product_a.id, quantity: 1 },
            { product_id: product_a.id, quantity: 2 }
          ],
          card_number: successful_card,
        )

        expect(result).to be_success
        expect(result.order.line_items.count).to eq(1)
        expect(result.order.line_items.first.quantity).to eq(3)
      end
    end

    context "result mapping from Submit errors" do
      before { stock_warehouse(warehouse) }

      it "maps NoEligibleWarehouse to 422 no_eligible_warehouse" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [ { product_id: product_a.id, quantity: 10_000 } ],
          card_number: successful_card,
        )

        expect(result.http_status).to eq(:unprocessable_content)
        expect(result.error_code).to eq("no_eligible_warehouse")
      end

      it "maps PaymentDeclined to 402 with the provider's error code and the order" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: "4000000000000002",
        )

        expect(result.http_status).to eq(:payment_required)
        expect(result.error_code).to eq("card_declined")
        expect(result.order.status).to eq("payment_failed")
      end

      it "maps PaymentUnavailable to 503 with the pending order" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: "0000000000000000",
        )

        expect(result.http_status).to eq(:service_unavailable)
        expect(result.error_code).to eq("payment_unavailable")
        expect(result.order.status).to eq("pending_payment")
      end

      it "maps InsufficientStock to 409 when stock is claimed between selection and lock" do
        # Simulate the race: selector returns a warehouse, but the inventory
        # row is depleted before Submit#reserve! acquires its lock.
        allow(Warehouses::Select).to receive(:call).and_return(warehouse)
        Inventory.where(warehouse: warehouse).update_all(quantity: 0)

        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
        )

        expect(result.http_status).to eq(:conflict)
        expect(result.error_code).to eq("insufficient_stock")
        expect(result.order).to be_nil
      end

      it "maps GeocodingError to 422 geocoding_failed" do
        allow(GeocodingClient).to receive(:geocode)
          .and_raise(GeocodingClient::GeocodingError, "address could not be resolved")

        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
        )

        expect(result.http_status).to eq(:unprocessable_content)
        expect(result.error_code).to eq("geocoding_failed")
        expect(result.error_message).to eq("address could not be resolved")
        expect(result.order).to be_nil
      end
    end

    context "input validation" do
      it "returns 400 when items is empty" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [],
          card_number: successful_card,
        )
        expect(result.http_status).to eq(:bad_request)
        expect(result.error_code).to eq("invalid_input")
      end

      it "returns 400 when shipping_address is blank" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: "",
          items: items,
          card_number: successful_card,
        )
        expect(result.http_status).to eq(:bad_request)
      end

      it "returns 400 when card_number is blank" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: "",
        )
        expect(result.http_status).to eq(:bad_request)
      end

      it "returns 400 when quantity is zero or negative" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [ { product_id: product_a.id, quantity: 0 } ],
          card_number: successful_card,
        )
        expect(result.http_status).to eq(:bad_request)
      end

      it "returns 400 with the offending product_id when quantity is not an integer" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [ { product_id: product_a.id, quantity: "2" } ],
          card_number: successful_card,
        )

        expect(result.http_status).to eq(:bad_request)
        expect(result.error_code).to eq("invalid_input")
        expect(result.error_message).to include(product_a.id.to_s)
      end

      it "returns 400 when a product_id is unknown" do
        result = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: [ { product_id: 999_999, quantity: 1 } ],
          card_number: successful_card,
        )
        expect(result.error_code).to eq("invalid_input")
      end

      it "returns 404 when the customer is not found" do
        result = described_class.call(
          customer_id: 999_999,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
        )

        expect(result).not_to be_success
        expect(result.http_status).to eq(:not_found)
        expect(result.error_code).to eq("not_found")
        expect(result.order).to be_nil
      end

      it "does not create an order or hit downstream services when the customer is missing" do
        expect(GeocodingClient).not_to receive(:geocode)
        expect(PaymentClient).not_to receive(:charge)

        expect {
          described_class.call(
            customer_id: 999_999,
            shipping_address: shipping_address,
            items: items,
            card_number: successful_card,
          )
        }.not_to change(Order, :count)
      end
    end

    context "idempotency" do
      before { stock_warehouse(warehouse) }

      let(:key) { SecureRandom.uuid }

      it "returns the original successful response on replay" do
        first = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
          idempotency_key: key,
        )

        second = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
          idempotency_key: key,
        )

        expect(second).to be_success
        expect(second.order.id).to eq(first.order.id)
      end

      it "does not create a duplicate order or re-decrement inventory on replay" do
        expect {
          2.times do
            described_class.call(
              customer_id: customer.id,
              shipping_address: shipping_address,
              items: items,
              card_number: successful_card,
              idempotency_key: key,
            )
          end
        }.to change(Order, :count).by(1)

        expect(Inventory.find_by(warehouse: warehouse, product: product_a).quantity).to eq(98)
      end

      it "replays a failed order with the same 402 and error code" do
        first = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: "4000000000000002",
          idempotency_key: key,
        )

        second = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: "4000000000000002",
          idempotency_key: key,
        )

        expect(first.http_status).to eq(:payment_required)
        expect(second.http_status).to eq(:payment_required)
        expect(second.error_code).to eq(first.error_code)
        expect(second.order.id).to eq(first.order.id)
      end

      it "scopes keys by customer so two customers can reuse the same key" do
        other_customer = create(:customer)

        first = described_class.call(
          customer_id: customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
          idempotency_key: key,
        )

        second = described_class.call(
          customer_id: other_customer.id,
          shipping_address: shipping_address,
          items: items,
          card_number: successful_card,
          idempotency_key: key,
        )

        expect(second).to be_success
        expect(second.order.id).not_to eq(first.order.id)
        expect(second.order.customer_id).to eq(other_customer.id)
      end
    end
  end
end
