BEGIN;
-- CreateTable
CREATE TABLE "asset_conversations" (
    "id" SERIAL NOT NULL,
    "listing_id" INTEGER NOT NULL,
    "listing_title" VARCHAR(120) NOT NULL,
    "buyer_uid" TEXT NOT NULL,
    "seller_uid" TEXT NOT NULL,

    CONSTRAINT "asset_conversations_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "asset_messages" (
    "id" SERIAL NOT NULL,
    "conversation_id" INTEGER NOT NULL,
    "sender_uid" TEXT NOT NULL,
    "client_key" UUID NOT NULL,
    "text" VARCHAR(2000) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "unread" BOOLEAN NOT NULL DEFAULT true,
    "sender_archived" BOOLEAN NOT NULL DEFAULT false,
    "recipient_archived" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "asset_messages_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "asset_conversations_buyer_uid_idx" ON "asset_conversations"("buyer_uid");

-- CreateIndex
CREATE INDEX "asset_conversations_seller_uid_idx" ON "asset_conversations"("seller_uid");

-- CreateIndex
CREATE UNIQUE INDEX "asset_conversations_listing_id_buyer_uid_key" ON "asset_conversations"("listing_id", "buyer_uid");

-- CreateIndex
CREATE INDEX "asset_messages_conversation_id_id_idx" ON "asset_messages"("conversation_id", "id");

-- CreateIndex
CREATE INDEX "asset_messages_sender_uid_created_at_idx" ON "asset_messages"("sender_uid", "created_at");

-- CreateIndex
CREATE UNIQUE INDEX "asset_messages_conversation_id_sender_uid_client_key_key" ON "asset_messages"("conversation_id", "sender_uid", "client_key");

-- AddForeignKey
ALTER TABLE "asset_conversations" ADD CONSTRAINT "asset_conversations_buyer_uid_fkey" FOREIGN KEY ("buyer_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "asset_conversations" ADD CONSTRAINT "asset_conversations_seller_uid_fkey" FOREIGN KEY ("seller_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "asset_messages" ADD CONSTRAINT "asset_messages_conversation_id_fkey" FOREIGN KEY ("conversation_id") REFERENCES "asset_conversations"("id") ON DELETE RESTRICT ON UPDATE CASCADE;


ALTER TABLE asset_conversations ADD CHECK (buyer_uid <> seller_uid);
COMMIT;
