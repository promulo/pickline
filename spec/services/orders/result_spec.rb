# frozen_string_literal: true

require "rails_helper"

RSpec.describe Orders::Result do
  describe ".success" do
    it "builds a successful result with status :created" do
      order = build_stubbed(:order)
      result = described_class.success(order: order)

      expect(result).to be_success
      expect(result.order).to eq(order)
      expect(result.http_status).to eq(:created)
      expect(result.error_code).to be_nil
      expect(result.error_message).to be_nil
    end
  end

  describe ".failure" do
    it "builds a failure result with the given fields" do
      result = described_class.failure(
        error_code: "card_declined",
        error_message: "Card was declined.",
        http_status: :payment_required,
      )

      expect(result).not_to be_success
      expect(result.error_code).to eq("card_declined")
      expect(result.error_message).to eq("Card was declined.")
      expect(result.http_status).to eq(:payment_required)
      expect(result.order).to be_nil
    end

    it "accepts an optional order" do
      order = build_stubbed(:order)
      result = described_class.failure(
        order: order,
        error_code: "x",
        http_status: :conflict,
      )

      expect(result.order).to eq(order)
    end
  end
end
