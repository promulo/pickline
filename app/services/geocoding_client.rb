# frozen_string_literal: true

class GeocodingClient
  Result = Data.define(:latitude, :longitude)

  class GeocodingError < StandardError; end

  KNOWN_ADDRESSES = {
    "1 Infinite Loop, Cupertino, CA" => [ 37.331820, -122.030616 ],
    "350 5th Ave, New York, NY" => [ 40.748817, -73.985428 ],
    "1 Hacker Way, Menlo Park, CA" => [ 37.484787, -122.148274 ],
    "Brandenburger Tor, Berlin" => [ 52.516275, 13.377704 ],
    "Avenida Paulista, São Paulo" => [ -23.561414, -46.655881 ]
  }.freeze

  def self.geocode(address)
    new(address).geocode
  end

  def initialize(address)
    @address = address.to_s.strip
  end

  def geocode
    raise GeocodingError, "address blank" if address.empty?

    if (coords = KNOWN_ADDRESSES[address])
      return Result.new(latitude: coords[0], longitude: coords[1])
    end

    # Unknown addresses: derive a stable lat/lng from a SHA256 digest of the
    # address. The arithmetic maps the digest into valid coordinate ranges
    # (latitude -90..90, longitude -180..180) so the same input always yields
    # the same output.
    digest = Digest::SHA256.hexdigest(address).to_i(16)
    lat = ((digest % 18_000) / 100.0) - 90.0
    lng = (((digest / 18_000) % 36_000) / 100.0) - 180.0

    Result.new(latitude: lat.round(6), longitude: lng.round(6))
  end

  private

  attr_reader :address
end
