BEGIN;
-- CreateTable
CREATE TABLE "friends_profiles" (
    "id" SERIAL NOT NULL,
    "owner_uid" TEXT NOT NULL,
    "market_code" CHAR(2) NOT NULL,
    "area" VARCHAR(120) NOT NULL,
    "area_key" TEXT NOT NULL,
    "discoverable" BOOLEAN NOT NULL DEFAULT false,
    "occupation" VARCHAR(100),
    "about" VARCHAR(1000),
    "birth_date" DATE,
    "interests" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "interest_keys" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "skills" TEXT[] DEFAULT ARRAY[]::TEXT[],

    CONSTRAINT "friends_profiles_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "friends_profiles_owner_uid_key" ON "friends_profiles"("owner_uid");

-- CreateIndex
CREATE INDEX "friends_profiles_market_code_area_key_discoverable_id_idx" ON "friends_profiles"("market_code", "area_key", "discoverable", "id");

-- CreateIndex
CREATE INDEX "friends_profiles_interest_keys_idx" ON "friends_profiles" USING GIN ("interest_keys");

-- AddForeignKey
ALTER TABLE "friends_profiles" ADD CONSTRAINT "friends_profiles_owner_uid_fkey" FOREIGN KEY ("owner_uid") REFERENCES "profiles"("firebase_uid") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "friends_profiles" ADD CONSTRAINT "friends_profiles_market_code_fkey" FOREIGN KEY ("market_code") REFERENCES "markets"("country_code") ON DELETE RESTRICT ON UPDATE CASCADE;
COMMIT;
