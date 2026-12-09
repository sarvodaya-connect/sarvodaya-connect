-- The society's total number of families, entered by the Society Officer.
-- One total only: there are no family records. Existing societies get NULL,
-- which means "not entered" and is kept distinct from an entered 0. It is
-- separate from every member count and is not checked against them.

-- AlterTable
ALTER TABLE "societies" ADD COLUMN     "family_count" INTEGER;

ALTER TABLE "societies" ADD CONSTRAINT "societies_family_count_check" CHECK (
  "family_count" IS NULL OR "family_count" >= 0
);
