import { render, screen } from "@testing-library/react";
import { describe, expect, it, vi } from "vitest";

/** Issue #108, PR 4: the role screens and API messages in all three languages. Every name here is fictional. */

vi.mock("next/navigation", () => ({ useRouter: () => ({ refresh: vi.fn(), push: vi.fn() }), usePathname: () => "/sarvoai" }));
vi.mock("@/app/(dashboard)/sarvoai/actions", () => ({ askSarvoAi: vi.fn() }));

import { SarvoAiChat } from "@/components/dashboard/sarvoai/sarvoai-chat";
import { apiErrorText } from "@/lib/api-messages";
import { apiText } from "@/lib/api-text";
import { passwordLabel, roleLabel, scopeLabel, statusLabel } from "@/lib/accounts";

import { LOCALES, type Locale } from "./config";
import { en } from "./messages/en";
import { si } from "./messages/si";
import { ta } from "./messages/ta";
import { I18nProvider } from "./provider";
import { createTranslator, formatDate, formatDateTime, formatList, type Messages } from "./translate";

const CATALOGS: Record<Locale, Messages> = { en, si, ta };
const T = Object.fromEntries(LOCALES.map((locale) => [locale, createTranslator(CATALOGS[locale], locale)])) as Record<Locale, ReturnType<typeof createTranslator>>;

/** What platformApi throws for a refused request. */
const apiError = (message: string, status: number, code?: string) => Object.assign(new Error(message), { name: "PlatformApiError", status, code });

describe("API error messages", () => {
  it("keeps the API's own wording in English", () => {
    expect(apiErrorText(apiError("Username is already in use", 409, "CONFLICT"), T.en)).toBe("Username is already in use");
  });

  it("translates a message the API sends today by its text", () => {
    expect(apiErrorText(apiError("Username is already in use", 409, "CONFLICT"), T.si)).toBe(si["api.m.usernameInUse"]);
    expect(apiErrorText(apiError("Incident not found", 404, "NOT_FOUND"), T.ta)).toBe(ta["api.m.incidentNotFound"]);
  });

  it("falls back to the error's structured code for a message it does not know", () => {
    expect(apiErrorText(apiError("A brand-new fictional rule", 409, "CONFLICT"), T.ta)).toBe(ta["api.code.CONFLICT"]);
    // Without a code, the status gives the same code the API would have sent.
    expect(apiErrorText(apiError("Something else", 403), T.si)).toBe(si["api.code.FORBIDDEN"]);
  });

  it("never shows an English network error in Sinhala or Tamil", () => {
    expect(apiErrorText(new Error("fetch failed"), T.en)).toBe("fetch failed");
    expect(apiErrorText(new Error("fetch failed"), T.si, "acc.fail.create")).toBe(si["acc.fail.create"]);
  });

  it("translates an S number conflict and keeps the code and name", () => {
    const text = apiErrorText(apiError("S-0042 is already used by Fictional Lotus Society. Check the number on the registration.", 409, "CONFLICT"), T.ta);
    expect(text).toContain("S-0042");
    expect(text).toContain("Fictional Lotus Society");
    expect(text).not.toContain("already used");
  });
});

describe("API sentences without a code", () => {
  it.each([
    ["Activity to approve: Fictional pond clean-up", "Fictional pond clean-up"],
    ["Grade request B → A waiting for HQ", "B → A"],
    ["Audit report FY 2025/26 not uploaded", "FY 2025/26"],
    ["Create Society Officer accounts for 2 active societies", "2"],
    ["Activity “Fictional seed sharing” added to the 2026 work plan and sent to the SPC", "Fictional seed sharing"],
    ["Kurunegala District", "Kurunegala"],
  ])("translates %s and keeps its values", (sentence, kept) => {
    for (const locale of ["si", "ta"] as const) {
      const text = apiText(sentence, T[locale]);
      expect(text).not.toBe(sentence);
      expect(text).toContain(kept);
    }
    expect(apiText(sentence, T.en)).toBe(sentence);
  });

  it("shows a sentence it does not know as sent", () => {
    expect(apiText("Fictional free text from a person", T.si)).toBe("Fictional free text from a person");
  });
});

