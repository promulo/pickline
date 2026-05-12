# frozen_string_literal: true

require "rails_helper"

RSpec.describe PaymentClient do
  let(:base_args) do
    {
      amount_cents: 1_000,
      description: "Order #1",
      idempotency_key: "key-abc"
    }
  end

  describe ".charge" do
    it "returns a successful Result for a valid card" do
      result = described_class.charge(card_number: "4242424242424242", **base_args)
      expect(result).to be_success
      expect(result.transaction_id).to start_with("txn_")
    end

    it "returns a deterministic transaction id for the same idempotency key" do
      r1 = described_class.charge(card_number: "4242424242424242", **base_args)
      r2 = described_class.charge(card_number: "4242424242424242", **base_args)
      expect(r1.transaction_id).to eq(r2.transaction_id)
    end

    it "returns failure with card_declined for the test-declined card" do
      result = described_class.charge(card_number: "4000000000000002", **base_args)
      expect(result).not_to be_success
      expect(result.error_code).to eq("card_declined")
    end

    it "raises PaymentError on a simulated network failure (card starting with 0)" do
      expect {
        described_class.charge(card_number: "0000000000000000", **base_args)
      }.to raise_error(PaymentClient::PaymentError)
    end

    it "raises PaymentError when amount_cents is not positive" do
      expect {
        described_class.charge(card_number: "4242424242424242", **base_args.merge(amount_cents: 0))
      }.to raise_error(PaymentClient::PaymentError)
    end

    it "raises PaymentError when idempotency_key is blank" do
      expect {
        described_class.charge(card_number: "4242424242424242", **base_args.merge(idempotency_key: ""))
      }.to raise_error(PaymentClient::PaymentError)
    end
  end
end
