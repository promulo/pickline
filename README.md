# Pickline

A backend service for placing orders in a single-warehouse fulfillment model.
The only endpoint is `POST /orders`. It reserves inventory from the closest
warehouse that can fulfill every requested item, charges the configured
payment provider, and returns the persisted order.

## Quick start

With Docker and Ruby 3.4.3 installed:

```bash
docker compose up -d        # PostgreSQL on :5432
bin/setup                   # bundle install, db:prepare, db:seed
bin/rails server            # API on http://localhost:3000
```

Place a test order in another terminal:

```bash
curl -X POST http://localhost:3000/orders \
  -H "Content-Type: application/json" \
  -d '{
    "customer_id": 1,
    "shipping_address": "350 5th Ave, New York, NY",
    "card_number": "4242424242424242",
    "items": [{ "product_id": 1, "quantity": 2 }]
  }'
```

## Stack

- Ruby 3.4.3, Rails 7.2 (API mode)
- PostgreSQL 16
- Puma, RSpec, FactoryBot, RuboCop (Rails Omakase)

## Setup

If you'd rather not use Docker, install PostgreSQL natively:

```bash
brew install postgresql@16
brew services start postgresql@16

createuser -s pickline
psql -d postgres -c "ALTER USER pickline WITH PASSWORD 'pickline';"
```

On Linux, use your package manager (`apt install postgresql-16` etc.) and
create the user equivalently. Then run `bin/setup` and `bin/rails server`
as shown above.

## API

### `POST /orders`

```bash
curl -X POST http://localhost:3000/orders \
  -H "Content-Type: application/json" \
  -d '{
    "customer_id": 1,
    "shipping_address": "350 5th Ave, New York, NY",
    "card_number": "4242424242424242",
    "items": [
      { "product_id": 1, "quantity": 2 },
      { "product_id": 3, "quantity": 1 }
    ]
  }'
```

For safe retries, send an `Idempotency-Key` header. Keys are scoped per
customer; replaying with the same key returns the original response without
re-charging or duplicating the order.

### Responses

`201 Created` on success returns the serialized order:

```json
{
  "id": 42,
  "status": "paid",
  "customer": { "id": 1, "name": "Alice Adams", "email": "alice@example.com" },
  "warehouse": { "id": 1, "name": "NYC DC", "address": "350 5th Ave, New York, NY" },
  "shipping_address": "350 5th Ave, New York, NY",
  "line_items": [
    {
      "product": { "id": 1, "sku": "WIDGET-A", "name": "Standard Widget" },
      "quantity": 2,
      "unit_price_cents": 1500,
      "subtotal_cents": 3000
    }
  ],
  "total_cents": 3000,
  "payment_transaction_id": "txn_...",
  "created_at": "2026-05-11T20:00:00Z",
  "paid_at": "2026-05-11T20:00:01Z"
}
```

Failures return `{ "error": { "code": ..., "message": ... } }`. When the
order was persisted before the failure (402, 503), the serialized order is
included next to the error.

| Status                      | Code                     | Cause                                                          |
|-----------------------------|--------------------------|----------------------------------------------------------------|
| `400 Bad Request`           | `invalid_input`          | Missing or malformed fields.                                   |
| `404 Not Found`             | `not_found`              | Customer doesn't exist.                                        |
| `402 Payment Required`      | `card_declined` / others | Payment was rejected. Inventory restored.                      |
| `409 Conflict`              | `insufficient_stock`     | Inventory changed mid-reservation; the client may retry.       |
| `422 Unprocessable Content` | `no_eligible_warehouse`  | No warehouse can fulfill every requested item.                 |
| `422 Unprocessable Content` | `geocoding_failed`       | Shipping address could not be resolved.                        |
| `503 Service Unavailable`   | `payment_unavailable`    | Payment provider unreachable; the order awaits reconciliation. |

### Test cards

`PaymentClient` is a mock. Behavior is determined by card number:

| Card                       | Behavior              |
|----------------------------|-----------------------|
| `4242424242424242`         | Success.              |
| `4000000000000002`         | Declined.             |
| `4000000000000119`         | Processing error.     |
| Anything starting with `0` | Network failure (503).|

## Data model

```mermaid
erDiagram
    CUSTOMER ||--o{ ORDER : places
    WAREHOUSE ||--o{ ORDER : fulfills
    WAREHOUSE ||--o{ INVENTORY : stocks
    PRODUCT ||--o{ INVENTORY : "stocked in"
    ORDER ||--|{ LINE_ITEM : contains
    PRODUCT ||--o{ LINE_ITEM : "appears as"

    CUSTOMER {
      bigint id PK
      string email UK
      string name
    }
    PRODUCT {
      bigint id PK
      string sku UK
      string name
      integer price_cents
    }
    WAREHOUSE {
      bigint id PK
      string name
      string address
      decimal latitude
      decimal longitude
    }
    INVENTORY {
      bigint id PK
      bigint warehouse_id FK
      bigint product_id FK
      integer quantity
    }
    ORDER {
      bigint id PK
      bigint customer_id FK
      bigint warehouse_id FK
      string status
      integer total_cents
      string payment_idempotency_key UK
      string request_idempotency_key
      string payment_transaction_id
      string payment_error_code
      string payment_error_message
      datetime paid_at
    }
    LINE_ITEM {
      bigint id PK
      bigint order_id FK
      bigint product_id FK
      integer quantity
      integer unit_price_cents
    }
```

## Development

```bash
bundle exec rspec      # tests
bundle exec rubocop    # lint
```

CI runs both on every push and pull request.

## Troubleshooting

**`docker compose up` fails with `docker-credential-osxkeychain: executable
file not found`.** This happens on macOS when Docker is configured to use the
keychain credential helper but the helper isn't available (common with
Colima). Remove the `credsStore` line from `~/.docker/config.json`. It's only
needed for `docker login` against private registries; `postgres:16-alpine`
is public.
