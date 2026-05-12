# frozen_string_literal: true

module Orders
  class Serializer
    def initialize(order)
      @order = order
    end

    def as_json
      {
        id: @order.id,
        status: @order.status,
        customer: {
          id: @order.customer.id,
          name: @order.customer.name,
          email: @order.customer.email
        },
        warehouse: {
          id: @order.warehouse.id,
          name: @order.warehouse.name,
          address: @order.warehouse.address
        },
        shipping_address: @order.shipping_address,
        line_items: @order.line_items.includes(:product).map do |li|
          {
            product: { id: li.product.id, sku: li.product.sku, name: li.product.name },
            quantity: li.quantity,
            unit_price_cents: li.unit_price_cents,
            subtotal_cents: li.subtotal_cents
          }
        end,
        total_cents: @order.total_cents,
        payment_transaction_id: @order.payment_transaction_id,
        created_at: @order.created_at.iso8601,
        paid_at: @order.paid_at&.iso8601
      }
    end
  end
end
