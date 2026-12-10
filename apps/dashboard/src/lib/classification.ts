import type { ActivityCategory, ActivityClassification, ActivityDimension, AppliedClassification } from "@sarvodaya-connect/api-contracts";

import { catalogueActivity, OTHER_ACTIVITY_REF, SPC_CATEGORY_CODES } from "./activity-catalogue";
import { SDG_COLOURS } from "./sdg";
import { SARVODAYA_SECTORS } from "./v5-constants";

/**
 * The Social Impact Tracking Methodology v1.1 legend (page 2): one colour and
 * icon per development dimension and Sarvodaya sector, sampled from the PDF.
 * The UN SDG colours are the official ones in lib/sdg.ts. Every screen takes
 * a category's look from here, so a category looks the same everywhere.
 *
 * docs/classification-icons.md lists the same values for the phone app.
 */
export const DIMENSION_COLOURS: Record<ActivityDimension, string> = {
  SOCIAL: "#2F6690",
  ECONOMIC: "#B86E14",
  GOVERNANCE: "#5B3F8F",
};

export const SECTOR_COLOURS: Record<ActivityCategory, string> = {
  COMMUNITY_EDUCATION: "#2B6CB0",
  CHILD_WELLBEING: "#D97A1F",
  CULTURE: "#B0306F",
  ECONOMY: "#2E7D4F",
  GOVERNANCE: "#4C3A8C",
  HEALTH_AND_NUTRITION: "#C0392B",
  HOUSING_AND_INFRASTRUCTURE: "#4A5568",
  SPIRITUAL_DEVELOPMENT: "#B7791F",
  AGRICULTURE: "#5A8F29",
  ENVIRONMENT: "#1F7A72",
};

const FALLBACK = "#5B675F";

export const dimensionColour = (dimension: ActivityDimension) => DIMENSION_COLOURS[dimension] ?? FALLBACK;
export const sectorColour = (code: ActivityCategory) => SECTOR_COLOURS[code] ?? FALLBACK;
export const sdgColour = (sdg: number) => SDG_COLOURS[sdg] ?? FALLBACK;

/** The sector's number in the methodology (1–10), or undefined for an unknown code. */
export function sectorNumber(code: string): number | undefined {
  const index = (SPC_CATEGORY_CODES as readonly string[]).indexOf(code);
  return index < 0 ? undefined : index + 1;
}

export function isSectorCode(code: string): code is ActivityCategory {
  return sectorNumber(code) !== undefined;
}

/** A sector as recorded before the catalogue ("Health and nutrition") as its code, when known. */
export function sectorCodeFromLabel(label: string | null | undefined): ActivityCategory | undefined {
  if (!label) return undefined;
  const index = (SARVODAYA_SECTORS as readonly string[]).indexOf(label);
  if (index >= 0) return SPC_CATEGORY_CODES[index];
  return isSectorCode(label) ? label : undefined;
}

export type ClassifiedSector = { code: ActivityCategory; primary: boolean };
export type ClassifiedSdg = { sdg: number; primary: boolean };

/**
 * An activity's classification with its primary and secondary parts, as the
 * methodology's activity mapping shows them.
 *
 * - A catalogue activity's primary sector and SDG are its catalogue entry's
 *   first ones (the shared catalogue lists the primary first; the entry and
 *   the PDF agree for all 51 activities). Everything else is secondary,
 *   including what the SPC added on approval.
 * - An activity recorded before the catalogue has one sector, which is its
 *   primary. Its SDGs, chosen by the SPC, have no primary.
 * - Other has no primary: the SPC chooses its sectors and SDGs as one list.
 *
 * Nothing is added or removed: the lists are the activity's own, reordered
 * so the primary comes first.
 */
export type ResolvedClassification = {
  dimension?: ActivityDimension;
  sectors: ClassifiedSector[];
  /** Recorded legacy sector text when no methodology sector code resolved. */
  fallbackSector?: string;
  sdgs: ClassifiedSdg[];
};

export type ClassifiableActivity = {
  catalogueRef?: string | null;
  applied?: AppliedClassification | null;
  classification?: ActivityClassification | null;
  sdgs?: readonly number[] | null;
  sector?: string | null;
  dimension?: ActivityDimension | null;
};

function unique<T>(values: readonly T[]) {
  return [...new Set(values)];
}

/** Primary first, then the catalogue's own order, then the rest as given. */
function ordered<T>(values: readonly T[], catalogueOrder: readonly T[], primary: T | undefined) {
  const rank = (value: T) => {
    if (value === primary) return -1;
    const index = catalogueOrder.indexOf(value);
    return index < 0 ? catalogueOrder.length : index;
  };
  return values
    .map((value, position) => ({ value, position }))
    .sort((a, b) => rank(a.value) - rank(b.value) || a.position - b.position)
    .map(({ value }) => value);
}

export function resolveClassification(activity: ClassifiableActivity): ResolvedClassification {
  const entry = activity.catalogueRef && activity.catalogueRef !== OTHER_ACTIVITY_REF ? catalogueActivity(activity.catalogueRef) : undefined;
  const legacySector = sectorCodeFromLabel(activity.sector);

  const recordedSectors = unique([...(activity.applied?.categories ?? []), ...(activity.classification?.categories ?? [])]).filter(isSectorCode);
  const sectors = recordedSectors.length ? recordedSectors : legacySector ? [legacySector] : [];
  const rawSector = activity.sector?.trim() || undefined;
  const fallbackSector = sectors.length === 0 && rawSector ? rawSector : undefined;
  const primarySector = entry
    ? sectors.includes(entry.sectors[0]!)
      ? entry.sectors[0]
      : undefined
    : !activity.catalogueRef && legacySector && sectors.includes(legacySector)
      ? legacySector
      : undefined;

  const sdgs = unique([...(activity.applied?.sdgs ?? []), ...(activity.sdgs ?? [])]);
  const primarySdg = entry && sdgs.includes(entry.sdgs[0]!) ? entry.sdgs[0] : undefined;
  const sdgOrder = entry ? entry.sdgs : [];

  return {
    dimension: activity.dimension ?? activity.applied?.dimension ?? activity.classification?.dimensions?.[0] ?? entry?.dimension,
    sectors: ordered(sectors, entry?.sectors ?? [], primarySector).map((code) => ({ code, primary: code === primarySector })),
    ...(fallbackSector ? { fallbackSector } : {}),
    sdgs: ordered(
      primarySdg === undefined && !entry ? [...sdgs].sort((a, b) => a - b) : sdgs,
      sdgOrder,
      primarySdg,
    ).map((sdg) => ({ sdg, primary: sdg === primarySdg })),
  };
}

/** A catalogue entry's own classification, for the activity picker. */
export function catalogueClassification(ref: string): ResolvedClassification {
  const entry = catalogueActivity(ref);
  if (!entry) return { sectors: [], sdgs: [] };
  return resolveClassification({
    catalogueRef: ref,
    applied: { dimension: entry.dimension, categories: [...entry.sectors], sdgs: [...entry.sdgs] },
  });
}
