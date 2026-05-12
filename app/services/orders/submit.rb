# frozen_string_literal: true

module Orders
  class Submit
    class InsufficientStock < StandardError; end
    class NoEligibleWarehouse < StandardError; end

    class PaymentDeclined < StandardError
      attr_reader :order, :payment_result

      def initialize(order, payment_result)
        @order = order
        @payment_result = payment_result
        super("payment declined")
      end
    end

    class PaymentUnavailable < StandardError
      attr_reader :order

      def initialize(order, cause_message)
        @order = order
        super(cause_message)
      end
    end

    def self.call(...)
      new(...).call
    end

    def initialize(customer:, shipping_address:, product_quantities:, coords:, card_number:, idempotency_key: nil)
      @customer = customer
      @shipping_address = shipping_address
      @product_quantities = product_quantities
      @coords = coords
      @card_number = card_number
      @idempotency_key = idempotency_key
    end

    def call
      @order = reserve!
      payment_result = charge_payment(order)

      if payment_result.success?
        confirm!(order, payment_result)

        order
      else
        compensate!(order, payment_result)

        raise PaymentDeclined.new(order, payment_result)
      end
    rescue PaymentClient::PaymentError => e
      # Charge outcome is unknown. Leave the order pending for reconciliation —
      # compensating now risks selling the same stock twice.
      Rails.logger.error("[Orders::Submit] payment client error: #{e.message}")
      raise PaymentUnavailable.new(order, e.message)
    end

    private

    attr_reader :customer, :shipping_address, :product_quantities, :coords, :card_number, :idempotency_key, :order

    def reserve!
      ActiveRecord::Base.transaction do
        warehouse = Warehouses::Select.call(
          product_quantities: product_quantities,
          shipping_latitude: coords.latitude,
          shipping_longitude: coords.longitude,
        )
        raise NoEligibleWarehouse unless warehouse

        inventories = Inventory
          .where(warehouse_id: warehouse.id, product_id: product_quantities.keys.map(&:id))
          .order(:product_id)
          .lock("FOR UPDATE")
          .index_by(&:product_id)

        # Re-verify under lock: stock may have changed since the selector's read.
        product_quantities.each do |product, qty|
          inv = inventories[product.id]
          raise InsufficientStock if inv.nil? || inv.quantity < qty
        end

        product_quantities.each do |product, qty|
          inventories[product.id].update!(quantity: inventories[product.id].quantity - qty)
        end

        total_cents = product_quantities.sum { |product, qty| product.price_cents * qty }

        order = Order.new(
          customer: customer,
          warehouse: warehouse,
          shipping_address: shipping_address,
          shipping_latitude: coords.latitude,
          shipping_longitude: coords.longitude,
          status: "pending_payment",
          total_cents: total_cents,
          payment_idempotency_key: SecureRandom.uuid,
          request_idempotency_key: idempotency_key,
        )

        # Build line items inline so parent and children are persisted together.
        # For orders with a large number of line items, switch to e.g. insert_all.
        product_quantities.each do |product, qty|
          order.line_items.build(product: product, quantity: qty, unit_price_cents: product.price_cents)
        end

        order.save!
        order
      end
    end

    def charge_payment(order)
      PaymentClient.charge(
        card_number: card_number,
        amount_cents: order.total_cents,
        description: "Order ##{order.id}",
        idempotency_key: order.payment_idempotency_key,
      )
    end

    def confirm!(order, payment_result)
      order.update!(
        status: "paid",
        payment_transaction_id: payment_result.transaction_id,
        paid_at: Time.current,
      )
    end

    def compensate!(order, payment_result)
      ActiveRecord::Base.transaction do
        quantities_by_product = order.line_items.each_with_object({}) do |li, h|
          h[li.product_id] = li.quantity
        end

        Inventory
          .where(warehouse_id: order.warehouse_id, product_id: quantities_by_product.keys)
          .order(:product_id)
          .lock("FOR UPDATE")
          .each do |inv|
            inv.update!(quantity: inv.quantity + quantities_by_product.fetch(inv.product_id))
          end

        order.update!(
          status: "payment_failed",
          payment_error_code: payment_result.error_code,
          payment_error_message: payment_result.error_message,
        )
      end
    end
  end
end