describe("Sinhala dates and lists, which Chrome cannot write", () => {
  const date = new Date("2026-04-01T04:30:00Z");

  it("writes year, month and day with the catalogs' month names, the same on server and browser", () => {
    expect(formatDate("si", date, { day: "numeric", month: "long", year: "numeric", timeZone: "Asia/Colombo" })).toBe("2026 අප්‍රේල් 1");
    expect(formatDate("si", date, { day: "2-digit", month: "short", timeZone: "Asia/Colombo" })).toBe("අප්‍රේල් 01");
    expect(formatDateTime("si", date)).toBe("2026 අප්‍රේල් 1, 10.00");
    expect(formatDateTime("si", date, { hour: "numeric", minute: "2-digit", hour12: true })).toBe("පෙ.ව. 10.00");
    expect(formatDate("si", date, { weekday: "long", day: "numeric", month: "short", timeZone: "Asia/Colombo" })).toBe("බදාදා, අප්‍රේල් 1");
  });

  it("keeps English and Tamil on Intl", () => {
    expect(formatDate("en", date, { day: "numeric", month: "short", year: "numeric", timeZone: "Asia/Colombo" })).toBe("1 Apr 2026");
    expect(formatDate("ta", date, { month: "long", timeZone: "Asia/Colombo" })).toMatch(/[஀-௿]/);
  });

  it("joins a list in the language's own words", () => {
    expect(formatList("en", ["President", "Secretary", "Treasurer"])).toBe("President, Secretary and Treasurer");
    expect(formatList("si", ["සභාපති", "ලේකම්", "භාණ්ඩාගාරික"])).toBe("සභාපති, ලේකම් සහ භාණ්ඩාගාරික");
    expect(formatList("si", ["සභාපති", "ලේකම්"], "disjunction")).toBe("සභාපති හෝ ලේකම්");
  });
});

describe("account labels", () => {
  const account = {
    id: "a1",
    displayName: "Fictional Officer",
    username: "fictional.officer",
    role: "PROGRAMME_COORDINATOR",
    status: "ACTIVE",
    districtId: "d1",
    societyIds: ["s1", "s2"],
    passwordSetAt: "2026-04-01T04:30:00Z",
    passwordSetCount: 2,
  } as unknown as Parameters<typeof passwordLabel>[0];
  const options = { districts: [{ id: "d1", nameEn: "Fictional North" }], societies: [] } as unknown as Parameters<typeof scopeLabel>[1];

  it("is unchanged in English", () => {
    expect(roleLabel("SOCIETY_OFFICER")).toBe("Society Officer");
    expect(scopeLabel(account, options)).toBe("2 societies · Fictional North");
    expect(passwordLabel(account)).toBe("Set Again by HQ · 01 Apr");
    expect(statusLabel(account).label).toBe("Active");
  });

  it("follows Sinhala and Tamil, keeping names, acronyms and the district", () => {
    expect(roleLabel("SOCIETY_OFFICER", T.si)).toBe(si["acc.role.SOCIETY_OFFICER"]);
    expect(roleLabel("PROGRAMME_COORDINATOR", T.ta)).toBe("SPC");
    expect(scopeLabel(account, options, T.ta)).toContain("Fictional North");
    expect(passwordLabel(account, T.si)).toContain("අප්‍රේල්");
    expect(statusLabel(account, T.ta).label).toBe(ta["status.active"]);
  });
});

describe("SarvoAI in each language", () => {
  const open = (locale: Locale) =>
    render(
      <I18nProvider available={LOCALES} locale={locale} messages={CATALOGS[locale]}>
        <SarvoAiChat demo={false} viewerId="v1" viewerInitials="FH" />
      </I18nProvider>,
    );

  it.each(LOCALES)("shows its interface and example questions in %s", (locale) => {
    open(locale);
    const t = T[locale];
    expect(screen.getByRole("heading", { name: t("ai.examples") })).toBeInTheDocument();
    expect(screen.getByRole("button", { name: new RegExp(t("ai.ex.brief")) })).toBeInTheDocument();
    expect(screen.getByRole("group", { name: t("ai.replyLanguage") })).toBeInTheDocument();
  });

  it("says SarvoAI cannot reply in Tamil yet, and replies in English", () => {
    open("ta");
    expect(screen.getByText(ta["ai.noTamil"])).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "English" })).toHaveAttribute("aria-pressed", "true");
  });

  it("replies in Sinhala when the dashboard is in Sinhala", () => {
    open("si");
    expect(screen.queryByText(si["ai.noTamil"])).not.toBeInTheDocument();
    expect(screen.getByRole("button", { name: "සිංහල" })).toHaveAttribute("aria-pressed", "true");
  });
});
