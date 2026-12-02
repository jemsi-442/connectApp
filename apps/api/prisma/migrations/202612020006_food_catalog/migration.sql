CREATE TABLE food_restaurants (
  id SERIAL PRIMARY KEY,
  client_key UUID NOT NULL,
  owner_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  market_code CHAR(2) NOT NULL REFERENCES markets(country_code) ON DELETE RESTRICT ON UPDATE CASCADE,
  name VARCHAR(120) NOT NULL,
  area VARCHAR(120) NOT NULL,
  area_key TEXT NOT NULL,
  currency CHAR(3) NOT NULL,
  delivery_fee NUMERIC(16,4) NOT NULL CHECK (delivery_fee >= 0),
  open BOOLEAN NOT NULL DEFAULT false,
  UNIQUE(owner_uid, client_key)
);
CREATE INDEX food_restaurants_market_code_area_key_open_id_idx ON food_restaurants(market_code,area_key,open,id);

CREATE TABLE food_menu_items (
  id SERIAL PRIMARY KEY,
  client_key UUID NOT NULL,
  restaurant_id INT NOT NULL REFERENCES food_restaurants(id) ON DELETE CASCADE ON UPDATE CASCADE,
  section VARCHAR(60) NOT NULL,
  name VARCHAR(120) NOT NULL,
  description VARCHAR(600) NOT NULL,
  price NUMERIC(16,4) NOT NULL CHECK (price > 0),
  available BOOLEAN NOT NULL DEFAULT false,
  UNIQUE(restaurant_id,client_key)
);
CREATE INDEX food_menu_items_restaurant_id_available_id_idx ON food_menu_items(restaurant_id,available,id);
