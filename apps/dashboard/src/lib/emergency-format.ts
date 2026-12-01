import type {
  EmergencyActionState,
  EmergencyHelperStatus,
  EmergencyIncidentSummary,
  EmergencyIncidentType,
  EmergencyNeed,
  EmergencyRoadAccess,
  EmergencySocietyState,
} from "@sarvodaya-connect/api-contracts";

import { ENGLISH } from "@/i18n/english";
import { en, type MessageKey } from "@/i18n/messages/en";
import { formatNumber, type Translator } from "@/i18n/translate";

import { shortDateTime, shortRole, timeLeft } from "./home-format";

/** Mirrors packages/api-contracts/src/emergency.ts (types only cross into the dashboard bundle). */
export const INCIDENT_TYPES = ["FLOOD", "LANDSLIDE", "CYCLONE", "DROUGHT", "FIRE", "PUBLIC_HEALTH", "OTHER"] as const satisfies readonly EmergencyIncidentType[];
export const NEEDS = ["DRINKING_WATER", "DRY_RATIONS", "TEMPORARY_SHELTER", "MEDICAL_HELP", "CLOTHING", "VOLUNTEERS", "OTHER"] as const satisfies readonly EmergencyNeed[];
export const ROAD_ACCESS = ["OPEN", "PARTLY_BLOCKED", "CUT_OFF", "UNKNOWN"] as const satisfies readonly EmergencyRoadAccess[];

/**
 * V5 PR 8: words for disaster response (D30–D33, IR01–IR05). Issue #108
 * phase 6: each takes the reader's translator and keeps English by default.
 * Stored codes such as "FLOOD" stay as the API sends them.
 */
export const incidentTypeLabel = (type: EmergencyIncidentType, t: Translator = ENGLISH) => t(`em.type.${type}` as MessageKey);
export const needLabel = (need: EmergencyNeed, t: Translator = ENGLISH) => t(`em.need.${need}` as MessageKey);
export const roadLabel = (road: EmergencyRoadAccess, t: Translator = ENGLISH) => t(`em.road.${road}` as MessageKey);
export const stateLabel = (state: EmergencySocietyState, t: Translator = ENGLISH) => t(`em.state.${state}` as MessageKey);
export const actionStateLabel = (state: EmergencyActionState | EmergencyHelperStatus, t: Translator = ENGLISH) => t(`em.action.${state}` as MessageKey);

/** Short need labels for the Top Needs column. */
export function needsLine(needs: EmergencyNeed[], t: Translator = ENGLISH) {
  if (!needs.length) return "—";
  return needs
    .slice(0, 2)
    .map((need) => needLabel(need, t))
    .join(", ");
}

/** "Kurunegala and Puttalam districts" */
export function areaLine(incident: Pick<EmergencyIncidentSummary, "areaDistricts">, t: Translator = ENGLISH) {
  const names = incident.areaDistricts.map((d) => d.name);
  if (!names.length) return t("em.area.unknown");
  if (names.length === 1) return t("em.area.one", { name: names[0]! });
  return t("em.area.many", { names: names.slice(0, -1).join(", "), last: names.at(-1)! });
}

/** "N. Wijesinghe (Society Officer, Pahala Kosgama SSS)" */
export function openedByLine(incident: Pick<EmergencyIncidentSummary, "openedBy" | "reportingSociety">, t: Translator = ENGLISH) {
  const role = incident.openedBy.role ? shortRole(incident.openedBy.role, t) : null;
  const detail = [role, incident.reportingSociety?.name].filter(Boolean).join(", ");
  return `${incident.openedBy.name ?? t("em.someone")}${detail ? ` (${detail})` : ""}`;
}

/** The deadline and time left, or "deadline passed". */
function dueParts(dueAt: string, now: Date, t: Translator) {
  const left = timeLeft(dueAt, now, t);
  return { at: shortDateTime(dueAt, t), left: new Date(dueAt).getTime() <= now.getTime() ? t("em.deadlinePassed") : left };
}

/** "assessments due 27 Oct, 6:00 p.m. · 1 day 6 hours left" (time left as words, never a bar). */
export function dueLine(incident: Pick<EmergencyIncidentSummary, "assessmentsDueAt" | "status">, now = new Date(), t: Translator = ENGLISH) {
  if (!incident.assessmentsDueAt) return null;
  if (incident.status === "CLOSED") return t("em.dueWas", { at: shortDateTime(incident.assessmentsDueAt, t) });
  return t("em.due", dueParts(incident.assessmentsDueAt, now, t));
}

/** "Due 27 Oct, 6:00 p.m. · 1 day 6 hours left", for the incident list. */
export function dueShort(incident: Pick<EmergencyIncidentSummary, "assessmentsDueAt">, now = new Date(), t: Translator = ENGLISH) {
  return incident.assessmentsDueAt ? t("em.dueShort", dueParts(incident.assessmentsDueAt, now, t)) : "—";
}

/** "K. Mendis (HQ) on 19 Oct, 4:00 p.m." */
export function closedLine(incident: Pick<EmergencyIncidentSummary, "closedAt" | "closedBy">, t: Translator = ENGLISH) {
  if (!incident.closedAt) return null;
  const role = incident.closedBy?.role ? ` (${shortRole(incident.closedBy.role, t)})` : "";
  return t("em.closedOn", { name: incident.closedBy?.name ?? t("em.someone"), role, at: shortDateTime(incident.closedAt, t) });
}

/** "200 L", "40 packs", "15". The unit stays as HQ typed it. */
export function quantityLine(quantity: number, unit: string, t: Translator = ENGLISH) {
  return `${formatNumber(t.locale, quantity)}${unit ? ` ${unit}` : ""}`;
}

/** Words for the incident history (IR01). An action the app does not know stays as sent. */
export function historyLabel(action: string, t: Translator = ENGLISH) {
  const key = `em.history.${action}` as MessageKey;
  return /^INCIDENT_[A-Z_]+$/.test(action) && key in en ? t(key) : action;
}

export const INCIDENT_TABS = ["overview", "assessments", "actions", "reports"] as const;
export type IncidentTab = (typeof INCIDENT_TABS)[number];

export function incidentTab(value: string | undefined): IncidentTab {
  return (INCIDENT_TABS as readonly string[]).includes(value ?? "") ? (value as IncidentTab) : "overview";
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const isUuid = (value: string | undefined): value is string => !!value && UUID.test(value);

/** A notification's link, kept only when it is a path inside the dashboard. */
export function safeLinkPath(value: string | undefined) {
  return value && value.startsWith("/") && !value.startsWith("//") && !value.includes("\\") ? value : null;
}
