import { createHash } from 'node:crypto';

import { byCodeUnit } from '../common/compare.js';

/**
 * Issue #277 (docs/notifications-v2.md, section 3.2): the key that names each
 * V2 event, so one recipient gets it once however often the write is
 * repeated. Keys are built from the record the event is about; a create
 * request sent twice is caught earlier, by its `clientMutationId`.
 */
export const notificationKey = {
  activityCreated: (activityId: string) => `activity:${activityId}:created`,
  activityApproved: (activityId: string) => `activity:${activityId}:approved`,
  /** An activity can be sent back more than once, so the decision time is part of the key. */
  activitySentBack: (activityId: string, decidedAt: Date) =>
    `activity:${activityId}:sent-back:${decidedAt.toISOString()}`,
  documentUploaded: (documentId: string) => `document:${documentId}:uploaded`,
  incidentOpened: (incidentId: string) => `incident:${incidentId}:opened`,
  incidentClosed: (incidentId: string) => `incident:${incidentId}:closed`,
  /** The reminder's own time: a later, intended reminder is a new event. */
  incidentReminder: (incidentId: string, sentAt: Date) =>
    `incident:${incidentId}:remind:${sentAt.toISOString()}`,
  /** One assignment of helpers to a need, whatever order they were listed in. */
  helpersAssigned: (
    incidentId: string,
    actionId: string,
    helperIds: string[],
  ) =>
    `incident:${incidentId}:helpers:${actionId}:${createHash('sha256')
      // Plain code-unit order: the same on every server, whatever its locale.
      .update([...helperIds].sort(byCodeUnit).join(','))
      .digest('hex')
      .slice(0, 16)}`,
  informationRequest: (requestId: string, societyId: string) =>
    `info-request:${requestId}:society:${societyId}`,
  gradeRequested: (requestId: string) => `grade-request:${requestId}:requested`,
  gradeDecided: (requestId: string) => `grade-request:${requestId}:decided`,
};

/** How close together two manual assessment reminders may be (issue #277, event 7). */
export const REMINDER_SPACING_MS = 60_000;
