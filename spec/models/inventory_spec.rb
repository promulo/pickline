# frozen_string_literal: true

require "rails_helper"

RSpec.describe Inventory, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:warehouse) }
    it { is_expected.to belong_to(:product) }
  end

  describe "validations" do
    subject { build(:inventory) }

    it { is_expected.to validate_uniqueness_of(:warehouse_id).scoped_to(:product_id) }
    it { is_expected.to validate_numericality_of(:quantity).only_integer.is_greater_than_or_equal_to(0) }
  end
end
