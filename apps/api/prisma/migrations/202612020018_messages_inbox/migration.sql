BEGIN;
ALTER TABLE direct_messages
  ADD COLUMN sender_archived boolean NOT NULL DEFAULT false,
  ADD COLUMN recipient_archived boolean NOT NULL DEFAULT false;
-- Existing service messages predate read tracking. Count unread activity from this rollout.
ALTER TABLE service_messages
  ADD COLUMN unread boolean NOT NULL DEFAULT false,
  ADD COLUMN sender_archived boolean NOT NULL DEFAULT false,
  ADD COLUMN recipient_archived boolean NOT NULL DEFAULT false;
ALTER TABLE service_messages ALTER COLUMN unread SET DEFAULT true;
COMMIT;
