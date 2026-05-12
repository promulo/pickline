# frozen_string_literal: true

module Warehouses
  class Select
    EARTH_RADIUS_KM = 6371.0

    def self.call(...)
      new(...).call
    end

    def initialize(product_quantities:, shipping_latitude:, shipping_longitude:)
      @product_quantities = product_quantities
      @shipping_latitude = shipping_latitude.to_f
      @shipping_longitude = shipping_longitude.to_f
    end

    def call
      return nil if product_quantities.empty?

      eligible = eligible_warehouses
      return nil if eligible.empty?

      eligible.min_by { |w| distance_km_to(w) }
    end

    private

    attr_reader :product_quantities, :shipping_latitude, :shipping_longitude

    def eligible_warehouses
      product_ids = product_quantities.keys.map(&:id)

      inventories_by_warehouse = Inventory
        .where(product_id: product_ids)
        .where("quantity > 0")
        .group_by(&:warehouse_id)

      eligible_warehouse_ids = inventories_by_warehouse.filter_map do |warehouse_id, invs|
        inv_by_product = invs.index_by(&:product_id)
        has_all = product_quantities.all? do |product, qty|
          inv = inv_by_product[product.id]
          inv && inv.quantity >= qty
        end

        warehouse_id if has_all
      end

      Warehouse.where(id: eligible_warehouse_ids).to_a
    end

    def distance_km_to(warehouse)
      distance_between(
        shipping_latitude, shipping_longitude,
        warehouse.latitude.to_f, warehouse.longitude.to_f,
      )
    end

    # Great-circle distance between two lat/lng points, in kilometers.
    def distance_between(lat1, lon1, lat2, lon2)
      rad = Math::PI / 180.0
      dlat = (lat2 - lat1) * rad
      dlon = (lon2 - lon1) * rad
      a = (Math.sin(dlat / 2)**2) + Math.cos(lat1 * rad) * Math.cos(lat2 * rad) * (Math.sin(dlon / 2)**2)
      c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a))
      EARTH_RADIUS_KM * c
    end
  end
end
