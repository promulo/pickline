# frozen_string_literal: true

require "rails_helper"

RSpec.describe Product, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:inventories).dependent(:restrict_with_exception) }
    it { is_expected.to have_many(:warehouses).through(:inventories) }
    it { is_expected.to have_many(:line_items).dependent(:restrict_with_exception) }
  end

  describe "validations" do
    subject { build(:product) }

    it { is_expected.to validate_presence_of(:sku) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:sku) }
    it { is_expected.to validate_numericality_of(:price_cents).only_integer.is_greater_than_or_equal_to(0) }
  end
end
