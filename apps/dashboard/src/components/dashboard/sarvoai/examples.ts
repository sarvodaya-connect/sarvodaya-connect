import type { IconName } from "@/components/dashboard/icon";
import type { MessageKey } from "@/i18n/messages/en";

/** V5 D40 "Try asking" and "Example questions". Each question is asked in the chosen language. */
export const SARVOAI_EXAMPLES: { icon: IconName; title: MessageKey; question: MessageKey; tone: string }[] = [
  { icon: "document", title: "ai.ex.brief", question: "ai.ex.briefQ", tone: "bg-[#e5eef8] text-[#315d88]" },
  { icon: "document", title: "ai.ex.missing", question: "ai.ex.missingQ", tone: "bg-[#fff5d9] text-[#7a5a00]" },
  { icon: "chart", title: "ai.ex.followUp", question: "ai.ex.followUpQ", tone: "bg-[#e6f0e7] text-[#26744b]" },
  { icon: "user", title: "ai.ex.president", question: "ai.ex.presidentQ", tone: "bg-[#e5eef8] text-[#315d88]" },
  { icon: "chart", title: "ai.ex.average", question: "ai.ex.averageQ", tone: "bg-[#e6f0e7] text-[#26744b]" },
  { icon: "chart", title: "ai.ex.profit", question: "ai.ex.profitQ", tone: "bg-[#f1e9f6] text-[#7a3f96]" },
  { icon: "document", title: "ai.ex.notSubmitted", question: "ai.ex.notSubmittedQ", tone: "bg-[#fff5d9] text-[#7a5a00]" },
];

/** V5 D40 "What SarvoAI uses" — the only records the API's tools read. */
export const SARVOAI_USES: MessageKey[] = ["ai.use.profile", "ai.use.exco", "ai.use.profit", "ai.use.expenses", "ai.use.submitted", "ai.use.registrar", "ai.use.activities"];

export const SARVOAI_NEVER: MessageKey = "ai.neverList";
