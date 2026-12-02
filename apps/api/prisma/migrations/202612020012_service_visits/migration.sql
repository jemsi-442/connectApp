-- CreateEnum
CREATE TYPE "VisitProposer" AS ENUM ('CUSTOMER', 'PROVIDER');

-- AlterEnum
-- This migration adds more than one value to an enum.
-- With PostgreSQL versions 11 and earlier, this is not possible
-- in a single migration. This can be worked around by creating
-- multiple migrations, each migration adding only one value to
-- the enum.


ALTER TYPE "ServiceRequestStatus" ADD VALUE 'AWAITING_CUSTOMER';
ALTER TYPE "ServiceRequestStatus" ADD VALUE 'AWAITING_PROVIDER';
ALTER TYPE "ServiceRequestStatus" ADD VALUE 'VISIT_CONFIRMED';

-- CreateTable
CREATE TABLE "visit_proposals" (
    "request_id" INTEGER NOT NULL,
    "revision" INTEGER NOT NULL,
    "proposed_by" "VisitProposer" NOT NULL,
    "starts_at" TIMESTAMPTZ(3) NOT NULL,
    "time_zone" VARCHAR(100) NOT NULL,
    "note" VARCHAR(500),
    "confirmed_at" TIMESTAMPTZ(3),
    "confirmation_note" VARCHAR(500),

    CONSTRAINT "visit_proposals_pkey" PRIMARY KEY ("request_id","revision")
);

-- AddForeignKey
ALTER TABLE "visit_proposals" ADD CONSTRAINT "visit_proposals_request_id_fkey" FOREIGN KEY ("request_id") REFERENCES "service_requests"("id") ON DELETE CASCADE ON UPDATE CASCADE;

