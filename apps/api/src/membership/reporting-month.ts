const SRI_LANKA_OFFSET_MS = 5.5 * 60 * 60 * 1000;

/** "2026-12": the month in Sri Lanka at the given time. */
export function reportingMonth(now = new Date()) {
  return new Date(now.getTime() + SRI_LANKA_OFFSET_MS)
    .toISOString()
    .slice(0, 7);
}

/** The month before "2026-01" is "2025-12". */
export function previousMonth(month: string) {
  const [year, number] = month.split('-').map(Number) as [number, number];
  const date = new Date(Date.UTC(year, number - 2, 1));
  return date.toISOString().slice(0, 7);
}

/** The first day of the month, as stored in the DATE column. */
export const monthDate = (month: string) => new Date(`${month}-01T00:00:00Z`);

export const monthKey = (date: Date) => date.toISOString().slice(0, 7);

/**
 * A society submits for the current month, or catches up on the month just
 * before it. Earlier or future months are refused.
 */
export function submittableMonths(now = new Date()) {
  const current = reportingMonth(now);
  return [current, previousMonth(current)];
}
