import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { describe, expect, it, vi } from "vitest";

import type {
  EmergencyIncidentSummary,
  EmergencyResponseAction,
  EmergencySituationReport,
  EmergencySocietyRow,
  EmergencyTotals,
} from "@sarvodaya-connect/api-contracts";

import { en, type MessageKey } from "@/i18n/messages/en";
import { si } from "@/i18n/messages/si";
import { ta } from "@/i18n/messages/ta";
import { I18nProvider } from "@/i18n/provider";
import { createTranslator, type Messages } from "@/i18n/translate";
import { dueLine, needsLine, openedByLine } from "@/lib/emergency-format";

import { AssessmentWizard } from "./incident-forms";
import {
  ActionsBoard,
  ActionsSummary,
  AssessmentsTable,
  HistoryList,
  IncidentHeader,
  IncidentTabs,
  IncidentTiles,
  RulesBanner,
  SituationReportDocument,
} from "./incident-view";

/**
 * Issue #108 phase 6 on the dashboard: disaster response in Sinhala and
 * Tamil. Every society, person and figure here is fictional, and the
 * translations are unreviewed drafts.
 */

vi.mock("next/link", () => ({
  default: ({ children, href, ...props }: { children: ReactNode; href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

const now = new Date("2026-10-26T03:30:00Z");
const society = (id: string, name: string) => ({ id, name, code: `S-${id}`, districtName: "Kurunegala" });

const incident: EmergencyIncidentSummary = {
  id: "inc-1",
  reference: "INC-2026-09",
  title: "Floods — North Western",
  type: "FLOOD",
  status: "ACTIVE",
  description: "",
  message: "",
  areaDistricts: [
    { id: "d1", name: "Kurunegala" },
    { id: "d2", name: "Puttalam" },
  ],
  reportingSociety: society("s1", "Pahala Kosgama SSS"),
  openedBy: { name: "N. Wijesinghe", role: "SOCIETY_OFFICER" },
  startedAt: "2026-10-25T00:40:00Z",
  openedAt: "2026-10-25T00:40:00Z",
  assessmentsDueAt: "2026-10-27T12:30:00Z",
  closedAt: null,
  closedBy: null,
  societiesInArea: 151,
  assessed: 96,
};

const totals: EmergencyTotals = {
  societiesInArea: 151,
  assessed: 96,
  notAssessed: 55,
  affected: 38,
  critical: 4,
  families: 1240,
  people: 4610,
  housesFully: 36,
  housesPartly: 412,
  actions: 23,
  actionsDelivered: 9,
  byDistrict: [{ districtId: "d1", name: "Kurunegala", inArea: 151, affected: 38, critical: 4, families: 1240, people: 4610, housesFully: 36, housesPartly: 412, notAssessed: 55 }],
  needs: [{ need: "DRINKING_WATER", societies: 12 }],
};

const row: EmergencySocietyRow = {
  society: society("a", "Bingiriya SSS"),
  state: "CRITICAL",
  families: 146,
  people: 520,
  housesFully: 3,
  housesPartly: 11,
  injured: 0,
  displaced: 40,
  roadAccess: "PARTLY_BLOCKED",
  needs: ["TEMPORARY_SHELTER", "DRINKING_WATER"],
  lastReceivedAt: "2026-10-26T01:00:00Z",
  updates: 2,
  photos: 0,
  canAssess: false,
};

const action: EmergencyResponseAction = {
  id: "n1",
  need: "DRY_RATIONS",
  title: "Dry-ration packs",
  description: "",
  quantity: 40,
  unit: "packs",
  dueAt: "2026-10-27T12:30:00Z",
  forSociety: society("s1", "Pahala Kosgama SSS"),
  state: "NEEDED",
  delivered: 0,
  helpers: [],
  createdBy: "K. Mendis",
  createdAt: "2026-10-25T03:30:00Z",
};

const report: EmergencySituationReport = {
  id: "r1",
  number: 3,
  asOf: "2026-10-26T03:00:00Z",
  createdBy: "K. Mendis",
  incident,
  summary: "",
  snapshot: {
    totals: { ...totals },
    byDistrict: totals.byDistrict,
    needs: totals.needs,
    items: [{ need: "DRY_RATIONS", title: "Dry-ration packs", unit: "packs", needed: 40, delivered: 12, helpingSocieties: 2 }],
    helpingSocieties: 2,
    helpedSocieties: 1,
  },
};

/** Everything people type or the database stores: never translated. */
const STORED = ["Floods — North Western", "INC-2026-09", "Kurunegala", "Puttalam", "Pahala Kosgama SSS", "Bingiriya SSS", "N. Wijesinghe", "K. Mendis", "Dry-ration packs", "packs"];

/**
 * English disaster wording that must not show in another language: every
 * fixed `em.*` message, apart from ones that are also part of stored text
 * (for example "Flood" inside the incident's own title).
 */
const ENGLISH_WORDING = (Object.keys(en) as MessageKey[])
  .filter((key) => key.startsWith("em.") && !en[key].includes("{"))
  .map((key) => en[key])
  .filter((text) => text.length > 3 && !STORED.some((stored) => stored.includes(text)));

const CATALOGS = { si, ta } as const;

describe.each(["si", "ta"] as const)("disaster response in %s", (locale) => {
  const messages = CATALOGS[locale] as Messages;
  const t = createTranslator(messages, locale);
  const english = (text: string) => ENGLISH_WORDING.filter((phrase) => text.includes(phrase));

  it("shows the incident pages in the language, with stored names as they are", () => {
    const { container } = render(
      <>
        <IncidentHeader incident={incident} now={now} t={t} />
        <IncidentTabs counts={{ assessments: 96, actions: 23, reports: 1 }} current="overview" incidentId="inc-1" t={t} />
        <RulesBanner t={t} />
        <IncidentTiles t={t} totals={totals} />
        <AssessmentsTable emptyText="" incidentId="inc-1" rows={[row]} t={t} wide />
        <ActionsBoard actions={[action]} canAssign incidentId="inc-1" t={t} />
        <ActionsSummary actions={[action]} t={t} />
        <HistoryList history={[{ action: "INCIDENT_OPENED", detail: "", societyName: null, actorName: "N. Wijesinghe", actorRole: "SOCIETY_OFFICER", at: "2026-10-25T00:40:00Z" }]} t={t} />
        <SituationReportDocument report={report} t={t} />
      </>,
    );
    const text = container.textContent ?? "";
    expect(english(text)).toEqual([]);
    for (const stored of STORED) expect(text).toContain(stored);
    expect(screen.getAllByText(messages["em.tile.affected"]).length).toBeGreaterThan(0);
    expect(screen.getByRole("region", { name: messages["em.action.NEEDED"] })).toBeInTheDocument();
    expect(within(screen.getByRole("region", { name: messages["em.action.NEEDED"] })).getByRole("link", { name: messages["em.assignHelpers"] })).toBeInTheDocument();
    expect(text).toContain(messages["em.history.INCIDENT_OPENED"]);
    expect(text).toContain(messages["em.report.gaps"]);
  });

  it("writes the shared sentences in the language", () => {
    expect(needsLine(["DRINKING_WATER", "DRY_RATIONS"], t)).toBe(`${messages["em.need.DRINKING_WATER"]}, ${messages["em.need.DRY_RATIONS"]}`);
    expect(openedByLine({ openedBy: { name: "K. Mendis", role: "HQ_ADMIN" }, reportingSociety: null }, t)).toBe("K. Mendis (HQ)");
    const passed = dueLine({ ...incident, assessmentsDueAt: "2026-10-25T12:30:00Z" }, now, t)!;
    expect(passed).toContain(messages["em.deadlinePassed"]);
    expect(english(passed)).toEqual([]);
  });

  it("asks the rapid assessment questions in the language", async () => {
    const { container } = render(
      <I18nProvider available={["en", "si", "ta"]} locale={locale} messages={messages}>
        <AssessmentWizard
          closeHref="/emergencies/inc-1"
          completeUpload={vi.fn()}
          incident={incident}
          initialSocietyId="s1"
          send={vi.fn()}
          societies={[society("s1", "Pahala Kosgama SSS")]}
          startUpload={vi.fn()}
        />
      </I18nProvider>,
    );
    expect(screen.getByRole("heading", { name: messages["em.q.impact"] })).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: messages["em.nextQuestion"] }));
    expect(screen.getByRole("heading", { name: messages["em.q.families"] })).toBeInTheDocument();
    expect(screen.getByRole("textbox", { name: messages["em.familiesAffected"] })).toBeInTheDocument();
    expect(english(container.textContent ?? "")).toEqual([]);
  });
});

describe("English stays exactly as before", () => {
  it("keeps the English wording when no translator is given", () => {
    const t = createTranslator(en, "en");
    expect(dueLine(incident, now)).toBe(dueLine(incident, now, t));
    expect(t.plural("em.societiesInArea", 151)).toBe("151 societies in the area");
    expect(t.plural("em.societiesInArea", 1)).toBe("1 society in the area");
  });
});
