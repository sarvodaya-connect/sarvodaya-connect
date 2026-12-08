import { describe, expect, it } from 'vitest';

import { notificationKey } from './notification-keys.js';

describe('issue #277: notification keys', () => {
  it('names one assignment of helpers whatever order they were listed in', () => {
    const a = notificationKey.helpersAssigned('i1', 'a1', ['s2', 's1']);
    expect(a).toBe(notificationKey.helpersAssigned('i1', 'a1', ['s1', 's2']));
    expect(a).not.toBe(notificationKey.helpersAssigned('i1', 'a1', ['s1']));
    expect(a).not.toBe(
      notificationKey.helpersAssigned('i1', 'a2', ['s1', 's2']),
    );
  });

  it('tells a second send-back or a later reminder apart from the first', () => {
    const first = new Date('2026-12-08T04:00:00.000Z');
    const later = new Date('2026-12-08T04:05:00.000Z');
    expect(notificationKey.activitySentBack('x', first)).not.toBe(
      notificationKey.activitySentBack('x', later),
    );
    expect(notificationKey.incidentReminder('x', first)).not.toBe(
      notificationKey.incidentReminder('x', later),
    );
  });

  it('fits the column for the longest ids', () => {
    const id = '11111111-1111-4111-8111-111111111111';
    const keys = [
      notificationKey.helpersAssigned(id, id, [id, id]),
      notificationKey.informationRequest(id, id),
      notificationKey.activitySentBack(id, new Date()),
    ];
    for (const key of keys) expect(key.length).toBeLessThanOrEqual(191);
  });
});
