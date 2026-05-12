# frozen_string_literal: true

require "rails_helper"

RSpec.describe GeocodingClient do
  describe ".geocode" do
    it "returns known coordinates for a known address" do
      result = described_class.geocode("350 5th Ave, New York, NY")
      expect(result.latitude).to eq(40.748817)
      expect(result.longitude).to eq(-73.985428)
    end

    it "returns deterministic coordinates for an unknown address" do
      r1 = described_class.geocode("123 Made Up St")
      r2 = described_class.geocode("123 Made Up St")
      expect(r1.latitude).to eq(r2.latitude)
      expect(r1.longitude).to eq(r2.longitude)
    end

    it "returns coordinates within valid ranges" do
      result = described_class.geocode("123 Made Up St")
      expect(result.latitude).to be_between(-90, 90)
      expect(result.longitude).to be_between(-180, 180)
    end

    it "raises GeocodingError on a blank address" do
      expect { described_class.geocode("") }.to raise_error(GeocodingClient::GeocodingError)
      expect { described_class.geocode("   ") }.to raise_error(GeocodingClient::GeocodingError)
    end
  end
end
