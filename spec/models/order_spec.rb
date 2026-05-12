# frozen_string_literal: true

require "rails_helper"

RSpec.describe Order, type: :model do
  describe "associations" do
    it { is_expected.to belong_to(:customer) }
    it { is_expected.to belong_to(:warehouse) }
    it { is_expected.to have_many(:line_items).dependent(:destroy) }
    it { is_expected.to have_many(:products).through(:line_items) }
  end

  describe "validations" do
    subject { build(:order) }

    it { is_expected.to validate_presence_of(:shipping_address) }
    it { is_expected.to validate_presence_of(:shipping_latitude) }
    it { is_expected.to validate_presence_of(:shipping_longitude) }
    it { is_expected.to validate_presence_of(:payment_idempotency_key) }
    it { is_expected.to validate_uniqueness_of(:payment_idempotency_key) }
    it { is_expected.to validate_uniqueness_of(:request_idempotency_key).scoped_to(:customer_id).allow_nil }
    it { is_expected.to validate_numericality_of(:total_cents).only_integer.is_greater_than_or_equal_to(0) }
  end

  describe "status enum" do
    it { is_expected.to define_enum_for(:status).with_values(pending_payment: "pending_payment", paid: "paid", payment_failed: "payment_failed").backed_by_column_of_type(:string) }
  end
end
