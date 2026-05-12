# frozen_string_literal: true

class Warehouse < ApplicationRecord
  has_many :inventories, dependent: :restrict_with_exception
  has_many :products, through: :inventories
  has_many :orders, dependent: :restrict_with_exception

  validates :name, presence: true
  validates :address, presence: true
  validates :latitude, presence: true, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }
  validates :longitude, presence: true, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }
end
