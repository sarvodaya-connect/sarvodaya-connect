import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { describe, expect, it, vi } from "vitest";

import type { WorkPlanOverview as WorkPlan } from "@sarvodaya-connect/api-contracts";

import { approvedLabel, monthYearShort, participantsLabel, sdgList, sectorName, waitingStatus, whenLabel } from "@/i18n/activities";
import { ENGLISH } from "@/i18n/english";
import { en } from "@/i18n/messages/en";
import { si } from "@/i18n/messages/si";
import { ta } from "@/i18n/messages/ta";
import { I18nProvider } from "@/i18n/provider";
import { createTranslator, type Messages } from "@/i18n/translate";

import { WorkPlanOverview } from "../society-record/work-plan-overview";
import { ActivityForm } from "./activity-form";
import { ActivityReview } from "./activity-review";
import { ApprovalRuleNotice } from "./approval-notice";

/**
 * Issue #108 phase 5 on the dashboard: work plans, new activities and the
 * SPC's approval in Sinhala and Tamil. Every society, person and activity
 * here is fictional, and the translations are unreviewed drafts.
 */

vi.mock("next/navigation", () => ({ useRouter: () => ({ refresh: vi.fn() }) }));
vi.mock("next/link", () => ({
  default: ({ children, href, ...props }: { children: ReactNode; href: string }) => (
    <a href={href} {...props}>
      {children}
    </a>
  ),
}));

const CATALOGS = { si, ta } as const;
const NOW = new Date("2026-10-30T06:00:00.000Z");

const plan: WorkPlan = {
  societyId: "29000000-0000-4000-8000-000000000101",
  year: 2027,
  activities: [
    {
      id: "a1",
      year: 2027,
      month: 9,
      name: "Youth leadership camp",
      description: "A weekend camp for the society's young members.",
      sector: "Community education",
      datesLabel: "12–14 Sep",
      allocatedCost: 55000,
      status: "APPROVED",
      sdgs: [4, 16],
      femaleParticipants: 20,
      maleParticipants: 18,
    },
    {
      id: "a2",
      year: 2027,
      month: 3,
      name: "Well cleaning",
      description: "Clean the shared well before the dry season.",
      sector: "Health and nutrition",
      allocatedCost: 12000,
      status: "SENT_BACK",
      sdgs: [],
    },
    {
      id: "a3",
      year: 2027,
      month: 3,
      name: "Home garden training",
      description: "Show families how to grow vegetables at home.",
      sector: "Agriculture",
      allocatedCost: 8000,
      status: "WAITING_FOR_SPC",
      sdgs: [],
    },
  ],
  totalAllocated: 75000,
  counts: { planned: 3, approved: 1, waiting: 1, sentBack: 1 },
  permissions: { canAddActivities: true },
  lastChange: { at: "2026-10-24T10:10:00.000Z", by: { displayName: "N. Wijesinghe", role: "SOCIETY_OFFICER" } },
};

const translated = (locale: keyof typeof CATALOGS) => ({ messages: CATALOGS[locale] as Messages, t: createTranslator(CATALOGS[locale], locale) });

function inLocale(locale: keyof typeof CATALOGS, ui: ReactNode) {
  const { messages } = translated(locale);
  return render(
    <I18nProvider available={["en", "si", "ta"]} locale={locale} messages={messages}>
      {ui}
    </I18nProvider>,
  );
}

/** No English sentence from these screens is left on the page. */
function expectNoEnglish(container: HTMLElement, phrases: string[]) {
  for (const phrase of phrases) expect(container.textContent, `"${phrase}" is still in English`).not.toContain(phrase);
}

