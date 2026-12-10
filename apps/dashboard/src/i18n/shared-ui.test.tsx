import { render, screen, within } from "@testing-library/react";
import userEvent from "@testing-library/user-event";
import type { ReactNode } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";

/**
 * Issue #108, PR 2: the shared dashboard UI in all three languages. Every
 * name here is fictional.
 */

const { cookieLocale, refresh, setLocale } = vi.hoisted(() => ({
  cookieLocale: { value: "en" as "en" | "si" | "ta" },
  refresh: vi.fn(),
  setLocale: vi.fn(async () => undefined),
}));
vi.mock("next/navigation", () => ({
  useRouter: () => ({ refresh, prefetch: vi.fn(), replace: vi.fn() }),
  usePathname: () => "/dashboard",
}));
vi.mock("@/app/locale-actions", () => ({ setLocale }));
vi.mock("next/font/google", () => {
  const font = () => ({ variable: "font" });
  return { Geist_Mono: font, Noto_Sans: font, Noto_Sans_Sinhala: font, Noto_Sans_Tamil: font };
});
vi.mock("@/app/identity-actions", () => ({ signOut: vi.fn(), login: vi.fn() }));
vi.mock("@/lib/current-viewer", () => ({ getDesktopViewer: vi.fn(async () => ({})) }));
vi.mock("@/i18n/server", async () => {
  const { en } = await import("./messages/en");
  const { si } = await import("./messages/si");
  const { ta } = await import("./messages/ta");
  const { createTranslator } = await import("./translate");
  const catalogs = { en, si, ta };
  return { getT: async () => createTranslator(catalogs[cookieLocale.value], cookieLocale.value) };
});

import NotFound from "@/app/not-found";
import { generateMetadata as rootMetadata } from "@/app/layout";
import { generateMetadata as welcomeMetadata } from "@/app/welcome/page";
import { SignInWelcome } from "@/app/welcome/sign-in-welcome";
import { Brand } from "@/components/dashboard/brand";
import { DashboardShell } from "@/components/dashboard/dashboard-shell";
import { SignInForm } from "@/components/dashboard/identity-forms";
import { StatusPill } from "@/components/dashboard/status-pill";
import type { DemoViewer } from "@/lib/access";

import { LOCALES, type Locale } from "./config";
import { en } from "./messages/en";
import { si } from "./messages/si";
import { ta } from "./messages/ta";
import { I18nProvider } from "./provider";
import { createTranslator, formatCurrency, formatDateTime, type Messages } from "./translate";

const CATALOGS: Record<Locale, Messages> = { en, si, ta };

const inLocale = (locale: Locale, ui: ReactNode, available: readonly Locale[] = LOCALES) =>
  render(
    <I18nProvider available={available} locale={locale} messages={CATALOGS[locale]}>
      {ui}
    </I18nProvider>,
  );

describe.each(LOCALES)("the shared UI in %s", (locale) => {
  const t = createTranslator(CATALOGS[locale], locale);
  beforeEach(() => {
    cookieLocale.value = locale;
  });

  it("names the browser tab in the chosen language, keeping the brand", async () => {
    expect(await rootMetadata()).toMatchObject({ title: t("meta.title"), description: t("meta.description") });
    expect((await rootMetadata()).title).toContain("Sarvodaya Connect");
    expect(await welcomeMetadata()).toMatchObject({ title: t("meta.welcome"), robots: { index: false } });
  });

  it("shows page not found in the chosen language", async () => {
    inLocale(locale, await NotFound());
    expect(screen.getByRole("heading", { name: t("notFound.title") })).toBeInTheDocument();
    expect(screen.getByText(t("notFound.body"))).toBeInTheDocument();
    expect(screen.getByRole("link", { name: t("notFound.home") })).toHaveAttribute("href", "/dashboard");
    // The brand name stays; its tagline is translated.
    expect(screen.getByText("Sarvodaya Connect")).toBeInTheDocument();
    expect(screen.getByText(t("brand.tagline"))).toBeInTheDocument();
  });

  it("shows the founder's welcome in the chosen language", () => {
    inLocale(locale, <SignInWelcome />);
    expect(screen.getByRole("link", { name: t("welcome.skip") })).toHaveAttribute("href", "/dashboard");
    expect(screen.getByRole("img", { name: t("welcome.portraitAlt") })).toBeInTheDocument();
    expect(screen.getByRole("status")).toHaveTextContent(t("welcome.opening"));
  });

  it("labels the password eye in the chosen language", async () => {
    inLocale(locale, <SignInForm />);
    const eye = screen.getByRole("button", { name: t("signIn.showPassword") });
    await userEvent.click(eye);
    expect(eye).toHaveAccessibleName(t("signIn.hidePassword"));
    expect(screen.getByRole("heading", { level: 1 })).toHaveTextContent(t("signIn.title"));
  });

  it("translates a status label but keeps the stored value", () => {
    render(<StatusPill t={t} value="UNDER_REVIEW" />);
    expect(screen.getByText(t("status.underReview"))).toBeInTheDocument();
  });
});

