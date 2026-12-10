import { ENGLISH } from "@/i18n/english";
import type { MessageKey } from "@/i18n/messages/en";
import { formatNumber, type Translator } from "@/i18n/translate";

/**
 * Issue #108: sentences the API writes in English without a message code,
 * such as the home "needs attention" reasons, HQ's task list, Exco checks and
 * society history lines. Each pattern copies the API's exact wording (the
 * source is named beside it) and turns it into a message in the chosen
 * language, keeping names, grades and years as sent. Text that matches no
 * pattern is shown as the API sent it. The lasting fix is a code and values
 * from the API; docs/localization.md lists this as an API contract gap.
 */
type Pattern = { match: RegExp; key: MessageKey | ((groups: string[]) => MessageKey); values?: (groups: string[], t: Translator) => Record<string, string> };

const count = (value: string, t: Translator) => formatNumber(t.locale, Number(value));

const PATTERNS: Pattern[] = [
  // apps/api/src/home/home.compose.ts
  { match: /^Activity to approve: ([^]+)$/, key: "apix.activityToApprove", values: ([name]) => ({ name: name! }) },
  { match: /^Grade request (\S+) → (\S+) waiting for HQ$/, key: "apix.gradeWaiting", values: ([from, to]) => ({ from: from!, to: to! }) },
  { match: /^Not updated for (\d+) days$/, key: "apix.notUpdated", values: ([days], t) => ({ days: count(days!, t) }) },
  { match: /^No Society Officer$/, key: "apix.noOfficer" },
  { match: /^No Society Officer · yearly summary not added$/, key: "apix.noOfficerNoSummary" },
  { match: /^Yearly summary (.+) not added$/, key: "apix.summaryMissing", values: ([fy]) => ({ fy: fy! }) },
  { match: /^Audit report (.+) not uploaded$/, key: "apix.auditMissing", values: ([fy]) => ({ fy: fy! }) },
  // apps/api/src/national/requests.service.ts
  { match: /^Decide (\d+) grade-change requests?$/, key: ([n]) => (n === "1" ? "apix.decideGrades.one" : "apix.decideGrades.other"), values: ([n], t) => ({ count: count(n!, t) }) },
  { match: /^Check temporary district access ending (.+)$/, key: "apix.accessEnding", values: ([day]) => ({ day: day! }) },
  { match: /^Create Society Officer accounts for (\d+) active societ(?:y|ies)$/, key: ([n]) => (n === "1" ? "apix.createOfficers.one" : "apix.createOfficers.other"), values: ([n], t) => ({ count: count(n!, t) }) },
  { match: /^Follow up (\d+) requests? past the deadline$/, key: ([n]) => (n === "1" ? "apix.overdue.one" : "apix.overdue.other"), values: ([n], t) => ({ count: count(n!, t) }) },
  // apps/api/src/societies/societies.service.ts (Exco checks)
  { match: /^No Exco members have been entered yet\.$/, key: "apix.excoEmpty" },
  { match: /^(\d+) of (\d+) seats? (?:is|are) still to fill\.$/, key: "apix.excoToFill", values: ([n, total], t) => ({ count: count(n!, t), total: count(total!, t) }) },
  { match: /^More than one active member holds the same seat\.$/, key: "apix.excoSameSeat" },
  // Report and change-log scopes (apps/api/src/national/reports.service.ts, audit log)
  { match: /^National$/, key: "scope.national" },
  { match: /^([^·]+) District$/, key: "acc.scope.district", values: ([district]) => ({ district: district! }) },
  // apps/api/src/societies/societies.repository.ts and society-admin.service.ts (S number conflicts)
  { match: /^S number (\S+) is already used by another society$/, key: "apix.sNumberUsed", values: ([code]) => ({ code: code! }) },
  { match: /^(\S+) is already used by ([^]+)\. Check the number on the registration\.$/, key: "apix.sNumberUsedBy", values: ([code, name]) => ({ code: code!, name: name! }) },
  // apps/api/src/societies/society-record.service.ts and activities.repository.ts (history)
  { match: /^Exco members updated$/, key: "apix.hExco" },
  { match: /^Exco member NIC recorded$/, key: "apix.hNic" },
  { match: /^Membership counts updated$/, key: "apix.hMembership" },
  { match: /^Society information updated$/, key: "apix.hSociety" },
  { match: /^Activity “([^]+)” added to the (\d{4}) work plan and sent to the SPC$/, key: "apix.hActivityAdded", values: ([name, year]) => ({ name: name!, year: year! }) },
];

/** An API sentence in the chosen language, or the sentence as sent when it is not one of the known ones. */
export function apiText(text: string, t: Translator = ENGLISH): string {
  if (t.locale === "en") return text;
  for (const pattern of PATTERNS) {
    const found = pattern.match.exec(text);
    if (!found) continue;
    const groups = found.slice(1);
    const key = typeof pattern.key === "function" ? pattern.key(groups) : pattern.key;
    return t(key, pattern.values?.(groups, t));
  }
  return text;
}
