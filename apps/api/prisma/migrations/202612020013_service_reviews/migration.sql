-- AlterEnum
ALTER TYPE "ServiceRequestStatus" ADD VALUE 'COMPLETED';

-- AlterTable
ALTER TABLE "service_requests" ADD COLUMN     "completed_at" TIMESTAMPTZ(3),
ADD COLUMN     "work_summary" VARCHAR(2000);

-- CreateTable
CREATE TABLE "service_reviews" (
    "id" SERIAL NOT NULL,
    "request_id" INTEGER NOT NULL,
    "rating" SMALLINT NOT NULL,
    "comment" VARCHAR(1000),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "service_reviews_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "service_reviews_request_id_key" ON "service_reviews"("request_id");

-- AddForeignKey
ALTER TABLE "service_reviews" ADD CONSTRAINT "service_reviews_request_id_fkey" FOREIGN KEY ("request_id") REFERENCES "service_requests"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "service_reviews" ADD CONSTRAINT "service_reviews_rating_range" CHECK ("rating" BETWEEN 1 AND 5);
