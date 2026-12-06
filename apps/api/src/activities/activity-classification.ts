import { BadRequestException } from '@nestjs/common';

import type {
  ActivityCategory,
  ActivityDimension,
} from '../generated/prisma/enums.js';
import type { ActivityInputDto, ApproveActivityDto } from './activities.dto.js';
import { catalogueActivity, OTHER_ACTIVITY_REF } from './activity-catalogue.js';

/** Fewest characters in an Other activity's description (issue #275). */
export const OTHER_DESCRIPTION_MIN = 10;

/** The 10 sectors in the order clients show them. */
const SECTOR_ORDER: readonly ActivityCategory[] = [
  'COMMUNITY_EDUCATION',
  'CHILD_WELLBEING',
  'CULTURE',
  'ECONOMY',
  'GOVERNANCE',
  'HEALTH_AND_NUTRITION',
  'HOUSING_AND_INFRASTRUCTURE',
  'SPIRITUAL_DEVELOPMENT',
  'AGRICULTURE',
  'ENVIRONMENT',
];

/** What is saved for the activity's name, text and classification. */
export interface ActivityEntryFields {
  catalogueRef: string | null;
  name: string;
  description: string;
  sector: string | null;
  dimension: ActivityDimension | null;
  appliedCategories: ActivityCategory[];
  appliedSdgs: number[];
}

/**
 * Issue #275: the name, description and applied classification of an
 * activity from what the Society Officer sent. A catalogue reference supplies
 * the name, dimension, sectors and SDGs; the officer picks no classification.
 */
export function activityEntry(input: ActivityInputDto): ActivityEntryFields {
  const ref = input.catalogueRef;
  if (ref === undefined) {
    // Installed clients released before the catalogue: the earlier fields.
    return {
      catalogueRef: null,
      name: input.name!,
      description: input.description!,
      sector: input.sector!,
      dimension: input.dimension!,
      appliedCategories: [],
      appliedSdgs: [],
    };
  }
  const description = input.description?.trim() ?? '';
  if (ref === OTHER_ACTIVITY_REF) {
    const name = input.name?.trim() ?? '';
    if (name.length < 3) {
      throw new BadRequestException(
        'Enter the activity title (at least 3 characters)',
      );
    }
    if (description.length < OTHER_DESCRIPTION_MIN) {
      throw new BadRequestException(
        `Describe the activity in at least ${OTHER_DESCRIPTION_MIN} characters`,
      );
    }
    return {
      catalogueRef: OTHER_ACTIVITY_REF,
      name,
      description,
      sector: null,
      dimension: null,
      appliedCategories: [],
      appliedSdgs: [],
    };
  }
  const entry = catalogueActivity(ref);
  if (!entry) {
    throw new BadRequestException(
      'Choose an activity from the list, or choose Other',
    );
  }
  return {
    catalogueRef: entry.ref,
    name: entry.name,
    description,
    sector: null,
    dimension: entry.dimension,
    appliedCategories: [...entry.sectors],
    appliedSdgs: [...entry.sdgs],
  };
}

export interface ActivityToApprove {
  catalogueRef: string | null;
  dimension: ActivityDimension | null;
  appliedCategories: ActivityCategory[];
  appliedSdgs: number[];
}

export interface FinalClassification {
  /** Saved in `dimension` (Other gets the SPC's choice). */
  dimension: ActivityDimension | null;
  dimensions: ActivityDimension[];
  categories: ActivityCategory[];
  sdgs: number[];
}

const sortSectors = (list: Iterable<ActivityCategory>) =>
  [...new Set(list)].sort(
    (a, b) => SECTOR_ORDER.indexOf(a) - SECTOR_ORDER.indexOf(b),
  );
const sortSdgs = (list: Iterable<number>) =>
  [...new Set(list)].sort((a, b) => a - b);

/**
 * Issue #275: the classification an approval saves.
 *
 * - Catalogue activity: the applied dimension, sectors and SDGs are fixed.
 *   The SPC's lists only add to them; a different dimension is refused.
 * - Other: the SPC chooses one dimension and at least one sector and SDG
 *   (the client's decision for #275).
 * - Activities recorded before the catalogue keep the earlier rule.
 */
export function finalClassification(
  activity: ActivityToApprove,
  input: ApproveActivityDto,
): FinalClassification {
  const chosenDimensions = input.dimensions ?? [];
  const chosenCategories = input.categories ?? [];
  const chosenSdgs = input.sdgs ?? [];
  const entry = catalogueActivity(activity.catalogueRef);
  if (entry) {
    const dimension = activity.dimension ?? entry.dimension;
    if (chosenDimensions.some((d) => d !== dimension)) {
      throw new BadRequestException(
        'The dimension comes from the activity catalogue and cannot be changed',
      );
    }
    return {
      dimension,
      dimensions: [dimension],
      categories: sortSectors([
        ...activity.appliedCategories,
        ...chosenCategories,
      ]),
      sdgs: sortSdgs([...activity.appliedSdgs, ...chosenSdgs]),
    };
  }
  if (activity.catalogueRef === OTHER_ACTIVITY_REF) {
    if (chosenDimensions.length !== 1) {
      throw new BadRequestException(
        'Choose one dimension for an activity that is not in the catalogue',
      );
    }
    if (chosenCategories.length === 0) {
      throw new BadRequestException('Choose at least one Sarvodaya sector');
    }
    if (chosenSdgs.length === 0) {
      throw new BadRequestException('Choose at least one UN SDG to approve');
    }
    return {
      dimension: chosenDimensions[0]!,
      dimensions: [chosenDimensions[0]!],
      categories: sortSectors(chosenCategories),
      sdgs: sortSdgs(chosenSdgs),
    };
  }
  // Before the catalogue: at least one SDG; dimensions and categories together or not at all.
  if (chosenSdgs.length === 0) {
    throw new BadRequestException('Choose at least one UN SDG to approve');
  }
  if ((input.dimensions === undefined) !== (input.categories === undefined)) {
    throw new BadRequestException(
      'Choose both the dimensions and the sectors, or neither',
    );
  }
  if (
    input.dimensions !== undefined &&
    (chosenDimensions.length === 0 || chosenCategories.length === 0)
  ) {
    throw new BadRequestException(
      'Choose at least one dimension and one sector',
    );
  }
  return {
    dimension: activity.dimension,
    dimensions: chosenDimensions,
    categories: chosenCategories,
    sdgs: sortSdgs(chosenSdgs),
  };
}
