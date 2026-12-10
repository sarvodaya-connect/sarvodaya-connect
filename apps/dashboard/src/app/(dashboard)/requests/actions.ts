"use server";

import { revalidatePath } from "next/cache";

import { getT } from "@/i18n/server";

import { getCurrentViewer } from "@/lib/current-viewer";
import { platformApi } from "@/lib/platform-api";
import { apiErrorText } from "@/lib/api-messages";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export type RequestFormState = { status: "idle" | "sent" | "error"; message?: string };

/** V5 D13 "Send request". The API checks HQ access, the group and the deadline. */
export async function sendInformationRequest(_previous: RequestFormState, formData: FormData): Promise<RequestFormState> {
  await getCurrentViewer();
  const [audience, districtId] = String(formData.get("sendTo") ?? "ALL_ACTIVE").split(":");
  const mutationId = String(formData.get("clientMutationId") ?? "");
  try {
    const created = await platformApi("/information-requests", {
      method: "POST",
      body: JSON.stringify({
        // Issue #277: the same submit sent twice makes one request.
        ...(UUID.test(mutationId) ? { clientMutationId: mutationId } : {}),
        audience,
        ...(districtId ? { districtId } : {}),
        title: String(formData.get("title") ?? ""),
        dueOn: String(formData.get("dueOn") ?? ""),
      }),
    });
    revalidatePath("/requests");
    return { status: "sent", message: (await getT()).plural("rq.sentCount", created.societies) };
  } catch (error) {
    return { status: "error", message: apiErrorText(error, await getT(), "rq.errNotSent") };
  }
}
