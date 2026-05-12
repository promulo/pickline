# frozen_string_literal: true

puts "Seeding database..."

[ LineItem, Order, Inventory, Warehouse, Product, Customer ].each(&:delete_all)

customers = [
  { email: "alice@example.com", name: "Alice Adams" },
  { email: "bob@example.com", name: "Bob Brown" },
  { email: "carla@example.com", name: "Carla Costa" }
].map { |attrs| Customer.create!(attrs) }

products = [
  { sku: "WIDGET-A", name: "Standard Widget", price_cents: 1_500 },
  { sku: "WIDGET-B", name: "Premium Widget", price_cents: 3_200 },
  { sku: "GADGET-1", name: "Smart Gadget",   price_cents: 4_900 },
  { sku: "GADGET-2", name: "Pro Gadget",     price_cents: 8_900 },
  { sku: "CABLE-USB", name: "USB-C Cable",   price_cents: 1_200 }
].map { |attrs| Product.create!(attrs) }

warehouses = [
  { name: "NYC DC",        address: "350 5th Ave, New York, NY",        latitude:  40.748817, longitude:  -73.985428 },
  { name: "Bay Area DC",   address: "1 Hacker Way, Menlo Park, CA",     latitude:  37.484787, longitude: -122.148274 },
  { name: "Berlin DC",     address: "Brandenburger Tor, Berlin",        latitude:  52.516275, longitude:   13.377704 },
  { name: "São Paulo DC",  address: "Avenida Paulista, São Paulo",      latitude: -23.561414, longitude:  -46.655881 }
].map { |attrs| Warehouse.create!(attrs) }

products.each { |p| Inventory.create!(warehouse: warehouses[0], product: p, quantity: 100) }

products.reject { |p| p.sku == "CABLE-USB" }.each do |p|
  Inventory.create!(warehouse: warehouses[1], product: p, quantity: 50)
end

products.each do |p|
  qty = p.sku == "GADGET-2" ? 2 : 75
  Inventory.create!(warehouse: warehouses[2], product: p, quantity: qty)
end

products.select { |p| %w[WIDGET-A CABLE-USB].include?(p.sku) }.each do |p|
  Inventory.create!(warehouse: warehouses[3], product: p, quantity: 200)
end

puts "  customers:  #{Customer.count}"
puts "  products:   #{Product.count}"
puts "  warehouses: #{Warehouse.count}"
puts "  inventory rows: #{Inventory.count}"

puts <<~EXAMPLE

  Sample request:

    curl -X POST http://localhost:3000/orders \\
      -H "Content-Type: application/json" \\
      -d '{
        "customer_id": #{customers.first.id},
        "shipping_address": "350 5th Ave, New York, NY",
        "card_number": "4242424242424242",
        "items": [
          { "product_id": #{products[0].id}, "quantity": 2 },
          { "product_id": #{products[2].id}, "quantity": 1 }
        ]
      }'
EXAMPLE
