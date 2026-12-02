BEGIN;

ALTER TABLE member_notifications ADD COLUMN delivery_order BIGINT;
CREATE SEQUENCE member_notification_delivery_seq AS BIGINT OWNED BY member_notifications.delivery_order;

-- The old inbox already displayed these entries. Keep their IDs and read timestamps.
UPDATE member_notifications SET delivery_order = id WHERE delivered;
SELECT setval('member_notification_delivery_seq', COALESCE(max(delivery_order), 1), count(delivery_order) > 0)
FROM member_notifications;

ALTER TABLE member_notifications ADD CONSTRAINT member_notifications_delivery_order_check
  CHECK (delivered = (delivery_order IS NOT NULL));
CREATE INDEX member_notifications_recipient_uid_delivery_order_idx ON member_notifications(recipient_uid, delivery_order);

CREATE FUNCTION assign_notification_delivery_order() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NOT NEW.delivered THEN
    NEW.delivery_order := NULL;
  ELSIF TG_OP = 'INSERT' OR NOT OLD.delivered THEN
    -- Concurrent workers must commit deliveries for the same person in sequence order.
    PERFORM pg_advisory_xact_lock(hashtextextended('notification-delivery:' || NEW.recipient_uid, 0));
    NEW.delivery_order := nextval('member_notification_delivery_seq');
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER notification_delivery_order BEFORE INSERT OR UPDATE OF delivered ON member_notifications
  FOR EACH ROW EXECUTE FUNCTION assign_notification_delivery_order();

COMMIT;
