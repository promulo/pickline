# frozen_string_literal: true

class Product < ApplicationRecord
  has_many :inventories, dependent: :restrict_with_exception
  has_many :warehouses, through: :inventories
  has_many :line_items, dependent: :restrict_with_exception

  validates :sku, presence: true, uniqueness: true
  validates :name, presence: true
  validates :price_cents, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
end
