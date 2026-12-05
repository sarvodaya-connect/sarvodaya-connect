import { describe, expect, it } from 'vitest';

import {
  monthDate,
  previousMonth,
  reportingMonth,
  submittableMonths,
} from './reporting-month.js';

describe('reporting month (issue #273)', () => {
  it('follows Sri Lanka time at the turn of the month', () => {
    // 30 Nov 18:29 UTC is 23:59 in Sri Lanka; a minute later is 1 December.
    expect(reportingMonth(new Date('2026-11-30T18:29:00Z'))).toBe('2026-11');
    expect(reportingMonth(new Date('2026-11-30T18:30:00Z'))).toBe('2026-12');
  });

  it('opens this month and the month before, across a year', () => {
    expect(previousMonth('2027-01')).toBe('2026-12');
    expect(submittableMonths(new Date('2027-01-10T04:00:00Z'))).toEqual([
      '2027-01',
      '2026-12',
    ]);
  });

  it('stores the first day of the month', () => {
    expect(monthDate('2026-12').toISOString()).toBe('2026-12-01T00:00:00.000Z');
  });
});
