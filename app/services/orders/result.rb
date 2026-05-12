# frozen_string_literal: true

module Orders
  class Result
    attr_reader :order, :error_code, :error_message, :http_status

    def self.success(order:)
      new(success: true, order: order, http_status: :created)
    end

    def self.failure(error_code:, http_status:, error_message: nil, order: nil)
      new(
        success: false,
        order: order,
        error_code: error_code,
        error_message: error_message,
        http_status: http_status,
      )
    end

    def initialize(success:, http_status:, order: nil, error_code: nil, error_message: nil)
      @success = success
      @order = order
      @error_code = error_code
      @error_message = error_message
      @http_status = http_status
    end

    def success?
      @success
    end
  end
end
