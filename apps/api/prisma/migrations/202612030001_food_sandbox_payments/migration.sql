CREATE TABLE food_sandbox_payments (
  order_id integer PRIMARY KEY REFERENCES food_orders(id) ON DELETE CASCADE ON UPDATE CASCADE,
  reference uuid NOT NULL,
  created_at timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  confirmed_at timestamptz(3)
);
CREATE UNIQUE INDEX food_sandbox_payments_reference_key ON food_sandbox_payments(reference);
