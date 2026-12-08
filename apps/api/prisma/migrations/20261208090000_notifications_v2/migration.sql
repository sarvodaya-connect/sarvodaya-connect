-- Issue #277 (Notifications V2): one event reaches one recipient once, and a
-- retried create returns the record already made. All additive and nullable:
-- existing rows keep NULL, which never collides in a unique index.
-- AlterTable
ALTER TABLE "information_requests" ADD COLUMN     "client_mutation_id" UUID;

-- AlterTable
ALTER TABLE "notifications" ADD COLUMN     "dedupe_key" VARCHAR(191);

-- AlterTable
ALTER TABLE "work_plan_activities" ADD COLUMN     "client_mutation_id" UUID;

-- CreateIndex
CREATE UNIQUE INDEX "information_requests_created_by_id_client_mutation_id_key" ON "information_requests"("created_by_id", "client_mutation_id");

-- CreateIndex
CREATE UNIQUE INDEX "notifications_recipient_user_id_dedupe_key_key" ON "notifications"("recipient_user_id", "dedupe_key");

-- CreateIndex
CREATE UNIQUE INDEX "work_plan_activities_created_by_id_client_mutation_id_key" ON "work_plan_activities"("created_by_id", "client_mutation_id");

