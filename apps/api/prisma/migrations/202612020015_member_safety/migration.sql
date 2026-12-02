BEGIN;
-- CreateEnum
CREATE TYPE "ReportReason" AS ENUM ('FAKE_PROFILE', 'HARASSMENT', 'SCAM', 'INAPPROPRIATE_CONTENT');

-- CreateEnum
CREATE TYPE "ReportStatus" AS ENUM ('OPEN', 'RESOLVED', 'DISMISSED');

-- AlterTable
ALTER TABLE "profiles" ADD COLUMN     "member_id" UUID NOT NULL DEFAULT gen_random_uuid();

-- CreateTable
CREATE TABLE "member_blocks" (
    "id" SERIAL NOT NULL,
    "owner_uid" TEXT NOT NULL,
    "target_uid" TEXT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "member_blocks_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "member_reports" (
    "id" SERIAL NOT NULL,
    "reporter_uid" TEXT NOT NULL,
    "target_uid" TEXT NOT NULL,
    "client_key" UUID NOT NULL,
    "reason" "ReportReason" NOT NULL,
    "details" VARCHAR(1000),
    "block_also" BOOLEAN NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "status" "ReportStatus" NOT NULL DEFAULT 'OPEN',
    "reviewer_uid" TEXT,
    "reviewed_at" TIMESTAMPTZ(3),
    "decision_note" VARCHAR(1000),

    CONSTRAINT "member_reports_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "member_blocks_owner_uid_id_idx" ON "member_blocks"("owner_uid", "id");

-- CreateIndex
CREATE UNIQUE INDEX "member_blocks_owner_uid_target_uid_key" ON "member_blocks"("owner_uid", "target_uid");

-- CreateIndex
CREATE INDEX "member_reports_reporter_uid_created_at_idx" ON "member_reports"("reporter_uid", "created_at");

-- CreateIndex
CREATE INDEX "member_reports_status_id_idx" ON "member_reports"("status", "id");

-- CreateIndex
CREATE UNIQUE INDEX "member_reports_reporter_uid_client_key_key" ON "member_reports"("reporter_uid", "client_key");

-- CreateIndex
CREATE UNIQUE INDEX "profiles_member_id_key" ON "profiles"("member_id");

-- AddForeignKey
ALTER TABLE "member_blocks" ADD CONSTRAINT "member_blocks_owner_uid_fkey" FOREIGN KEY ("owner_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "member_blocks" ADD CONSTRAINT "member_blocks_target_uid_fkey" FOREIGN KEY ("target_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "member_reports" ADD CONSTRAINT "member_reports_reporter_uid_fkey" FOREIGN KEY ("reporter_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "member_reports" ADD CONSTRAINT "member_reports_target_uid_fkey" FOREIGN KEY ("target_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

ALTER TABLE member_blocks ADD CHECK (owner_uid <> target_uid);
ALTER TABLE member_reports ADD CHECK (reporter_uid <> target_uid);
ALTER TABLE member_reports ADD CHECK (
  (status = 'OPEN' AND reviewer_uid IS NULL AND reviewed_at IS NULL AND decision_note IS NULL)
  OR (status <> 'OPEN' AND reviewer_uid IS NOT NULL AND reviewed_at IS NOT NULL AND decision_note IS NOT NULL)
);
COMMIT;
