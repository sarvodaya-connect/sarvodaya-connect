-- Issue #275: activity catalogue reference and the classification it applied.
-- Existing activities keep NULL and empty lists: no mapping is guessed for them.
-- AlterTable
ALTER TABLE "work_plan_activities" ADD COLUMN     "applied_categories" "activity_category"[] DEFAULT ARRAY[]::"activity_category"[],
ADD COLUMN     "applied_sdgs" INTEGER[] DEFAULT ARRAY[]::INTEGER[],
ADD COLUMN     "catalogue_ref" VARCHAR(10);

-- CreateIndex
CREATE INDEX "work_plan_activities_catalogue_ref_idx" ON "work_plan_activities"("catalogue_ref");

