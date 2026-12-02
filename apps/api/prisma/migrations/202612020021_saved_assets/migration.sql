BEGIN;
-- CreateTable
CREATE TABLE "saved_assets" (
    "id" SERIAL NOT NULL,
    "member_uid" TEXT NOT NULL,
    "listing_id" INTEGER NOT NULL,
    "saved_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "saved_assets_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "saved_assets_member_uid_id_idx" ON "saved_assets"("member_uid", "id");

-- CreateIndex
CREATE INDEX "saved_assets_listing_id_idx" ON "saved_assets"("listing_id");

-- CreateIndex
CREATE UNIQUE INDEX "saved_assets_member_uid_listing_id_key" ON "saved_assets"("member_uid", "listing_id");

-- AddForeignKey
ALTER TABLE "saved_assets" ADD CONSTRAINT "saved_assets_member_uid_fkey" FOREIGN KEY ("member_uid") REFERENCES "profiles"("firebase_uid") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "saved_assets" ADD CONSTRAINT "saved_assets_listing_id_fkey" FOREIGN KEY ("listing_id") REFERENCES "asset_listings"("id") ON DELETE CASCADE ON UPDATE CASCADE;

COMMIT;
