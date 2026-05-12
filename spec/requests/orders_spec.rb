# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /orders", type: :request do
  let(:customer) { create(:customer) }
  let(:product) { create(:product, price_cents: 1_500) }
  let(:warehouse) { create(:warehouse, latitude: 40.748, longitude: -73.985) }

  before do
    create(:inventory, warehouse: warehouse, product: product, quantity: 50)
  end

  let(:valid_payload) do
    {
      customer_id: customer.id,
      shipping_address: "350 5th Ave, New York, NY",
      card_number: "4242424242424242",
      items: [ { product_id: product.id, quantity: 2 } ]
    }
  end

  it "returns 201 with the serialized order on success" do
    post "/orders", params: valid_payload, as: :json

    expect(response).to have_http_status(:created)
    body = JSON.parse(response.body)
    expect(body["status"]).to eq("paid")
    expect(body["total_cents"]).to eq(3_000)
    expect(body["customer"]["id"]).to eq(customer.id)
    expect(body["warehouse"]["id"]).to eq(warehouse.id)
    expect(body["line_items"].size).to eq(1)
    expect(body["payment_transaction_id"]).to be_present
  end

  it "returns 422 when no warehouse can fulfill" do
    Inventory.delete_all
    post "/orders", params: valid_payload, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(JSON.parse(response.body)["error"]["code"]).to eq("no_eligible_warehouse")
  end

  it "returns 402 when payment is declined and includes the order in the body" do
    post "/orders",
      params: valid_payload.merge(card_number: "4000000000000002"),
      as: :json

    expect(response).to have_http_status(:payment_required)
    body = JSON.parse(response.body)
    expect(body["error"]["code"]).to eq("card_declined")
    expect(body["order"]).to be_present
    expect(body["order"]["status"]).to eq("payment_failed")
  end

  it "returns 503 when the payment provider is unreachable and leaves the order pending" do
    post "/orders",
      params: valid_payload.merge(card_number: "0000000000000000"),
      as: :json

    expect(response).to have_http_status(:service_unavailable)
    body = JSON.parse(response.body)
    expect(body["error"]["code"]).to eq("payment_unavailable")
    expect(body["order"]["status"]).to eq("pending_payment")
  end

  it "returns 400 on invalid input" do
    post "/orders", params: valid_payload.merge(items: []), as: :json

    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)["error"]["code"]).to eq("invalid_input")
  end

  it "returns 404 when the customer does not exist" do
    post "/orders", params: valid_payload.merge(customer_id: 999_999), as: :json

    expect(response).to have_http_status(:not_found)
    body = JSON.parse(response.body)
    expect(body["error"]["code"]).to eq("not_found")
    expect(body["order"]).to be_nil
  end

  it "returns 409 when stock is claimed between selection and lock acquisition" do
    allow(Warehouses::Select).to receive(:call).and_return(warehouse)
    Inventory.where(warehouse: warehouse).update_all(quantity: 0)

    post "/orders", params: valid_payload, as: :json

    expect(response).to have_http_status(:conflict)
    expect(JSON.parse(response.body)["error"]["code"]).to eq("insufficient_stock")
  end

  it "returns 422 when the address cannot be geocoded" do
    allow(GeocodingClient).to receive(:geocode)
      .and_raise(GeocodingClient::GeocodingError, "address could not be resolved")

    post "/orders", params: valid_payload, as: :json

    expect(response).to have_http_status(:unprocessable_content)
    expect(JSON.parse(response.body)["error"]["code"]).to eq("geocoding_failed")
  end

  it "honors the Idempotency-Key header on retries" do
    key = SecureRandom.uuid

    post "/orders", params: valid_payload, headers: { "Idempotency-Key" => key }, as: :json
    first_id = JSON.parse(response.body)["id"]
    expect(response).to have_http_status(:created)

    post "/orders", params: valid_payload, headers: { "Idempotency-Key" => key }, as: :json
    second_id = JSON.parse(response.body)["id"]

    expect(second_id).to eq(first_id)
    expect(Order.count).to eq(1)
  end
end
