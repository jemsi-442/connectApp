BEGIN;
ALTER TYPE "NotificationType" ADD VALUE 'FRIENDS_MESSAGE_RECEIVED';
ALTER TYPE "NotificationType" ADD VALUE 'ASSET_MESSAGE_RECEIVED';
ALTER TYPE "NotificationType" ADD VALUE 'FOOD_MESSAGE_RECEIVED';

-- AlterTable
ALTER TABLE "member_notifications" ADD COLUMN     "asset_message_id" INTEGER,
ADD COLUMN     "direct_message_id" INTEGER,
ADD COLUMN     "food_message_id" INTEGER;

-- CreateIndex
CREATE UNIQUE INDEX "member_notifications_direct_message_id_key" ON "member_notifications"("direct_message_id");

-- CreateIndex
CREATE UNIQUE INDEX "member_notifications_asset_message_id_key" ON "member_notifications"("asset_message_id");

-- CreateIndex
CREATE UNIQUE INDEX "member_notifications_food_message_id_key" ON "member_notifications"("food_message_id");

-- AddForeignKey
ALTER TABLE "member_notifications" ADD CONSTRAINT "member_notifications_direct_message_id_fkey" FOREIGN KEY ("direct_message_id") REFERENCES "direct_messages"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "member_notifications" ADD CONSTRAINT "member_notifications_asset_message_id_fkey" FOREIGN KEY ("asset_message_id") REFERENCES "asset_messages"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "member_notifications" ADD CONSTRAINT "member_notifications_food_message_id_fkey" FOREIGN KEY ("food_message_id") REFERENCES "food_messages"("id") ON DELETE CASCADE ON UPDATE CASCADE;


ALTER TABLE member_notifications
  DROP CONSTRAINT member_notifications_check,
  ADD CONSTRAINT member_notifications_source_check CHECK (
    num_nonnulls(food_event_id, request_id, direct_message_id, asset_message_id, food_message_id) = 1
    AND (direct_message_id IS NOT NULL) = (type::text = 'FRIENDS_MESSAGE_RECEIVED')
    AND (asset_message_id IS NOT NULL) = (type::text = 'ASSET_MESSAGE_RECEIVED')
    AND (food_message_id IS NOT NULL) = (type::text = 'FOOD_MESSAGE_RECEIVED')
  );
COMMIT;
