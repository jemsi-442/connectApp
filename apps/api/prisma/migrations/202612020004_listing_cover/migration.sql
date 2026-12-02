CREATE TABLE cover_objects (
  id UUID PRIMARY KEY,
  created_at TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX cover_objects_created_at_idx ON cover_objects(created_at);
ALTER TABLE asset_listings ADD COLUMN cover_id UUID
  REFERENCES cover_objects(id) ON DELETE RESTRICT ON UPDATE CASCADE;
CREATE UNIQUE INDEX asset_listings_cover_id_key ON asset_listings(cover_id);
