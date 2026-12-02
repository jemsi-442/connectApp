CREATE TYPE "AssetCategory" AS ENUM ('HOME', 'ROOM', 'LAND', 'CAR');
CREATE TYPE "AssetTerms" AS ENUM ('SALE', 'MONTHLY_RENT', 'DAILY_RENT');
CREATE TYPE "ListingStatus" AS ENUM ('DRAFT', 'PUBLISHED');

CREATE TABLE asset_listings (
  id SERIAL PRIMARY KEY,
  client_key UUID NOT NULL,
  owner_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  market_code CHAR(2) NOT NULL REFERENCES markets(country_code) ON DELETE RESTRICT ON UPDATE CASCADE,
  area VARCHAR(120) NOT NULL,
  category "AssetCategory" NOT NULL,
  terms "AssetTerms" NOT NULL,
  status "ListingStatus" NOT NULL DEFAULT 'DRAFT',
  title VARCHAR(120) NOT NULL,
  description VARCHAR(3000) NOT NULL,
  price NUMERIC(18,4) NOT NULL CHECK (price > 0),
  currency CHAR(3) NOT NULL,
  created_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP(3) NOT NULL,
  UNIQUE (owner_uid, client_key)
);

CREATE INDEX asset_listings_market_code_status_id_idx ON asset_listings(market_code, status, id);
CREATE INDEX asset_listings_owner_uid_id_idx ON asset_listings(owner_uid, id);
