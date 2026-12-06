import type { ActivityCategory, ActivityDimension, ActivityQueueItem, WorkPlanActivity } from "@sarvodaya-connect/api-contracts";

import { SPC_CATEGORY_CODES } from "@/lib/activity-catalogue";
import { MONTH_NAMES } from "@/lib/activity-format";
import { SARVODAYA_SECTORS } from "@/lib/v5-constants";

import type { MessageKey } from "./messages/en";
import { waiting } from "./society-record";
import { formatDate as formatLocaleDate, formatNumber, localeTag, type Translator } from "./translate";

/**
 * Activity and work plan wording in the chosen language (issue #108 phase 5).
 * Stored values such as the sector "Economy", the dimension "SOCIAL" or the
 * status "WAITING_FOR_SPC" stay as the API sends them; only what people read
 * is translated. Activity names, descriptions and dates typed by the Society
 * Officer stay as written.
 */

/** "September" or "Sep", in the language's own month names. */
export function monthName(t: Translator, month: number, style: "long" | "short" = "long") {
  // English keeps the app's own names, so "Sep" never becomes "Sept".
  if (t.locale === "en") return style === "long" ? MONTH_NAMES[month - 1]! : MONTH_NAMES[month - 1]!.slice(0, 3);
  // The same month names as every other date in the app (phase 10 reviews them).
  return formatLocaleDate(t.locale, new Date(Date.UTC(2000, month - 1, 15)), { month: style, timeZone: "UTC" });
}

/** A stored sector in the reader's language; one the app does not know stays as stored. */
export function sectorName(t: Translator, sector: string) {
  const index = (SARVODAYA_SECTORS as readonly string[]).indexOf(sector);
  return index < 0 ? sector : t(`sector.${index + 1}` as MessageKey);
}

/** "4 · Economy", for sector choices. */
export function sectorOption(t: Translator, sector: string) {
  const index = (SARVODAYA_SECTORS as readonly string[]).indexOf(sector);
  return index < 0 ? sector : `${index + 1} · ${sectorName(t, sector)}`;
}

export const dimensionName = (t: Translator, dimension: ActivityDimension) => t(`dimension.${dimension}` as MessageKey);

/** A sector code ("ENVIRONMENT") in the reader's language. */
export function categoryName(t: Translator, code: ActivityCategory | string) {
  const index = (SPC_CATEGORY_CODES as readonly string[]).indexOf(code);
  return index < 0 ? code : t(`sector.${index + 1}` as MessageKey);
}

/**
 * Issue #275: an activity's sectors for reading. The SPC's final list once
 * approved, otherwise what the catalogue applied, otherwise the sector an
 * older activity was recorded with.
 */
export function activitySectors(
  t: Translator,
  activity: Pick<WorkPlanActivity, "sector" | "classification" | "applied">,
): string | undefined {
  const codes = activity.classification?.categories.length ? activity.classification.categories : activity.applied?.categories;
  if (codes?.length) return codes.map((code) => categoryName(t, code)).join(", ");
  return activity.sector ? sectorName(t, activity.sector) : undefined;
}

/** A UN SDG's title in the reader's language. */
export const sdgTitle = (t: Translator, sdg: number) => (sdg >= 1 && sdg <= 17 ? t(`sdg.${sdg}` as MessageKey) : t("prog.sdgNumber", { number: sdg }));

/** "SDG 4: Quality Education, selected", what a screen reader hears on a selector tile. */
export const sdgTileLabel = (t: Translator, sdg: number, selected: boolean) =>
  t(selected ? "act.sdgTileSelected" : "act.sdgTile", { number: sdg, title: sdgTitle(t, sdg) });

/** "SDG 4 and 16", "SDG 3, 6 and 15", joined the way the language joins a list. */
export const sdgList = (t: Translator, sdgs: number[]) =>
  t("prog.sdgNumber", { number: new Intl.ListFormat(localeTag(t.locale), { type: "conjunction" }).format(sdgs.map(String)) });

/** "LKR 55,000", with the language's digit grouping. LKR stays as it is. */
export const lkr = (t: Translator, value: number) =>
  `LKR ${new Intl.NumberFormat(localeTag(t.locale), { maximumFractionDigits: 2 }).format(value)}`;

/** "12–14 Sep · September 2027". The dates label stays as the Society Officer typed it. */
export function whenLabel(t: Translator, activity: Pick<WorkPlanActivity, "datesLabel" | "month" | "year">) {
  const month = t("act.monthYear", { month: monthName(t, activity.month), year: activity.year });
  return activity.datesLabel ? `${activity.datesLabel} · ${month}` : month;
}

/** "Sep 2027" */
export const monthYearShort = (t: Translator, item: { month: number; year: number }) =>
  t("act.monthYear", { month: monthName(t, item.month, "short"), year: item.year });

/** "38 · 146 households" */
export const participantsLabel = (t: Translator, item: Pick<ActivityQueueItem, "totalParticipants" | "householdsBenefited">) =>
  item.householdsBenefited != null
    ? t.plural("act.participantsHouseholds", item.householdsBenefited, { total: formatNumber(t.locale, item.totalParticipants) })
    : formatNumber(t.locale, item.totalParticipants);

/** "Waiting · today", "Waiting · 2 days" */
export const waitingStatus = (t: Translator, submittedAt?: string, now = new Date()) =>
  submittedAt ? t("act.waitingFor", { time: waiting(t, submittedAt, now) }) : t("act.waiting");

const dayMonth = (t: Translator, value: Date) =>
  formatLocaleDate(t.locale, value, { day: "2-digit", month: "short", timeZone: "Asia/Colombo" });

/** The same calendar day in Sri Lanka. */
const sameDay = (a: Date, b: Date) => {
  const day = new Intl.DateTimeFormat("en-CA", { timeZone: "Asia/Colombo" });
  return day.format(a) === day.format(b);
};

/** "Today" or "25 Oct" */
export function approvedLabel(t: Translator, value: string | undefined, now = new Date()) {
  if (!value) return "—";
  const date = new Date(value);
  return sameDay(date, now) ? t("act.today") : dayMonth(t, date);
}

/** " · today 10:02" or " · 25 Oct 10:02", after who sent the activity. */
export function sentAt(t: Translator, value: string | undefined, now = new Date()) {
  if (!value) return "";
  const date = new Date(value);
  const time = new Intl.DateTimeFormat(localeTag(t.locale), { hour: "2-digit", minute: "2-digit", timeZone: "Asia/Colombo" }).format(date);
  return ` · ${sameDay(date, now) ? t("act.sentToday", { time }) : t("act.sentOn", { date: dayMonth(t, date), time })}`;
}
