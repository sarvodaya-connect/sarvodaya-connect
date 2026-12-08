import type { ActivityCategory } from "@sarvodaya-connect/api-contracts";

/**
 * Issue #275: the standard activity catalogue, straight from the shared
 * contract (packages/api-contracts/src/activity-catalogue.ts). That file has
 * no runtime imports, so the dashboard build can load it directly, unlike the
 * package's index.
 */
export {
  ACTIVITY_CATALOGUE,
  ACTIVITY_CATALOGUE_VERSION,
  type CatalogueActivity,
  catalogueActivity,
  OTHER_ACTIVITY_REF,
  PROGRAMME_AREAS,
  type ProgrammeArea,
  programmeArea,
} from "../../../../packages/api-contracts/src/activity-catalogue";

/** The 10 sector codes, in the same order as SARVODAYA_SECTORS and `sector.1`–`sector.10`. */
export const SPC_CATEGORY_CODES: readonly ActivityCategory[] = [
  "COMMUNITY_EDUCATION",
  "CHILD_WELLBEING",
  "CULTURE",
  "ECONOMY",
  "GOVERNANCE",
  "HEALTH_AND_NUTRITION",
  "HOUSING_AND_INFRASTRUCTURE",
  "SPIRITUAL_DEVELOPMENT",
  "AGRICULTURE",
  "ENVIRONMENT",
];
