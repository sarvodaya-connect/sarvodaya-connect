"use server";

import { revalidatePath } from "next/cache";
import type { ActivityApprovalInput } from "@sarvodaya-connect/api-contracts";
import { redirect } from "next/navigation";

import { getT } from "@/i18n/server";
import { asSpc } from "@/lib/activities-api";
import { getSpcViewer } from "@/lib/current-viewer";
import { PlatformApiError, platformApi } from "@/lib/platform-api";
import { apiErrorText } from "@/lib/api-messages";

function withSpc(init: RequestInit): RequestInit {
  const demo = asSpc();
  return { ...init, headers: { ...(demo.headers as Record<string, string> | undefined), ...(init.headers as Record<string, string> | undefined) } };
}

/**
 * V5 SP07: the SPC approves. Issue #275: for a catalogue activity the lists
 * only add to what was applied; for Other they are the SPC's classification.
 * The API checks the SPC is assigned, enforces those rules and refuses a
 * second decision or an activity changed since it was read.
 */
export async function approveActivity(id: string, version: string | undefined, input: ActivityApprovalInput): Promise<{ error?: string; reload?: boolean }> {
  const [, t] = await Promise.all([getSpcViewer(), getT()]);
  const body: ActivityApprovalInput = {
    ...(version ? { reviewedVersion: version } : {}),
    ...(input.dimensions?.length ? { dimensions: input.dimensions } : {}),
    ...(input.categories?.length ? { categories: input.categories } : {}),
    ...(input.sdgs?.length ? { sdgs: input.sdgs } : {}),
  };
  try {
    await platformApi(`/activities/${id}/approve`, withSpc({ method: "POST", body: JSON.stringify(body) }));
  } catch (error) {
    return {
      error: apiErrorText(error, t, "act.r.approveFailed"),
      reload: error instanceof PlatformApiError && error.status === 409,
    };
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
    return { error: apiErrorText(error, t, "act.r.sendBackFailed") };
  }
  revalidatePath("/activities-to-approve", "layout");
  redirect(`/activities-to-approve?sentBack=${id}`);
}
