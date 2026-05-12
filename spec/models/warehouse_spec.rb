# frozen_string_literal: true

require "rails_helper"

RSpec.describe Warehouse, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:inventories).dependent(:restrict_with_exception) }
    it { is_expected.to have_many(:products).through(:inventories) }
    it { is_expected.to have_many(:orders).dependent(:restrict_with_exception) }
  end

  describe "validations" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_presence_of(:address) }
    it { is_expected.to validate_numericality_of(:latitude).is_greater_than_or_equal_to(-90).is_less_than_or_equal_to(90) }
    it { is_expected.to validate_numericality_of(:longitude).is_greater_than_or_equal_to(-180).is_less_than_or_equal_to(180) }
  end
end
