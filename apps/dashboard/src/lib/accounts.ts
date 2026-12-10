import type { AccountSummary, ScopeOptions, UserRole } from "@sarvodaya-connect/api-contracts";

import { ENGLISH } from "@/i18n/english";
import type { MessageKey } from "@/i18n/messages/en";
import { formatDate, formatNumber, SRI_LANKA_TIME_ZONE, type Translator } from "@/i18n/translate";

/**
 * Role names on D16. Kept here, not in the client form module, so server
 * pages get the values and not a client reference.
 */
export const ROLE_LABELS: Record<UserRole, string> = {
  SOCIETY_OFFICER: "Society Officer",
  PROGRAMME_COORDINATOR: "SPC",
  DEPUTY_DISTRICT_MANAGER: "DDM",
  DISTRICT_MANAGER: "DM",
  HQ_ADMIN: "HQ",
};

const ROLE_KEYS: Record<UserRole, MessageKey> = {
  SOCIETY_OFFICER: "acc.role.SOCIETY_OFFICER",
  PROGRAMME_COORDINATOR: "acc.role.PROGRAMME_COORDINATOR",
  DEPUTY_DISTRICT_MANAGER: "acc.role.DEPUTY_DISTRICT_MANAGER",
  DISTRICT_MANAGER: "acc.role.DISTRICT_MANAGER",
  HQ_ADMIN: "acc.role.HQ_ADMIN",
};

/** A role's short name in the chosen language. The stored role value never changes. */
export const roleLabel = (role: UserRole, t: Translator = ENGLISH) => t(ROLE_KEYS[role]);

/** V5 D16 role tabs. */
export const ACCOUNT_TABS = [
  { key: "all", label: "acc.tab.all", roles: null },
  { key: "officers", label: "acc.tab.officers", roles: ["SOCIETY_OFFICER"] },
  { key: "spcs", label: "acc.tab.spcs", roles: ["PROGRAMME_COORDINATOR"] },
  { key: "managers", label: "acc.tab.managers", roles: ["DEPUTY_DISTRICT_MANAGER", "DISTRICT_MANAGER"] },
  { key: "hq", label: "acc.tab.hq", roles: ["HQ_ADMIN"] },
] as const satisfies readonly { key: string; label: MessageKey; roles: readonly UserRole[] | null }[];

export type AccountTab = (typeof ACCOUNT_TABS)[number]["key"];

export type AccountFilters = { tab: AccountTab; q: string; role: string; district: string };

export function parseAccountFilters(params: Record<string, string | string[] | undefined>): AccountFilters {
  const one = (key: string) => {
    const value = params[key];
    return (Array.isArray(value) ? value[0] : value)?.trim() ?? "";
  };
  const tab = ACCOUNT_TABS.find((item) => item.key === one("tab"))?.key ?? "all";
  return { tab, q: one("q").slice(0, 100), role: one("role"), district: one("district") };
}

function inTab(account: AccountSummary, tab: AccountTab) {
  const roles = ACCOUNT_TABS.find((item) => item.key === tab)!.roles as readonly UserRole[] | null;
  return roles === null || roles.includes(account.role);
}

export function filterAccounts(accounts: AccountSummary[], filters: AccountFilters) {
  const query = filters.q.toLowerCase();
  return accounts.filter(
    (account) =>
      inTab(account, filters.tab) &&
      (!filters.role || account.role === filters.role) &&
      (!filters.district || account.districtId === filters.district) &&
      (!query ||
        account.displayName.toLowerCase().includes(query) ||
        account.username.toLowerCase().includes(query)),
  );
}

export function tabCounts(accounts: AccountSummary[]): Record<AccountTab, number> {
  return Object.fromEntries(
    ACCOUNT_TABS.map((tab) => [tab.key, accounts.filter((account) => inTab(account, tab.key)).length]),
  ) as Record<AccountTab, number>;
}

/** V5 D16 Scope column, for example "12 societies · Kurunegala" or "Kurunegala District". */
export function scopeLabel(account: AccountSummary, options: ScopeOptions, t: Translator = ENGLISH): string {
  const district = options.districts.find((item) => item.id === account.districtId)?.nameEn;
  switch (account.role) {
    case "HQ_ADMIN":
      return t("scope.national");
    case "DISTRICT_MANAGER":
      return district ? t("acc.scope.district", { district }) : t("acc.scope.noDistrict");
    case "SOCIETY_OFFICER": {
      const society = options.societies.find((item) => item.id === account.societyIds[0]);
      return society?.nameEn ?? t("acc.scope.noSociety");
    }
    default: {
      const count = account.societyIds.length;
      const societies = t.plural("acc.scope.societies", count);
      return district ? `${societies} · ${district}` : societies;
    }
  }
}

/** V5 D16 Password column. The password itself is never sent to the dashboard. */
export function passwordLabel(account: AccountSummary, t: Translator = ENGLISH): string {
  if (!account.passwordSetAt) return t("acc.password.notSet");
  const when = formatDate(t.locale, new Date(account.passwordSetAt), { day: "2-digit", month: "short", timeZone: SRI_LANKA_TIME_ZONE });
  return t(account.passwordSetCount > 1 ? "acc.password.setAgain" : "acc.password.set", { when });
}

export function statusLabel(account: AccountSummary, t: Translator = ENGLISH): { label: string; tone: "active" | "inactive" | "pending" } {
  if (account.status === "ACTIVE") return { label: t("status.active"), tone: "active" };
  if (account.status === "INACTIVE") return { label: t("status.inactive"), tone: "inactive" };
  // Accounts made before V5 that never had a password set by HQ.
  return { label: t("acc.status.needsPassword"), tone: "pending" };
}

/** "12 accounts", in the chosen language. */
export const accountCount = (count: number, t: Translator = ENGLISH) => t.plural("acc.count", count, { count: formatNumber(t.locale, count) });

/** The word HQ types to confirm Delete Account, exactly as shown (the API checks it too). */
export const DELETE_CONFIRMATION = "delete";
