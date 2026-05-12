# frozen_string_literal: true

class PaymentClient
  Result = Data.define(:success, :transaction_id, :error_code, :error_message) do
    def success?
      success
    end

    def failure?
      !success
    end
  end

  class PaymentError < StandardError; end

  DECLINED_CARDS = {
    "4000000000000002" => { code: "card_declined", message: "Card was declined." },
    "4000000000000119" => { code: "processing_error", message: "An error occurred while processing." }
  }.freeze

  def self.charge(card_number:, amount_cents:, description:, idempotency_key:)
    new(
      card_number: card_number,
      amount_cents: amount_cents,
      description: description,
      idempotency_key: idempotency_key,
    ).charge
  end

  def initialize(card_number:, amount_cents:, description:, idempotency_key:)
    @card_number = card_number.to_s.gsub(/\s+/, "")
    @amount_cents = amount_cents
    @description = description
    @idempotency_key = idempotency_key
  end

  def charge
    validate!

    if card_number.start_with?("0")
      raise PaymentError, "network error contacting payment provider"
    end

    if (failure = DECLINED_CARDS[card_number])
      return Result.new(
        success: false,
        transaction_id: nil,
        error_code: failure[:code],
        error_message: failure[:message],
      )
    end

    Result.new(success: true, transaction_id: generate_transaction_id, error_code: nil, error_message: nil)
  end

  private

  attr_reader :card_number, :amount_cents, :description, :idempotency_key

  def validate!
    raise PaymentError, "card_number blank" if card_number.empty?
    raise PaymentError, "amount_cents must be positive" unless amount_cents.is_a?(Integer) && amount_cents.positive?
    raise PaymentError, "idempotency_key blank" if idempotency_key.to_s.empty?
  end

  def generate_transaction_id
    "txn_#{Digest::SHA256.hexdigest(idempotency_key)[0, 24]}"
  end
end
