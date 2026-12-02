BEGIN;

ALTER TYPE "FoodOrderStatus" ADD VALUE 'CONFIRMED';
ALTER TYPE "FoodOrderStatus" ADD VALUE 'REJECTED';
ALTER TYPE "FoodOrderStatus" ADD VALUE 'PREPARING';
ALTER TYPE "FoodOrderStatus" ADD VALUE 'OUT_FOR_DELIVERY';
ALTER TYPE "FoodOrderStatus" ADD VALUE 'DELIVERED';

-- Install the trigger and backfill under one lock so checkouts during rollout get one initial event.
LOCK TABLE food_orders IN SHARE ROW EXCLUSIVE MODE;
CREATE TABLE food_order_events (
  id SERIAL PRIMARY KEY,
  order_id INT NOT NULL REFERENCES food_orders(id) ON DELETE CASCADE ON UPDATE CASCADE,
  status "FoodOrderStatus" NOT NULL,
  occurred_at TIMESTAMP(3) NOT NULL,
  UNIQUE (order_id, status)
);

INSERT INTO food_order_events(order_id, status, occurred_at)
SELECT id, status, created_at FROM food_orders;

CREATE FUNCTION record_food_order_status() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO food_order_events(order_id, status, occurred_at) VALUES (NEW.id, NEW.status, NEW.created_at);
  ELSIF NEW.status IS DISTINCT FROM OLD.status THEN
    INSERT INTO food_order_events(order_id, status, occurred_at)
    VALUES (NEW.id, NEW.status, clock_timestamp() AT TIME ZONE 'UTC');
  END IF;
  RETURN NEW;
END;
$$;

CREATE TRIGGER food_order_status_history
AFTER INSERT OR UPDATE OF status ON food_orders
FOR EACH ROW EXECUTE FUNCTION record_food_order_status();

COMMIT;
