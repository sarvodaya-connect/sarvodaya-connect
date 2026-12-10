"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";

import { asSpc } from "@/lib/activities-api";
import { getSpcViewer } from "@/lib/current-viewer";
import { platformApi } from "@/lib/platform-api";

import { membershipCopy } from "@/components/dashboard/membership/monthly-membership-copy";
import { getT } from "@/i18n/server";
import { apiErrorText } from "@/lib/api-messages";

function withSpc(init: RequestInit): RequestInit {
  const demo = asSpc();
  return { ...init, headers: { ...(demo.headers as Record<string, string> | undefined), ...(init.headers as Record<string, string> | undefined) } };
}

/**
 * Issue #273 (V6 M06mrv): the assigned SPC approves or rejects a membership
 * correction. The API checks the SPC is assigned to the society, needs a
 * comment to reject and refuses a second decision.
 */
async function decide(id: string, decision: "approve" | "reject", comment: string): Promise<{ error?: string }> {
  await getSpcViewer();
  const text = comment.trim().slice(0, 500);
  const t = await getT();
  if (decision === "reject" && !text) return { error: membershipCopy(t).rejectNeedsReason };
  try {
    await platformApi(
      `/membership/corrections/${id}/${decision}`,
      withSpc({ method: "POST", body: JSON.stringify(text ? { comment: text } : {}) }),
    );
  } catch (error) {
    return { error: apiErrorText(error, t, "mc.decisionFailed") };
  }
  revalidatePath("/membership/corrections");
  redirect(`/membership/corrections?${decision === "approve" ? "approved" : "rejected"}=${id}`);
}

export async function approveCorrection(id: string, comment: string) {
  return decide(id, "approve", comment);
}

export async function rejectCorrection(id: string, comment: string) {
  return decide(id, "reject", comment);
}
