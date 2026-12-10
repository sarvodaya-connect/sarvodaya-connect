import { ENGLISH } from "@/i18n/english";
import type { Translator } from "@/i18n/translate";

/**
 * Issue #273: the SPC's membership corrections, in the chosen language.
 * Numbers and dates follow the reader's language too.
 */
export const membershipCopy = (t: Translator = ENGLISH) => ({
  title: t("mc.title"),
  subtitle: t("mc.subtitle"),
  eyebrowWaiting: t("mc.eyebrowWaiting"),
  eyebrowDecided: t("mc.eyebrowDecided"),
  waitingCount: (count: string) => t("mc.waitingCount", { count }),
  emptyTitle: t("mc.emptyTitle"),
  emptyBody: t("mc.emptyBody"),
  noneDecided: t("mc.noneDecided"),
  requestedBy: (name: string, when: string) => t("mc.requestedBy", { name, when }),
  colGroup: t("mc.colGroup"),
  colNow: t("mc.colNow"),
  colProposed: t("mc.colProposed"),
  colSociety: t("mc.colSociety"),
  colMonth: t("mc.colMonth"),
  colTotal: t("mc.total"),
  colDecision: t("mc.colDecision"),
  male18: t("mc.male18"),
  female18: t("mc.female18"),
  maleUnder18: t("mc.maleUnder18"),
  femaleUnder18: t("mc.femaleUnder18"),
  total: t("mc.total"),
  originalNote: (total: string) => t("mc.originalNote", { total }),
  approve: t("mc.approve"),
  approving: t("mc.approving"),
  reject: t("mc.reject"),
  rejecting: t("mc.rejecting"),
  rejectTitle: t("mc.rejectTitle"),
  rejectBody: t("mc.rejectBody"),
  rejectReason: t("mc.rejectReason"),
  rejectNeedsReason: t("mc.rejectNeedsReason"),
  cancel: t("acc.cancel"),
  decisionFailed: t("mc.decisionFailed"),
  approved: t("mc.approved"),
  rejected: t("mc.rejected"),
  status: { PENDING: t("mc.status.PENDING"), APPROVED: t("mc.status.APPROVED"), REJECTED: t("mc.status.REJECTED") },
  asks: (name: string, month: string) => t("mc.asks", { name, month }),
  onlyYou: t("mc.onlyYou"),
  approveNote: (month: string, total: string) => t("mc.approveNote", { month, total }),
  chartLabel: t("mc.chartLabel"),
  excoNote: t("mc.excoNote"),
});

/** The English copy, for code and tests that have no translator. */
export const MEMBERSHIP_COPY = membershipCopy();
