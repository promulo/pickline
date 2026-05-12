# frozen_string_literal: true

require "rails_helper"

RSpec.describe Warehouses::Select do
  describe ".call" do
    let(:product_a) { create(:product) }
    let(:product_b) { create(:product) }

    let(:ship_lat) { 40.7 }
    let(:ship_lng) { -74.0 }

    context "with no eligible warehouses" do
      it "returns nil when no warehouse stocks the products" do
        result = described_class.call(
          product_quantities: { product_a => 1 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to be_nil
      end

      it "returns nil when warehouses stock only some products" do
        wh = create(:warehouse)
        create(:inventory, warehouse: wh, product: product_a, quantity: 10)

        result = described_class.call(
          product_quantities: { product_a => 1, product_b => 1 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to be_nil
      end

      it "returns nil when a warehouse has products but insufficient quantity" do
        wh = create(:warehouse)
        create(:inventory, warehouse: wh, product: product_a, quantity: 1)

        result = described_class.call(
          product_quantities: { product_a => 5 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to be_nil
      end
    end

    context "with one eligible warehouse" do
      it "returns it" do
        wh = create(:warehouse, latitude: 40.75, longitude: -74.0)
        create(:inventory, warehouse: wh, product: product_a, quantity: 10)

        result = described_class.call(
          product_quantities: { product_a => 1 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to eq(wh)
      end
    end

    context "with multiple eligible warehouses" do
      it "returns the closest one to the shipping coordinates" do
        near = create(:warehouse, name: "Near", latitude: 40.75, longitude: -74.0)
        far  = create(:warehouse, name: "Far",  latitude: 52.5,  longitude:  13.4)
        [ near, far ].each do |wh|
          create(:inventory, warehouse: wh, product: product_a, quantity: 10)
          create(:inventory, warehouse: wh, product: product_b, quantity: 10)
        end

        result = described_class.call(
          product_quantities: { product_a => 1, product_b => 1 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to eq(near)
      end

      it "excludes warehouses missing any product" do
        full = create(:warehouse, name: "Full", latitude: 50.0, longitude: 10.0)
        create(:inventory, warehouse: full, product: product_a, quantity: 10)
        create(:inventory, warehouse: full, product: product_b, quantity: 10)

        partial = create(:warehouse, name: "Partial", latitude: 40.75, longitude: -74.0)
        create(:inventory, warehouse: partial, product: product_a, quantity: 10)

        result = described_class.call(
          product_quantities: { product_a => 1, product_b => 1 },
          shipping_latitude: ship_lat,
          shipping_longitude: ship_lng,
        )
        expect(result).to eq(full)
      end

      it "picks the regionally nearer warehouse when both are domestic" do
        nyc = create(:warehouse, name: "NYC", latitude: 40.7128, longitude: -74.0060)
        chicago = create(:warehouse, name: "Chicago", latitude: 41.8781, longitude: -87.6298)
        [ nyc, chicago ].each do |wh|
          create(:inventory, warehouse: wh, product: product_a, quantity: 10)
        end

        from_philly = described_class.call(
          product_quantities: { product_a => 1 },
          shipping_latitude: 39.9526,
          shipping_longitude: -75.1652,
        )
        from_detroit = described_class.call(
          product_quantities: { product_a => 1 },
          shipping_latitude: 42.3314,
          shipping_longitude: -83.0458,
        )

        expect(from_philly).to eq(nyc)
        expect(from_detroit).to eq(chicago)
      end
    end
  end
end
