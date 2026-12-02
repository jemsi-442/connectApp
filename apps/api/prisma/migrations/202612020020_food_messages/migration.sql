BEGIN;
-- CreateTable
CREATE TABLE "food_messages" (
    "id" SERIAL NOT NULL,
    "order_id" INTEGER NOT NULL,
    "sender_uid" TEXT NOT NULL,
    "client_key" UUID NOT NULL,
    "text" VARCHAR(2000) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "unread" BOOLEAN NOT NULL DEFAULT true,
    "sender_archived" BOOLEAN NOT NULL DEFAULT false,
    "recipient_archived" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "food_messages_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "food_messages_order_id_id_idx" ON "food_messages"("order_id", "id");

-- CreateIndex
CREATE INDEX "food_messages_sender_uid_created_at_idx" ON "food_messages"("sender_uid", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "food_messages_order_id_sender_uid_client_key_key" ON "food_messages"("order_id", "sender_uid", "client_key");

-- AddForeignKey
ALTER TABLE "food_messages" ADD CONSTRAINT "food_messages_order_id_fkey" FOREIGN KEY ("order_id") REFERENCES "food_orders"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "food_messages" ADD CONSTRAINT "food_messages_sender_uid_fkey" FOREIGN KEY ("sender_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

COMMIT;