describe("the English wording is unchanged", () => {
  it("formats the queue and detail labels as before", () => {
    expect(whenLabel(ENGLISH, { datesLabel: "12–14 Sep", month: 9, year: 2027 })).toBe("12–14 Sep · September 2027");
    expect(monthYearShort(ENGLISH, { month: 9, year: 2027 })).toBe("Sep 2027");
    expect(participantsLabel(ENGLISH, { totalParticipants: 38, householdsBenefited: 146 })).toBe("38 · 146 households");
    expect(waitingStatus(ENGLISH, "2026-10-28T06:00:00.000Z", NOW)).toBe("Waiting · 2 days");
    expect(waitingStatus(ENGLISH, undefined, NOW)).toBe("Waiting");
    expect(sdgList(ENGLISH, [4, 16])).toBe("SDG 4 and 16");
    expect(sdgList(ENGLISH, [3, 6, 15])).toBe("SDG 3, 6 and 15");
    expect(approvedLabel(ENGLISH, NOW.toISOString(), NOW)).toBe("Today");
  });

  it("keeps a sector the app does not know as stored", () => {
    expect(sectorName(ENGLISH, "Community education")).toBe("Community Education");
    expect(sectorName(translated("si").t, "Fisheries")).toBe("Fisheries");
  });
});

