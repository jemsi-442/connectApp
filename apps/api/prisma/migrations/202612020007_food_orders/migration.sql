CREATE TYPE "FoodOrderStatus" AS ENUM ('PLACED');

-- Restaurant and item IDs here identify historical purchases even after catalog deletion.
CREATE TABLE food_orders (
  id SERIAL PRIMARY KEY,
  client_key UUID NOT NULL,
  request_hash CHAR(64) NOT NULL,
  buyer_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  merchant_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  restaurant_id INT NOT NULL,
  restaurant_name VARCHAR(120) NOT NULL,
  market_code CHAR(2) NOT NULL,
  area VARCHAR(120) NOT NULL,
  delivery_address VARCHAR(400) NOT NULL,
  currency CHAR(3) NOT NULL,
  subtotal NUMERIC(20,4) NOT NULL CHECK (subtotal > 0),
  delivery_fee NUMERIC(16,4) NOT NULL CHECK (delivery_fee >= 0),
  total NUMERIC(20,4) NOT NULL CHECK (total = subtotal + delivery_fee),
  status "FoodOrderStatus" NOT NULL DEFAULT 'PLACED',
  created_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (buyer_uid, client_key)
);
CREATE INDEX food_orders_buyer_uid_id_idx ON food_orders(buyer_uid,id);
CREATE INDEX food_orders_merchant_uid_id_idx ON food_orders(merchant_uid,id);

CREATE TABLE food_order_items (
  order_id INT NOT NULL REFERENCES food_orders(id) ON DELETE CASCADE ON UPDATE CASCADE,
  item_id INT NOT NULL,
  name VARCHAR(120) NOT NULL,
  quantity INT NOT NULL CHECK (quantity BETWEEN 1 AND 99),
  unit_price NUMERIC(16,4) NOT NULL CHECK (unit_price > 0),
  line_total NUMERIC(20,4) NOT NULL CHECK (line_total = quantity * unit_price),
  PRIMARY KEY(order_id,item_id)
);
