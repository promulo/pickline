# frozen_string_literal: true

class OrdersController < ApplicationController
  def create
    result = Orders::Create.call(
      customer_id: order_params[:customer_id],
      shipping_address: order_params[:shipping_address],
      items: order_params[:items],
      card_number: order_params[:card_number],
      idempotency_key: request.headers["Idempotency-Key"],
    )

    if result.success?
      render json: Orders::Serializer.new(result.order).as_json, status: result.http_status
    else
      body = { error: { code: result.error_code, message: result.error_message } }
      body[:order] = Orders::Serializer.new(result.order).as_json if result.order

      render json: body, status: result.http_status
    end
  end

  private

  def order_params
    params.permit(:customer_id, :shipping_address, :card_number, items: %i[product_id quantity])
  end
end
