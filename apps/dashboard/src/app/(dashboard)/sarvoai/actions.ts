"use server";

import type { AssistantAnswer, AssistantReplyLanguage, AssistantTurn } from "@sarvodaya-connect/api-contracts";

import { getT } from "@/i18n/server";
import { getCurrentViewer } from "@/lib/current-viewer";
import { isDemoMode, platformApi, PlatformApiError } from "@/lib/platform-api";
import { apiErrorText } from "@/lib/api-messages";
import { demoAnswer } from "@/lib/sarvoai-demo";

export type SarvoAiResult =
  | { ok: true; answer: AssistantAnswer; sample: boolean }
  | { ok: false; status: number; message: string };

/**
 * V5 D40–D49: asks SarvoAI through the API (POST /assistant/questions, PR #74).
 * The API allows HQ only and answers only from records HQ can open; this
 * action adds nothing to the answer.
 */
export async function askSarvoAi(
  question: string,
  history: AssistantTurn[] = [],
  language?: AssistantReplyLanguage,
): Promise<SarvoAiResult> {
  await getCurrentViewer();
  const text = question.trim();
  if (text.length < 3) return { ok: false, status: 400, message: (await getT())("ai.tooShort") };
  if (isDemoMode()) return { ok: true, answer: demoAnswer(text, history, language ?? "en"), sample: true };
  try {
    const answer: AssistantAnswer = await platformApi("/assistant/questions", {
      method: "POST",
      body: JSON.stringify({
        question: text,
        history: history.slice(-10),
        ...(language ? { language } : {}),
      }),
    });
    return { ok: true, answer, sample: false };
  } catch (error) {
    // A refused question (400) is shown on its own, so it follows the chosen language; the limit and pause
    // messages carry dates the API writes in English, and stay as sent under a translated heading.
    if (error instanceof PlatformApiError)
      return { ok: false, status: error.status, message: error.status === 400 ? apiErrorText(error, await getT()) : error.message };
    return { ok: false, status: 0, message: (await getT())("ai.f.unavailable") };
  }
}
