/**
 * Issue #273 (V6 M06mm, M06mr, M06mrv): monthly membership by age and
 * gender, one regular submission per society per month, and corrections the
 * assigned SPC reviews.
 */

/** "2026-12": a reporting month. */
export type ReportingMonth = string;

export interface MembershipCounts {
  male18Plus: number;
  female18Plus: number;
  maleUnder18: number;
  femaleUnder18: number;
}

/** The counts with the total and breakdowns the API works out. */
export interface MembershipFigures extends MembershipCounts {
  total: number;
  male: number;
  female: number;
  adults: number;
  under18: number;
}

export type MembershipCorrectionStatus = "PENDING" | "APPROVED" | "REJECTED";

export interface MembershipActor {
  name: string;
  role: string | null;
}

export interface MembershipCorrection {
  id: string;
  status: MembershipCorrectionStatus;
  figures: MembershipFigures;
  reason: string;
  requestedBy: MembershipActor;
  requestedAt: string;
  reviewedBy: MembershipActor | null;
  reviewedAt: string | null;
  reviewComment: string | null;
}

export interface MonthlyMembershipSubmission {
  id: string;
  month: ReportingMonth;
  /** As first submitted: never changed. */
  original: MembershipFigures;
  /** After the newest approved correction, or the original. */
  current: MembershipFigures;
  corrected: boolean;
  submittedBy: MembershipActor;
  submittedAt: string;
  pendingCorrectionId: string | null;
  /** Newest first. */
  corrections: MembershipCorrection[];
}

/** POST answers: `replayed` is true when a retry returned the saved record. */
export interface MonthlyMembershipResult extends MonthlyMembershipSubmission {
  replayed: boolean;
}

/** GET /societies/:id/membership/monthly */
export interface MonthlyMembershipView {
  society: { id: string; name: string };
  reportingMonth: ReportingMonth;
  current: MonthlyMembershipSubmission | null;
  /** Months the officer may still submit: this month and the one before. */
  monthsOpen: ReportingMonth[];
  /** Newest month first, up to 24. */
  submissions: MonthlyMembershipSubmission[];
  /** The society profile's figures. Older records have no age-by-gender split. */
  profile: {
    total: number | null;
    female: number | null;
    male: number | null;
    under18: number | null;
    updatedAt: string | null;
    byAgeAndGender: null;
  };
  /** Counted separately, never inside the members. */
  executiveCommittee: { activeSeats: number };
  permissions: {
    canSubmit: boolean;
    canRequestCorrection: boolean;
    canReview: boolean;
  };
}

export interface MonthlyMembershipInput extends MembershipCounts {
  month: ReportingMonth;
  clientMutationId: string;
}

export interface MembershipCorrectionInput extends MembershipCounts {
  reason: string;
  clientMutationId: string;
}

/** A comment is required to reject. */
export interface MembershipCorrectionDecision {
  comment?: string;
}

export interface MembershipCorrectionQueueItem extends MembershipCorrection {
  society: { id: string; name: string };
  submission: MonthlyMembershipSubmission;
}

/** GET /membership/corrections (the assigned SPC). */
export interface MembershipCorrectionQueue {
  waiting: MembershipCorrectionQueueItem[];
  decidedRecently: MembershipCorrectionQueueItem[];
}