describe.each(["si", "ta"] as const)("activities and work plans in %s", (locale) => {
  const { t } = translated(locale);

  it("shows the work plan (D05w) with stored text kept as written", () => {
    const { container } = render(<WorkPlanOverview plan={plan} societyId={plan.societyId} t={t} />);
    expect(screen.getByText(t("act.planningOnly"))).toBeInTheDocument();
    expect(screen.getByRole("link", { name: t("act.add") })).toBeInTheDocument();
    expect(screen.getByRole("list", { name: t("act.perMonth", { year: 2027 }) })).toBeInTheDocument();
    for (const heading of ["act.col.month", "act.col.sector", "act.col.allocated"] as const) {
      expect(screen.getByRole("columnheader", { name: t(heading) })).toBeInTheDocument();
    }
    for (const status of ["act.status.APPROVED", "act.status.SENT_BACK", "act.status.WAITING_FOR_SPC"] as const) {
      expect(screen.getByText(t(status))).toBeInTheDocument();
    }
    // Stored sectors are shown in the reader's language; names, descriptions
    // and the dates the Society Officer typed stay as written.
    expect(screen.getByText(t("sector.1"))).toBeInTheDocument();
    expect(screen.getByText("Youth leadership camp")).toBeInTheDocument();
    expect(screen.getByText("12–14 Sep")).toBeInTheDocument();
    expect(screen.getByText(t("sdg.4"))).toBeInTheDocument();
    expectNoEnglish(container, [
      "Activity Planning Only",
      "Add Activity",
      "approved by the SPC",
      "Waiting for SPC",
      "Sent back",
      "Community Education",
      "Quality Education",
      "Last changed by",
      "Total Allocated",
      "Society Officer",
    ]);
  });

  it("says so when nothing is planned yet", () => {
    render(<WorkPlanOverview plan={{ ...plan, activities: [], counts: { planned: 0, approved: 0, waiting: 0, sentBack: 0 } }} societyId={plan.societyId} t={t} />);
    expect(screen.getByText(t("act.noneYet", { year: 2027 }))).toBeInTheDocument();
  });

  it("labels every field of the new activity form", () => {
    const { container } = inLocale(locale, <ActivityForm action={vi.fn(async () => ({}))} societyId={plan.societyId} spcName="S. Karunaratne" years={[2027]} />);
    for (const label of ["act.f.year", "act.f.month", "act.f.cost", "act.f.hours", "act.f.partners"] as const) {
      expect(screen.getByLabelText(new RegExp(t(label).replace(/[()]/g, "\\$&")))).toBeInTheDocument();
    }
    // Issue #275: one searchable Activity Name replaces the name, sector and dimension fields.
    expect(screen.getByRole("combobox", { name: new RegExp(t("act.f.activity")) })).toBeInTheDocument();
    expect(screen.queryByRole("radio")).not.toBeInTheDocument();
    // Month choices are translated, but submit the stored values.
    const month = screen.getByLabelText(new RegExp(t("act.f.month"))) as HTMLSelectElement;
    expect(within(month).getAllByRole("option")).toHaveLength(12);
    expect(month.options[0]!.value).toBe("1");
    expect(screen.getByText("S. Karunaratne (SPC)")).toBeInTheDocument();
    expect(screen.getByRole("button", { name: t("act.f.send") })).toBeInTheDocument();
    // "This goes to …" changed for #275 and awaits the #108 translation pass.
    expectNoEnglish(container, ["Details and Sector", "Female Participants", "Members and volunteers", "Cancel", "January"]);
  });

  it("explains the approval rule and lets the SPC choose goals", async () => {
    const { container } = inLocale(
      locale,
      <>
        <ApprovalRuleNotice t={t} />
        <ActivityReview
          actions={{ approve: vi.fn(async () => ({})), sendBack: vi.fn(async () => ({})) }}
          activityName="Youth leadership camp"
          details={<p>Details</p>}
          heading={<h1>Youth leadership camp</h1>}
          officerName="N. Wijesinghe"
        />
      </>,
    );
    expect(screen.getByText(t("goals.noticeStrong"))).toBeInTheDocument();
    await userEvent.click(screen.getByRole("button", { name: t("goals.reviewApprove") }));
    expect(await screen.findByRole("alert")).toHaveTextContent(t("goals.errorSummary"));
    expect(screen.getByText(t("goals.chooseSdg"))).toBeInTheDocument();

    const tiles = within(screen.getByRole("list", { name: t("act.col.sdgs") })).getAllByRole("button");
    expect(tiles).toHaveLength(17);
    expect(tiles[3]).toHaveAccessibleName(t("act.sdgTile", { number: 4, title: t("sdg.4") }));
    await userEvent.click(tiles[3]!);
    expect(screen.getByRole("button", { name: t("act.sdgTileSelected", { number: 4, title: t("sdg.4") }) })).toHaveAttribute("aria-pressed", "true");
    await userEvent.click(screen.getByRole("checkbox", { name: t("dimension.SOCIAL") }));
    await userEvent.click(screen.getByRole("checkbox", { name: t("sector.1") }));
    await userEvent.click(screen.getByRole("button", { name: t("goals.reviewApprove") }));
    const confirm = screen.getByRole("dialog", { name: t("goals.confirmTitle", { name: "Youth leadership camp" }) });
    await userEvent.click(within(confirm).getByRole("button", { name: t("goals.backToEdit") }));

    await userEvent.click(screen.getByRole("button", { name: t("goals.sendBack") }));
    expect(screen.getByRole("dialog", { name: t("act.r.sendBackTitle", { name: "N. Wijesinghe" }) })).toBeInTheDocument();
    expect(screen.getByLabelText(t("act.r.whatChange"))).toBeInTheDocument();
    expectNoEnglish(container, ["Society Officers create activities", "Choose at least one", "You Choose", "Editable", "Chosen (", "Quality Education", "What should change"]);
  });

  it("translates the queue labels", () => {
    expect(waitingStatus(t, "2026-10-28T06:00:00.000Z", NOW)).toBe(t("act.waitingFor", { time: t.plural("sr.days", 2) }));
    expect(participantsLabel(t, { totalParticipants: 38, householdsBenefited: 146 })).toBe(t.plural("act.participantsHouseholds", 146, { total: "38" }));
    expect(approvedLabel(t, NOW.toISOString(), NOW)).toBe(t("act.today"));
    expect(sdgList(t, [4, 16])).not.toContain(" and ");
  });
});

it("has every phase 5 key in all three languages", () => {
  const keys = Object.keys(en).filter((key) => key.startsWith("act."));
  expect(keys.length).toBeGreaterThan(100);
  for (const key of keys) {
    expect(si).toHaveProperty(key);
    expect(ta).toHaveProperty(key);
  }
});
