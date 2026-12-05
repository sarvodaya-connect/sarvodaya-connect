import { BadRequestException } from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { describe, expect, it } from 'vitest';

import { ActivityInputDto, ApproveActivityDto } from './activities.dto.js';
import {
  activityEntry,
  finalClassification,
} from './activity-classification.js';

/** Issue #275: catalogue entry, Other, and clients released before them. */
const base = { year: 2026, month: 11, allocatedCost: 0 };
const entryFor = (body: object) =>
  activityEntry(plainToInstance(ActivityInputDto, { ...base, ...body }));
const errorsFor = async (body: object) =>
  JSON.stringify(
    await validate(plainToInstance(ActivityInputDto, { ...base, ...body })),
  );
const message = (run: () => unknown) => {
  try {
    run();
  } catch (error) {
    expect(error).toBeInstanceOf(BadRequestException);
    return (error as BadRequestException).message;
  }
  throw new Error('expected a refusal');
};

describe('issue #275: what an activity entry saves', () => {
  it('a catalogue reference supplies the title and classification; the description is optional', async () => {
    expect(await errorsFor({ catalogueRef: '10.1' })).toBe('[]');
    expect(entryFor({ catalogueRef: '10.1', name: 'Ignored' })).toEqual({
      catalogueRef: '10.1',
      name: 'Organising Tree-Planting And Reforestation Campaigns',
      description: '',
      sector: null,
      dimension: 'SOCIAL',
      appliedCategories: ['ENVIRONMENT'],
      appliedSdgs: [15, 13],
    });
  });

  it('refuses a reference that is not in the catalogue', () => {
    expect(message(() => entryFor({ catalogueRef: '99.9' }))).toBe(
      'Choose an activity from the list, or choose Other',
    );
  });

  it('Other needs a title and a description of at least 10 characters, and applies nothing', () => {
    expect(
      message(() =>
        entryFor({ catalogueRef: 'OTHER', description: 'Long enough text' }),
      ),
    ).toMatch(/activity title/);
    expect(
      message(() =>
        entryFor({
          catalogueRef: 'OTHER',
          name: 'Fictional pond survey',
          description: 'Too short',
        }),
      ),
    ).toBe('Describe the activity in at least 10 characters');
    expect(
      entryFor({
        catalogueRef: 'OTHER',
        name: 'Fictional pond survey',
        description: 'Fictional survey of the village pond.',
      }),
    ).toMatchObject({
      catalogueRef: 'OTHER',
      dimension: null,
      appliedCategories: [],
      appliedSdgs: [],
    });
  });

  it('keeps the earlier fields working for installed clients', async () => {
    expect(await errorsFor({ name: 'Camp' })).toContain('Choose the sector');
    const legacy = {
      name: 'Fictional youth camp',
      description: 'Fictional camp for the youth group.',
      sector: 'Child wellbeing',
      dimension: 'SOCIAL',
    };
    expect(await errorsFor(legacy)).toBe('[]');
    expect(entryFor(legacy)).toMatchObject({
      catalogueRef: null,
      sector: 'Child wellbeing',
      dimension: 'SOCIAL',
      appliedCategories: [],
    });
  });
});

describe('issue #275: what an approval saves', () => {
  const catalogue = {
    catalogueRef: '10.1',
    dimension: 'SOCIAL' as const,
    appliedCategories: ['ENVIRONMENT' as const],
    appliedSdgs: [15, 13],
  };
  const other = {
    catalogueRef: 'OTHER',
    dimension: null,
    appliedCategories: [],
    appliedSdgs: [],
  };
  const legacy = { ...other, catalogueRef: null, dimension: 'SOCIAL' as const };

  it('keeps the applied classification and adds the SPC’s sectors and SDGs, once each', () => {
    expect(finalClassification(catalogue, {})).toEqual({
      dimension: 'SOCIAL',
      dimensions: ['SOCIAL'],
      categories: ['ENVIRONMENT'],
      sdgs: [13, 15],
    });
    expect(
      finalClassification(catalogue, {
        dimensions: ['SOCIAL'],
        categories: ['COMMUNITY_EDUCATION', 'ENVIRONMENT'],
        sdgs: [4, 15],
      }),
    ).toEqual({
      dimension: 'SOCIAL',
      dimensions: ['SOCIAL'],
      categories: ['COMMUNITY_EDUCATION', 'ENVIRONMENT'],
      sdgs: [4, 13, 15],
    });
  });

  it('cannot remove what was applied: a shorter list only adds', () => {
    expect(
      finalClassification(catalogue, { categories: [], sdgs: [] }),
    ).toMatchObject({ categories: ['ENVIRONMENT'], sdgs: [13, 15] });
  });

  it('refuses a different dimension for a catalogue activity', () => {
    expect(
      message(() =>
        finalClassification(catalogue, { dimensions: ['ECONOMIC'] }),
      ),
    ).toMatch(/cannot be changed/);
  });

  it('Other: the SPC chooses one dimension and at least one sector and SDG', () => {
    expect(
      message(() =>
        finalClassification(other, { categories: ['CULTURE'], sdgs: [11] }),
      ),
    ).toMatch(/one dimension/);
    expect(
      message(() =>
        finalClassification(other, {
          dimensions: ['SOCIAL', 'ECONOMIC'],
          categories: ['CULTURE'],
          sdgs: [11],
        }),
      ),
    ).toMatch(/one dimension/);
    expect(
      message(() =>
        finalClassification(other, { dimensions: ['SOCIAL'], sdgs: [11] }),
      ),
    ).toMatch(/sector/);
    expect(
      message(() =>
        finalClassification(other, {
          dimensions: ['SOCIAL'],
          categories: ['CULTURE'],
        }),
      ),
    ).toMatch(/UN SDG/);
    expect(
      finalClassification(other, {
        dimensions: ['ECONOMIC'],
        categories: ['ECONOMY', 'CULTURE'],
        sdgs: [8, 1],
      }),
    ).toEqual({
      dimension: 'ECONOMIC',
      dimensions: ['ECONOMIC'],
      categories: ['CULTURE', 'ECONOMY'],
      sdgs: [1, 8],
    });
  });

  it('older activities keep the earlier rule: at least one SDG', () => {
    expect(message(() => finalClassification(legacy, {}))).toMatch(/UN SDG/);
    expect(finalClassification(legacy, { sdgs: [16, 4] })).toEqual({
      dimension: 'SOCIAL',
      dimensions: [],
      categories: [],
      sdgs: [4, 16],
    });
  });

  it('accepts an approval body with only additions', async () => {
    expect(
      await validate(
        plainToInstance(ApproveActivityDto, { categories: ['CULTURE'] }),
      ),
    ).toEqual([]);
  });
});
