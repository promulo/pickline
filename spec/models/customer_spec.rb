# frozen_string_literal: true

require "rails_helper"

RSpec.describe Customer, type: :model do
  describe "associations" do
    it { is_expected.to have_many(:orders).dependent(:restrict_with_exception) }
  end

  describe "validations" do
    subject { build(:customer) }

    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_uniqueness_of(:email) }
    it { is_expected.to allow_value("alice@example.com").for(:email) }
    it { is_expected.not_to allow_value("not-an-email").for(:email) }
  end
end
