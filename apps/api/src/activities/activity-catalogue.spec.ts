import { describe, expect, it } from 'vitest';

import * as shared from '../../../../packages/api-contracts/src/activity-catalogue.js';
import {
  ACTIVITY_CATALOGUE,
  ACTIVITY_CATALOGUE_VERSION,
  catalogueActivity,
  OTHER_ACTIVITY_REF,
  PROGRAMME_AREAS,
} from './activity-catalogue.js';

describe('issue #275: the activity catalogue', () => {
  it('is the same as the shared contract copy', () => {
    expect(ACTIVITY_CATALOGUE).toEqual(shared.ACTIVITY_CATALOGUE);
    expect(PROGRAMME_AREAS).toEqual(shared.PROGRAMME_AREAS);
    expect(ACTIVITY_CATALOGUE_VERSION).toBe(shared.ACTIVITY_CATALOGUE_VERSION);
    expect(OTHER_ACTIVITY_REF).toBe(shared.OTHER_ACTIVITY_REF);
  });

  it('has the 51 activities of methodology v1.1, each reference once', () => {
    expect(ACTIVITY_CATALOGUE).toHaveLength(51);
    expect(new Set(ACTIVITY_CATALOGUE.map((a) => a.ref)).size).toBe(51);
    expect(new Set(ACTIVITY_CATALOGUE.map((a) => a.area)).size).toBe(14);
    const byDimension = (d: string) =>
      ACTIVITY_CATALOGUE.filter((a) => a.dimension === d).length;
    expect([
      byDimension('SOCIAL'),
      byDimension('ECONOMIC'),
      byDimension('GOVERNANCE'),
    ]).toEqual([34, 10, 7]);
    for (const entry of ACTIVITY_CATALOGUE) {
      expect(entry.ref.split('.')[0]).toBe(String(entry.area));
      expect(new Set(entry.sectors).size).toBe(entry.sectors.length);
      expect(new Set(entry.sdgs).size).toBe(entry.sdgs.length);
      expect(entry.sdgs.every((n) => n >= 1 && n <= 17 && n !== 7)).toBe(true);
    }
  });

  it('applies the source example: 10.1 is Social, Environment, SDG 15 and 13', () => {
    expect(catalogueActivity('10.1')).toMatchObject({
      name: 'Organising Tree-Planting And Reforestation Campaigns',
      dimension: 'SOCIAL',
      sectors: ['ENVIRONMENT'],
      sdgs: [15, 13],
    });
    expect(catalogueActivity('OTHER')).toBeUndefined();
    expect(catalogueActivity('99.9')).toBeUndefined();
  });
});
