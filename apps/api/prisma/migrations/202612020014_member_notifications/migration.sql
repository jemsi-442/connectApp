BEGIN;
LOCK TABLE food_order_events, pending_food_notifications, food_notifications IN ACCESS EXCLUSIVE MODE;
CREATE TYPE "NotificationType" AS ENUM (
  'FOOD_ORDER_PLACED','FOOD_ORDER_STATUS_CHANGED','SERVICE_REQUEST_RECEIVED','SERVICE_MESSAGE_RECEIVED',
  'SERVICE_VISIT_PROPOSED','SERVICE_VISIT_CONFIRMED','SERVICE_COMPLETED','SERVICE_REVIEW_RECEIVED'
);
CREATE TABLE member_notifications (
  id SERIAL PRIMARY KEY,
  type "NotificationType" NOT NULL,
  recipient_uid TEXT NOT NULL REFERENCES profiles(firebase_uid) ON DELETE RESTRICT ON UPDATE CASCADE,
  food_event_id INT UNIQUE REFERENCES food_order_events(id) ON DELETE CASCADE ON UPDATE CASCADE,
  request_id INT REFERENCES service_requests(id) ON DELETE CASCADE ON UPDATE CASCADE,
  reference INT NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  delivered BOOLEAN NOT NULL DEFAULT false,
  read_at TIMESTAMP(3),
  UNIQUE (request_id, type, reference),
  CHECK ((food_event_id IS NULL) <> (request_id IS NULL))
);

-- Preserve external inbox IDs, read timestamps and outstanding deliveries. Older tracking-only events stay in history.
INSERT INTO member_notifications(id, type, recipient_uid, food_event_id, created_at, delivered, read_at)
SELECT e.id,
  (CASE WHEN e.status = 'PLACED' THEN 'FOOD_ORDER_PLACED' ELSE 'FOOD_ORDER_STATUS_CHANGED' END)::"NotificationType",
  COALESCE(n.recipient_uid, CASE WHEN e.status = 'PLACED' THEN o.merchant_uid ELSE o.buyer_uid END),
  e.id, e.occurred_at AT TIME ZONE 'UTC', n.event_id IS NOT NULL, n.read_at
FROM food_order_events e JOIN food_orders o ON o.id = e.order_id
LEFT JOIN food_notifications n ON n.event_id = e.id
LEFT JOIN pending_food_notifications p ON p.event_id = e.id
WHERE n.event_id IS NOT NULL OR p.event_id IS NOT NULL;

-- Reserve all IDs allocated by the previous inbox, including deleted entries.
SELECT setval('member_notifications_id_seq', last_value, is_called) FROM food_order_events_id_seq;
CREATE INDEX member_notifications_delivered_id_idx ON member_notifications(delivered, id);
CREATE INDEX member_notifications_recipient_uid_delivered_id_idx ON member_notifications(recipient_uid, delivered, id);
CREATE INDEX member_notifications_recipient_uid_delivered_read_at_idx ON member_notifications(recipient_uid, delivered, read_at);

CREATE OR REPLACE FUNCTION enqueue_food_notification() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO member_notifications(type, recipient_uid, food_event_id, created_at)
  SELECT (CASE WHEN NEW.status = 'PLACED' THEN 'FOOD_ORDER_PLACED' ELSE 'FOOD_ORDER_STATUS_CHANGED' END)::"NotificationType",
    CASE WHEN NEW.status = 'PLACED' THEN merchant_uid ELSE buyer_uid END, NEW.id, NEW.occurred_at AT TIME ZONE 'UTC'
  FROM food_orders WHERE id = NEW.order_id;
  RETURN NEW;
END;
$$;
DROP TABLE pending_food_notifications, food_notifications;
COMMIT;
