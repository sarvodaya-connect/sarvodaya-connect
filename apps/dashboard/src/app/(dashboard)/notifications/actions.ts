"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";

import { getCurrentViewer } from "@/lib/current-viewer";
import { isInternalPath, type NotificationDestination, notificationDestination } from "@/lib/notification-links";
import { platformApi, PlatformApiError } from "@/lib/platform-api";

/** The record a V2 notification opens, asked for as the signed-in user. */
const RECORD: Record<NotificationDestination["kind"], (d: NotificationDestination) => string> = {
  ACTIVITY_REVIEW: (d) => `/activities/${"activityId" in d ? d.activityId : ""}`,
  SOCIETY_WORK_PLAN: (d) => `/societies/${"societyId" in d ? d.societyId : ""}/record`,
  SOCIETY_DOCUMENTS: (d) => `/societies/${"societyId" in d ? d.societyId : ""}/record`,
  SOCIETY: (d) => `/societies/${"societyId" in d ? d.societyId : ""}/record`,
  INCIDENT: (d) => `/emergencies/incidents/${"incidentId" in d ? d.incidentId : ""}`,
};

/**
 * Issue #277: whether the reader can open the linked record now. A link never
 * grants access: the API answers under their current role, societies and
 * temporary district access. Only a clear refusal (403) or a missing record
 * (404) counts as unavailable; any other trouble is left to the page itself.
 */
async function canOpen(destination: NotificationDestination) {
  try {
    await platformApi(RECORD[destination.kind](destination));
    return true;
  } catch (error) {
    return !(error instanceof PlatformApiError && (error.status === 403 || error.status === 404));
  }
}

/** V5 D19 "Mark all read" for the signed-in user only (the API checks). */
export async function markAllAlertsRead() {
  await getCurrentViewer();
  await platformApi("/notifications/read-all", { method: "POST" });
  revalidatePath("/", "layout");
}

/**
 * Opens an alert: marks it read, then goes to the page it links to.
 *
 * Issue #277: it is marked read even when its record can no longer be
 * opened, so nobody is left with an alert they cannot clear. A V2
 * destination is checked first, and one that is gone or out of the reader's
 * access leads back to Alerts with a plain message. Other internal pages
 * (alerts outside the V2 matrix) open as before; anything else stays on
 * Alerts.
 */
export async function openAlert(formData: FormData) {
  await getCurrentViewer();
  const id = String(formData.get("id") ?? "");
  const link = String(formData.get("link") ?? "");
  if (/^[0-9a-f-]{36}$/i.test(id)) await platformApi(`/notifications/${id}/read`, { method: "POST" }).catch(() => undefined);
  revalidatePath("/", "layout");
  const destination = notificationDestination(link);
  if (destination) redirect((await canOpen(destination)) ? link : "/notifications?unavailable=1");
  // Only paths inside the dashboard, never another site.
  redirect(isInternalPath(link) ? link : "/notifications");
}
