CREATE TABLE "service_messages" (
    "id" SERIAL PRIMARY KEY,
    "request_id" INTEGER NOT NULL REFERENCES "service_requests"("id") ON DELETE CASCADE ON UPDATE CASCADE,
    "sender_uid" TEXT NOT NULL REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE,
    "client_key" UUID NOT NULL,
    "text" VARCHAR(2000) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE ("request_id", "sender_uid", "client_key")
);

CREATE INDEX "service_messages_request_id_id_idx" ON "service_messages"("request_id", "id");
CREATE INDEX "service_messages_sender_uid_created_at_idx" ON "service_messages"("sender_uid", "created_at");
