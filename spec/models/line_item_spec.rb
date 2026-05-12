# frozen_string_literal: true

require "rails_helper"

RSpec.describe LineItem, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:order) }
    it { is_expected.to belong_to(:product) }
  end

  describe "validations" do
    it { is_expected.to validate_numericality_of(:quantity).only_integer.is_greater_than(0) }
    it { is_expected.to validate_numericality_of(:unit_price_cents).only_integer.is_greater_than_or_equal_to(0) }
  end

  describe "#subtotal_cents" do
    it "multiplies quantity by unit_price_cents" do
      line_item = build(:line_item, quantity: 3, unit_price_cents: 1_500)
      expect(line_item.subtotal_cents).to eq(4_500)
    end
  end
end
