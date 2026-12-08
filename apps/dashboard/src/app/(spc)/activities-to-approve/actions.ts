"use server";

import { revalidatePath } from "next/cache";
import type { ActivityApprovalInput } from "@sarvodaya-connect/api-contracts";
import { redirect } from "next/navigation";

import type { ApproveResult } from "@/components/dashboard/activities/activity-review";
import { getT } from "@/i18n/server";
import { asSpc } from "@/lib/activities-api";
import { getSpcViewer } from "@/lib/current-viewer";
import { PlatformApiError, platformApi } from "@/lib/platform-api";

function withSpc(init: RequestInit): RequestInit {
  const demo = asSpc();
  return { ...init, headers: { ...(demo.headers as Record<string, string> | undefined), ...(init.headers as Record<string, string> | undefined) } };
}

/**
 * V6 SP07r: the SPC approves with the Sarvodaya dimensions, categories and UN
 * SDGs they chose. Issue #275: for a catalogue activity the lists only add to
 * what was applied; for Other they are the SPC's classification. The API
 * checks the SPC is assigned, enforces those rules and refuses a second
 * decision or an activity changed since `version` was read.
 */
export async function approveActivity(id: string, version: string | undefined, input: ActivityApprovalInput): Promise<ApproveResult> {
  await getSpcViewer();
  const body: ActivityApprovalInput = {
    ...(version ? { reviewedVersion: version } : {}),
    ...(input.dimensions?.length ? { dimensions: input.dimensions } : {}),
    ...(input.categories?.length ? { categories: input.categories } : {}),
    ...(input.sdgs?.length ? { sdgs: input.sdgs } : {}),
  };
  try {
    await platformApi(`/activities/${id}/approve`, withSpc({ method: "POST", body: JSON.stringify(body) }));
  } catch (error) {
    if (error instanceof PlatformApiError) {
      // Decided, changed or no longer ours: nothing was saved. The page is not
      // revalidated here, so the reviewer keeps their choices and is blocked
      // until they choose Reload Activity.
      if ([403, 404, 409].includes(error.status)) return { kind: "stale", error: error.message };
      if (error.status === 400) return { kind: "invalid", error: error.message };
    }
    return { kind: "failed" };
  }
  revalidatePath("/activities-to-approve", "layout");
  redirect(`/activities-to-approve?approved=${id}`);
}

/** V5 M51b on the desktop: the activity goes back to the Society Officer to change. */
export async function sendBackActivity(id: string, comment: string): Promise<{ error?: string }> {
  const [, t] = await Promise.all([getSpcViewer(), getT()]);
  const text = comment.trim().slice(0, 500);
  try {
    await platformApi(
      `/activities/${id}/send-back`,
      withSpc({ method: "POST", body: JSON.stringify(text ? { comment: text } : {}) }),
    );
  } catch (error) {
    return { error: error instanceof Error ? error.message : t("act.r.sendBackFailed") };
  }
  revalidatePath("/activities-to-approve", "layout");
  redirect(`/activities-to-approve?sentBack=${id}`);
}
