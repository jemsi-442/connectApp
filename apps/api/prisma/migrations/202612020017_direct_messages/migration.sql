BEGIN;
-- CreateTable
CREATE TABLE "direct_messages" (
    "id" SERIAL NOT NULL,
    "sender_uid" TEXT NOT NULL,
    "recipient_uid" TEXT NOT NULL,
    "client_key" UUID NOT NULL,
    "text" VARCHAR(2000) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "read_at" TIMESTAMPTZ(3),

    CONSTRAINT "direct_messages_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "direct_messages_sender_uid_recipient_uid_id_idx" ON "direct_messages"("sender_uid", "recipient_uid", "id");

-- CreateIndex
CREATE INDEX "direct_messages_recipient_uid_sender_uid_id_idx" ON "direct_messages"("recipient_uid", "sender_uid", "id");

-- CreateIndex
CREATE INDEX "direct_messages_sender_uid_created_at_idx" ON "direct_messages"("sender_uid", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "direct_messages_sender_uid_recipient_uid_client_key_key" ON "direct_messages"("sender_uid", "recipient_uid", "client_key");

-- AddForeignKey
ALTER TABLE "direct_messages" ADD CONSTRAINT "direct_messages_sender_uid_fkey" FOREIGN KEY ("sender_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "direct_messages" ADD CONSTRAINT "direct_messages_recipient_uid_fkey" FOREIGN KEY ("recipient_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE direct_messages ADD CHECK (sender_uid <> recipient_uid);
COMMIT;