describe("Brand without a provider", () => {
  it("falls back to English", () => {
    render(<Brand />);
    expect(screen.getByText("Village Society Registry")).toBeInTheDocument();
  });
});

const viewers: DemoViewer[] = [
  { id: "1", displayName: "Fictional HQ", initials: "FH", role: "HQ_ADMIN", roleLabel: "HQ", scopeLabel: "National", districtIds: "ALL" },
  { id: "2", displayName: "Fictional DM", initials: "FD", role: "DISTRICT_MANAGER", roleLabel: "DM", scopeLabel: "Fictional", districtIds: ["d"], societyIds: [] },
  { id: "3", displayName: "Fictional DDM", initials: "FD", role: "DEPUTY_DISTRICT_MANAGER", roleLabel: "DDM", scopeLabel: "Fictional", districtIds: ["d"], societyIds: ["s"] },
  { id: "4", displayName: "Fictional SPC", initials: "FS", role: "PROGRAMME_COORDINATOR", roleLabel: "SPC", scopeLabel: "2 Societies", districtIds: [], societyIds: ["s", "t"] },
  { id: "5", displayName: "Fictional Admin", initials: "FA", role: "SYSTEM_ADMIN", roleLabel: "System Administrator", scopeLabel: "National", districtIds: "ALL" },
];

describe.each(viewers)("the language choice in the $role shell", (viewer) => {
  beforeEach(() => {
    refresh.mockClear();
    setLocale.mockClear();
  });

  it("is in the sidebar, so every role can change language after sign-in", async () => {
    inLocale("si", <DashboardShell viewer={viewer}>content</DashboardShell>);
    const navigation = screen.getAllByRole("navigation", { name: si["shell.mainNavigation"] });
    const groups = navigation.map((nav) => within(nav).getByRole("group", { name: si["language.choose"] }));
    expect(groups.length).toBeGreaterThan(0);
    expect(within(groups[0]!).getByRole("button", { name: "සිංහල" })).toHaveAttribute("aria-pressed", "true");
    await userEvent.click(within(groups[0]!).getByRole("button", { name: "English" }));
    expect(setLocale).toHaveBeenCalledWith("en");
    await vi.waitFor(() => expect(refresh).toHaveBeenCalled());
  });

  it("is hidden while only English is available", () => {
    inLocale("en", <DashboardShell viewer={viewer}>content</DashboardShell>, ["en"]);
    expect(screen.queryByRole("group", { name: en["language.choose"] })).not.toBeInTheDocument();
  });
});

describe("the unread count", () => {
  it("is written for the chosen language in the alerts link", () => {
    inLocale("ta", <DashboardShell unreadCount={1200} viewer={viewers[0]!}>content</DashboardShell>);
    expect(screen.getByRole("link", { name: createTranslator(ta, "ta")("shell.alertsNew", { count: "1,200" }) })).toBeInTheDocument();
  });
});

describe("dates, times and amounts", () => {
  const instant = new Date("2026-12-10T05:30:00Z");

  it("uses Sri Lanka time and each language's month names", () => {
    expect(formatDateTime("en", instant)).toBe("10 Dec 2026, 11:00");
    expect(formatDateTime("si", instant)).toMatch(/[඀-෿]/);
    expect(formatDateTime("ta", instant)).toMatch(/[஀-௿]/);
    for (const locale of LOCALES) expect(formatDateTime(locale, instant.toISOString())).toContain("2026");
  });

  it("keeps LKR and the amount, and only changes the grouping", () => {
    expect(formatCurrency("en", 640000)).toBe("LKR 640,000");
    expect(formatCurrency("en", 1234.5)).toBe("LKR 1,234.5");
    for (const locale of LOCALES) {
      expect(formatCurrency(locale, 640000)).toMatch(/^LKR /);
      expect(formatCurrency(locale, 640000).replace(/\D/g, "")).toBe("640000");
    }
  });
});
