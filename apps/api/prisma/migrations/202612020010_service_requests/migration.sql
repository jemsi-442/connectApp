-- CreateEnum
CREATE TYPE "ServiceCategory" AS ENUM ('PLUMBER', 'ELECTRICIAN', 'CARPENTER', 'CLEANING', 'TECHNICIAN', 'PAINTER', 'MOVING', 'OTHER');

-- CreateEnum
CREATE TYPE "ServiceRequestStatus" AS ENUM ('RECEIVED');

-- CreateTable
CREATE TABLE "service_providers" (
    "id" SERIAL NOT NULL,
    "owner_uid" TEXT NOT NULL,
    "market_code" CHAR(2) NOT NULL,
    "currency" CHAR(3) NOT NULL,
    "name" VARCHAR(120) NOT NULL,
    "description" VARCHAR(1200) NOT NULL,
    "category" "ServiceCategory" NOT NULL,
    "available" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "service_providers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "service_areas" (
    "provider_id" INTEGER NOT NULL,
    "area_key" TEXT NOT NULL,
    "name" VARCHAR(120) NOT NULL,

    CONSTRAINT "service_areas_pkey" PRIMARY KEY ("provider_id","area_key")
);

-- CreateTable
CREATE TABLE "service_options" (
    "provider_id" INTEGER NOT NULL,
    "key" UUID NOT NULL,
    "name" VARCHAR(120) NOT NULL,
    "starting_price" DECIMAL(16,4) NOT NULL,

    CONSTRAINT "service_options_pkey" PRIMARY KEY ("provider_id","key")
);

-- CreateTable
CREATE TABLE "service_requests" (
    "id" SERIAL NOT NULL,
    "customer_uid" TEXT NOT NULL,
    "client_key" UUID NOT NULL,
    "request_hash" CHAR(64) NOT NULL,
    "provider_id" INTEGER NOT NULL,
    "provider_name" VARCHAR(120) NOT NULL,
    "service_key" UUID NOT NULL,
    "service_name" VARCHAR(120) NOT NULL,
    "market_code" CHAR(2) NOT NULL,
    "area" VARCHAR(120) NOT NULL,
    "currency" CHAR(3) NOT NULL,
    "starting_price" DECIMAL(16,4) NOT NULL,
    "title" VARCHAR(120) NOT NULL,
    "description" VARCHAR(2000) NOT NULL,
    "preferred_time" VARCHAR(120),
    "budget" DECIMAL(16,4),
    "status" "ServiceRequestStatus" NOT NULL DEFAULT 'RECEIVED',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "service_requests_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "service_providers_owner_uid_key" ON "service_providers"("owner_uid");

-- CreateIndex
CREATE INDEX "service_providers_market_code_available_id_idx" ON "service_providers"("market_code", "available", "id");

-- CreateIndex
CREATE INDEX "service_areas_area_key_provider_id_idx" ON "service_areas"("area_key", "provider_id");

-- CreateIndex
CREATE INDEX "service_requests_customer_uid_id_idx" ON "service_requests"("customer_uid", "id");

-- CreateIndex
CREATE INDEX "service_requests_provider_id_id_idx" ON "service_requests"("provider_id", "id");

-- CreateIndex
CREATE UNIQUE INDEX "service_requests_customer_uid_client_key_key" ON "service_requests"("customer_uid", "client_key");

-- AddForeignKey
ALTER TABLE "service_providers" ADD CONSTRAINT "service_providers_owner_uid_fkey" FOREIGN KEY ("owner_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "service_providers" ADD CONSTRAINT "service_providers_market_code_fkey" FOREIGN KEY ("market_code") REFERENCES "markets"("country_code") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "service_areas" ADD CONSTRAINT "service_areas_provider_id_fkey" FOREIGN KEY ("provider_id") REFERENCES "service_providers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "service_options" ADD CONSTRAINT "service_options_provider_id_fkey" FOREIGN KEY ("provider_id") REFERENCES "service_providers"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "service_requests" ADD CONSTRAINT "service_requests_customer_uid_fkey" FOREIGN KEY ("customer_uid") REFERENCES "profiles"("firebase_uid") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "service_requests" ADD CONSTRAINT "service_requests_provider_id_fkey" FOREIGN KEY ("provider_id") REFERENCES "service_providers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

