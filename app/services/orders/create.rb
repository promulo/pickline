# frozen_string_literal: true

module Orders
  class Create
    class InvalidInput < StandardError; end

    def self.call(...)
      new(...).call
    end

    def initialize(customer_id:, shipping_address:, items:, card_number:, idempotency_key: nil)
      @customer_id = customer_id
      @shipping_address = shipping_address
      @items = normalize_items(items)
      @card_number = card_number
      @idempotency_key = idempotency_key.presence
    end

    def call
      if (replay = replay_for_idempotency_key)
        return replay
      end

      validate_input!

      customer = Customer.find(customer_id)
      product_quantities = load_product_quantities
      coords = GeocodingClient.geocode(shipping_address)

      order = Orders::Submit.call(
        customer: customer,
        shipping_address: shipping_address,
        product_quantities: product_quantities,
        coords: coords,
        card_number: card_number,
        idempotency_key: idempotency_key,
      )

      Result.success(order: order)
    rescue StandardError => e
      result_for_error(e)
    end

    private

    attr_reader :customer_id, :shipping_address, :items, :card_number, :idempotency_key

    def result_for_error(error)
      case error
      when InvalidInput, ActiveRecord::RecordInvalid
        Result.failure(error_code: "invalid_input", error_message: error.message, http_status: :bad_request)
      when ActiveRecord::RecordNotFound
        Result.failure(error_code: "not_found", error_message: error.message, http_status: :not_found)
      when Submit::NoEligibleWarehouse
        Result.failure(
          error_code: "no_eligible_warehouse",
          error_message: "No warehouse can fulfill the requested items.",
          http_status: :unprocessable_content,
        )
      when Submit::InsufficientStock
        Result.failure(
          error_code: "insufficient_stock",
          error_message: "Inventory changed between selection and reservation. Please retry.",
          http_status: :conflict,
        )
      when GeocodingClient::GeocodingError
        Result.failure(
          error_code: "geocoding_failed",
          error_message: error.message,
          http_status: :unprocessable_content,
        )
      when Submit::PaymentDeclined
        Result.failure(
          order: error.order,
          error_code: error.payment_result.error_code || "payment_failed",
          error_message: error.payment_result.error_message || "Payment could not be processed.",
          http_status: :payment_required,
        )
      when Submit::PaymentUnavailable
        Result.failure(
          order: error.order,
          error_code: "payment_unavailable",
          error_message: "Payment provider unavailable. Order is pending reconciliation.",
          http_status: :service_unavailable,
        )
      else
        raise error
      end
    end

    def validate_input!
      raise InvalidInput, "items must be a non-empty array" if !items.is_a?(Array) || items.empty?
      raise InvalidInput, "shipping_address required" if shipping_address.to_s.strip.empty?
      raise InvalidInput, "card_number required" if card_number.to_s.strip.empty?
      raise InvalidInput, "customer_id required" if customer_id.blank?

      items.each do |item|
        pid = item[:product_id]
        qty = item[:quantity]
        raise InvalidInput, "each item needs product_id and quantity" if pid.blank? || qty.blank?
        unless qty.is_a?(Integer) && qty.positive?
          raise InvalidInput, "quantity for product_id #{pid} must be a positive integer"
        end
      end
    end

    def normalize_items(items)
      return items unless items.is_a?(Array)

      items.map { |item| item.respond_to?(:with_indifferent_access) ? item.with_indifferent_access : item }
    end

    def load_product_quantities
      product_ids = items.map { |i| i[:product_id] }.uniq
      products = Product.where(id: product_ids).index_by(&:id)

      missing = product_ids - products.keys
      raise InvalidInput, "unknown product ids: #{missing.join(", ")}" if missing.any?

      items.each_with_object(Hash.new(0)) do |item, quantities|
        quantities[products[item[:product_id]]] += item[:quantity]
      end
    end

    # Returns the original Result for a prior call with the same idempotency
    # key (scoped by customer), or nil if there's no prior record.
    def replay_for_idempotency_key
      return nil if idempotency_key.nil? || customer_id.blank?

      order = Order.find_by(customer_id: customer_id, request_idempotency_key: idempotency_key)
      return nil unless order

      case order.status
      when "paid"
        Result.success(order: order)
      when "payment_failed"
        Result.failure(
          order: order,
          error_code: order.payment_error_code || "payment_failed",
          error_message: order.payment_error_message || "Payment could not be processed.",
          http_status: :payment_required,
        )
      when "pending_payment"
        Result.failure(
          order: order,
          error_code: "payment_unavailable",
          error_message: "Payment provider unavailable. Order is pending reconciliation.",
          http_status: :service_unavailable,
        )
      end
    end
  end
end
