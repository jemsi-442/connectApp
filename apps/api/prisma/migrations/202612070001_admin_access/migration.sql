BEGIN;
ALTER TABLE profiles
  ADD COLUMN suspended boolean NOT NULL DEFAULT false,
  ADD COLUMN moderator_override boolean;

CREATE TABLE admin_actions (
  id serial PRIMARY KEY,
  actor_uid text NOT NULL,
  action text NOT NULL,
  target text NOT NULL,
  previous boolean,
  enabled boolean NOT NULL,
  created_at timestamptz(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
COMMIT;
