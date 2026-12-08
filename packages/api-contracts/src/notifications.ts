/**
 * Issue #277 (Notifications V2, docs/notifications-v2.md): the notification a
 * user reads, and the one place that says where a notification opens. In-app
 * only; there is no push, email or SMS.
 *
 * This file has no runtime imports, so the dashboard can load it directly.
 * The phone has the same parser in Dart
 * (apps/mobile/lib/src/notifications/notification_destination.dart), checked
 * against the same cases (test/notification-links.json).
 */

export const NOTIFICATION_CATEGORIES = ["APPROVAL", "RETURNED", "AUDIT", "REQUEST", "EMERGENCY", "STALE_DATA", "SYSTEM"] as const;
export type NotificationCategory = (typeof NOTIFICATION_CATEGORIES)[number];

/**
 * One notification as returned to its recipient by `GET /notifications`.
 * If its linked record is unavailable, the server returns a generic title
 * and omits the body, link and target IDs. The recipient can still mark it read.
 */
export interface UserNotification {
  id: string;
  category: NotificationCategory;
  /** One of NOTIFICATION_TOPICS in national.ts, when the notification has one. */
  topic?: string;
  title: string;
  body?: string;
  /** A path inside the app. Never another site. See `notificationDestination`. */
  linkPath?: string;
  societyId?: string;
  documentId?: string;
  read: boolean;
  /** When it was first read. Marking it read again does not change this. */
  readAt?: string;
  createdAt: string;
}

export interface NotificationPage {
  data: UserNotification[];
  meta: {
    page: number;
    pageSize: number;
    totalItems: number;
    totalPages: number;
    /** All of the user's unread notifications, whatever the page or filter. */
    unreadCount: number;
  };
}

/**
 * Where a V2 notification opens. Both clients load the record from the API
 * when it opens, under the reader's current access: a link never grants
 * access, and a record that is gone or out of scope shows a plain message.
 */
export type NotificationDestination =
  /** Event 1: the SPC's review of one activity. */
  | { kind: "ACTIVITY_REVIEW"; activityId: string }
  /** Events 2 and 3: the society's work plan. */
  | { kind: "SOCIETY_WORK_PLAN"; societyId: string }
  /** Event 4: the society's documents. */
  | { kind: "SOCIETY_DOCUMENTS"; societyId: string }
  /** Events 5 to 8: one incident, on its response actions for event 8. */
  | { kind: "INCIDENT"; incidentId: string; actions: boolean }
  /** Events 9 to 11: the society record. */
  | { kind: "SOCIETY"; societyId: string };

const ID = "([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})";
const ROUTES: readonly [RegExp, (id: string) => NotificationDestination][] = [
  [new RegExp(`^/activities-to-approve/${ID}$`, "i"), (activityId) => ({ kind: "ACTIVITY_REVIEW", activityId })],
  [new RegExp(`^/societies/${ID}/work-plan$`, "i"), (societyId) => ({ kind: "SOCIETY_WORK_PLAN", societyId })],
  [new RegExp(`^/documents\\?society=${ID}$`, "i"), (societyId) => ({ kind: "SOCIETY_DOCUMENTS", societyId })],
  [new RegExp(`^/emergencies/${ID}\\?tab=actions$`, "i"), (incidentId) => ({ kind: "INCIDENT", incidentId, actions: true })],
  [new RegExp(`^/emergencies/${ID}$`, "i"), (incidentId) => ({ kind: "INCIDENT", incidentId, actions: false })],
  [new RegExp(`^/societies/${ID}$`, "i"), (societyId) => ({ kind: "SOCIETY", societyId })],
];

/** A path inside the app: it starts with one "/", and is not another site in disguise. */
export function isInternalPath(path: string | null | undefined): path is string {
  return !!path && path.startsWith("/") && !path.startsWith("//") && !path.includes("\\") && !/[\u0000-\u001f]/.test(path);
}

/**
 * The V2 destination of a notification's `linkPath`, or null when the path is
 * not one of the V2 routes (an unknown path, another site, or a notification
 * outside the V2 matrix). A client that gets null stays on the notifications
 * list, or, for an internal path it already knew, opens it as before.
 */
export function notificationDestination(linkPath: string | null | undefined): NotificationDestination | null {
  if (!isInternalPath(linkPath)) return null;
  for (const [pattern, build] of ROUTES) {
    const match = pattern.exec(linkPath);
    if (match) return build(match[1]!.toLowerCase());
  }
  return null;
}
