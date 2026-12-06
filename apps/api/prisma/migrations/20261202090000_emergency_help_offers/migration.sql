-- Issue #276: help a society offers on its own for a nearby incident (V6 M44h).
-- CreateTable
CREATE TABLE "emergency_help_offers" (
    "id" UUID NOT NULL,
    "incident_id" UUID NOT NULL,
    "helper_society_id" UUID NOT NULL,
    "action_id" UUID,
    "need" "emergency_need" NOT NULL,
    "quantity" INTEGER,
    "unit" VARCHAR(30) NOT NULL DEFAULT '',
    "note" VARCHAR(1000) NOT NULL DEFAULT '',
    "client_mutation_id" UUID NOT NULL,
    "offered_by_id" VARCHAR(64) NOT NULL,
    "offered_by_name" VARCHAR(150) NOT NULL,
    "offered_by_role" VARCHAR(40),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "emergency_help_offers_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "emergency_help_offers_incident_id_created_at_idx" ON "emergency_help_offers"("incident_id", "created_at");

-- CreateIndex
CREATE INDEX "emergency_help_offers_helper_society_id_idx" ON "emergency_help_offers"("helper_society_id");

-- CreateIndex
CREATE UNIQUE INDEX "emergency_help_offers_offered_by_id_client_mutation_id_key" ON "emergency_help_offers"("offered_by_id", "client_mutation_id");

-- AddForeignKey
ALTER TABLE "emergency_help_offers" ADD CONSTRAINT "emergency_help_offers_incident_id_fkey" FOREIGN KEY ("incident_id") REFERENCES "emergency_incidents"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "emergency_help_offers" ADD CONSTRAINT "emergency_help_offers_helper_society_id_fkey" FOREIGN KEY ("helper_society_id") REFERENCES "societies"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "emergency_help_offers" ADD CONSTRAINT "emergency_help_offers_action_id_fkey" FOREIGN KEY ("action_id") REFERENCES "emergency_response_actions"("id") ON DELETE SET NULL ON UPDATE CASCADE;

