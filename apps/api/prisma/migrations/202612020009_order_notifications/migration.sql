BEGIN;

CREATE TABLE pending_food_notifications (
  event_id INT PRIMARY KEY REFERENCES food_order_events(id) ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE TABLE food_notifications (
  event_id INT PRIMARY KEY REFERENCES food_order_events(id) ON DELETE CASCADE ON UPDATE CASCADE,
  recipient_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  read_at TIMESTAMP(3)
);
CREATE INDEX food_notifications_recipient_uid_event_id_idx ON food_notifications(recipient_uid, event_id);
CREATE INDEX food_notifications_recipient_uid_read_at_idx ON food_notifications(recipient_uid, read_at);

CREATE FUNCTION enqueue_food_notification() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO pending_food_notifications(event_id) VALUES (NEW.id);
  RETURN NEW;
END;
$$;

CREATE TRIGGER food_order_event_notification
AFTER INSERT ON food_order_events
FOR EACH ROW EXECUTE FUNCTION enqueue_food_notification();

COMMIT;
