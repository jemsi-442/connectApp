CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE markets (
  country_code CHAR(2) PRIMARY KEY,
  name TEXT NOT NULL,
  currency CHAR(3) NOT NULL,
  active BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO markets (country_code, name, currency) VALUES ('TZ', 'Tanzania', 'TZS');
