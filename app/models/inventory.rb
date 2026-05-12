# frozen_string_literal: true

class Inventory < ApplicationRecord
  belongs_to :warehouse
  belongs_to :product

  validates :warehouse_id, uniqueness: { scope: :product_id }
  validates :quantity, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
