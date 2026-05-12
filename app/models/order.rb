# frozen_string_literal: true

class Order < ApplicationRecord
  enum :status, {
    pending_payment: "pending_payment",
    paid: "paid",
    payment_failed: "payment_failed"
  }, validate: true

  belongs_to :customer
  belongs_to :warehouse
  has_many :line_items, dependent: :destroy
  has_many :products, through: :line_items

  validates :shipping_address, presence: true
  validates :shipping_latitude, presence: true
  validates :shipping_longitude, presence: true
  validates :total_cents, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :payment_idempotency_key, presence: true, uniqueness: true
  validates :request_idempotency_key, uniqueness: { scope: :customer_id }, allow_nil: true
end
