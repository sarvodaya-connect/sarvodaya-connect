import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { Prisma } from '../generated/prisma/client.js';

import type { Principal } from '../auth/principal.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { executeDatabaseOperation } from '../prisma/prisma-operation.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { canViewSociety } from '../societies/society-access.policy.js';
import type {
  CorrectionDecisionDto,
  MembershipCorrectionDto,
  MonthlySubmissionDto,
} from './monthly-membership.dto.js';
import {
  assertCanReviewMembership,
  assertCanSubmitMembership,
  canReviewMembership,
  canSubmitMembership,
} from './monthly-membership.policy.js';
import {
  monthDate,
  monthKey,
  reportingMonth,
  submittableMonths,
} from './reporting-month.js';

const MONTH_NAMES = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/** "December 2026", for messages. Screens format the month themselves. */
function monthName(month: string) {
  const [year, number] = month.split('-').map(Number) as [number, number];
  return `${MONTH_NAMES[number - 1]} ${year}`;
}

interface Counts {
  male18Plus: number;
  female18Plus: number;
  maleUnder18: number;
  femaleUnder18: number;
}

const countsOf = (row: Counts) => ({
  male18Plus: row.male18Plus,
  female18Plus: row.female18Plus,
  maleUnder18: row.maleUnder18,
  femaleUnder18: row.femaleUnder18,
});

const totalOf = (row: Counts) =>
  row.male18Plus + row.female18Plus + row.maleUnder18 + row.femaleUnder18;

const sameCounts = (a: Counts, b: Counts) =>
  a.male18Plus === b.male18Plus &&
  a.female18Plus === b.female18Plus &&
  a.maleUnder18 === b.maleUnder18 &&
  a.femaleUnder18 === b.femaleUnder18;

/** The figures with their total and the breakdowns the chart shows. */
function figures(row: Counts) {
  return {
    ...countsOf(row),
    total: totalOf(row),
    male: row.male18Plus + row.maleUnder18,
    female: row.female18Plus + row.femaleUnder18,
    adults: row.male18Plus + row.female18Plus,
    under18: row.maleUnder18 + row.femaleUnder18,
  };
}

function actorFields(principal: Principal) {
  return {
    actorId: principal.id,
    actorName: principal.displayName,
    actorRole: principal.roles[0] ?? null,
  };
}

/** True for a unique-constraint failure, also when wrapped by executeDatabaseOperation. */
function isUniqueViolation(error: unknown): boolean {
  if (
    error instanceof Prisma.PrismaClientKnownRequestError &&
    error.code === 'P2002'
  )
    return true;
  const cause = (error as { cause?: unknown } | null)?.cause;
  return cause !== undefined && cause !== error && isUniqueViolation(cause);
}

const correctionInclude = {
  submission: {
    include: {
      society: { select: { id: true, nameEn: true, districtId: true } },
    },
  },
} satisfies Prisma.MonthlyMembershipCorrectionInclude;

type SubmissionRow = Prisma.MonthlyMembershipSubmissionGetPayload<{
  include: { corrections: true };
}>;
type CorrectionRow = SubmissionRow['corrections'][number];

function toCorrection(row: CorrectionRow) {
  return {
    id: row.id,
    status: row.status,
    figures: figures(row),
    reason: row.reason,
    requestedBy: { name: row.requestedByName, role: row.requestedByRole },
    requestedAt: row.requestedAt.toISOString(),
    reviewedBy: row.reviewedByName
      ? { name: row.reviewedByName, role: row.reviewedByRole }
      : null,
    reviewedAt: row.reviewedAt?.toISOString() ?? null,
    reviewComment: row.reviewComment,
  };
}

/** The original, never changed, and the figures that count after corrections. */
function toSubmission(row: SubmissionRow) {
  const corrections = [...row.corrections].sort(
    (a, b) => b.requestedAt.getTime() - a.requestedAt.getTime(),
  );
  const approved = corrections
    .filter((c) => c.status === 'APPROVED')
    .sort((a, b) => b.reviewedAt!.getTime() - a.reviewedAt!.getTime())[0];
  const pending = corrections.find((c) => c.status === 'PENDING');
  return {
    id: row.id,
    month: monthKey(row.month),
    original: figures(row),
    current: figures(approved ?? row),
    corrected: !!approved,
    submittedBy: { name: row.submittedByName, role: row.submittedByRole },
    submittedAt: row.submittedAt.toISOString(),
    pendingCorrectionId: pending?.id ?? null,
    corrections: corrections.map(toCorrection),
  };
}

/**
 * Issue #273 (V6 M06mm, M06mr, M06mrv): monthly membership by age and
 * gender, one regular submission per society per month, and corrections the
 * assigned SPC reviews. A submission is never changed after it is saved; an
 * approved correction supersedes its figures and both stay in the history.
 */
@Injectable()
export class MonthlyMembershipService {
  private readonly logger = new Logger(MonthlyMembershipService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  /** Societies outside the user's scope are reported as not found. */
  private async visibleSociety(id: string, principal: Principal) {
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({
        where: { id },
        select: {
          id: true,
          nameEn: true,
          districtId: true,
          memberCount: true,
          femaleMembers: true,
          maleMembers: true,
          under18Members: true,
          membershipUpdatedAt: true,
        },
      }),
    );
    if (!society || !canViewSociety(principal, society)) {
      throw new NotFoundException('Society not found');
    }
    return society;
  }

  private async findSubmission(id: string) {
    return executeDatabaseOperation(() =>
      this.prisma.monthlyMembershipSubmission.findUnique({
        where: { id },
        include: { corrections: true },
      }),
    );
  }

  /** M06mm: the reporting month, its submission and the history. */
  async view(societyId: string, principal: Principal) {
    const society = await this.visibleSociety(societyId, principal);
    const [rows, excoSeats] = await executeDatabaseOperation(() =>
      Promise.all([
        this.prisma.monthlyMembershipSubmission.findMany({
          where: { societyId },
          include: { corrections: true },
          orderBy: { month: 'desc' },
          take: 24,
        }),
        this.prisma.societyCouncilMember.count({
          where: { societyId, isActive: true },
        }),
      ]),
    );
    const submissions = rows.map(toSubmission);
    const month = reportingMonth();
    const open = submittableMonths().filter(
      (m) => !submissions.some((s) => s.month === m),
    );
    const canSubmit = canSubmitMembership(principal, society);
    return {
      society: { id: society.id, name: society.nameEn },
      reportingMonth: month,
      current: submissions.find((s) => s.month === month) ?? null,
      monthsOpen: canSubmit ? open : [],
      submissions,
      // Figures saved before monthly submissions: never split by age and
      // gender, and never given invented figures.
      profile: {
        total: society.memberCount,
        female: society.femaleMembers,
        male: society.maleMembers,
        under18: society.under18Members,
        updatedAt: society.membershipUpdatedAt?.toISOString() ?? null,
        byAgeAndGender: null,
      },
      // Executive Committee seats are counted separately, never in the members.
      executiveCommittee: { activeSeats: excoSeats },
      permissions: {
        canSubmit: canSubmit && open.length > 0,
        canRequestCorrection: canSubmit,
        canReview: canReviewMembership(principal, society),
      },
    };
  }

  /** The saved submission for a retried request, or null. */
  private async submissionReplay(
    societyId: string,
    input: MonthlySubmissionDto,
    principal: Principal,
  ) {
    const replay = await executeDatabaseOperation(() =>
      this.prisma.monthlyMembershipSubmission.findUnique({
        where: {
          submittedById_clientMutationId: {
            submittedById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
        include: { corrections: true },
      }),
    );
    if (!replay) return null;
    if (
      replay.societyId.toLowerCase() !== societyId.toLowerCase() ||
      monthKey(replay.month) !== input.month ||
      !sameCounts(replay, input)
    ) {
      throw new ConflictException('This submission ID was already used');
    }
    return { ...toSubmission(replay), replayed: true };
  }

  /**
   * M06mm: the Society Officer submits the month. One regular submission per
   * society per month: a second one, also when two arrive together, is
   * refused, and a retry of the same one returns it.
   */
  async submit(
    societyId: string,
    input: MonthlySubmissionDto,
    principal: Principal,
  ) {
    const replay = await this.submissionReplay(societyId, input, principal);
    if (replay) return replay;
    const society = await this.visibleSociety(societyId, principal);
    assertCanSubmitMembership(principal, society);
    if (!submittableMonths().includes(input.month)) {
      throw new BadRequestException(
        'Submit membership for this month or the month before it',
      );
    }
    let created: SubmissionRow;
    try {
      created = await executeDatabaseOperation(() =>
        this.prisma.$transaction(async (tx) => {
          const row = await tx.monthlyMembershipSubmission.create({
            data: {
              societyId: society.id,
              month: monthDate(input.month),
              ...countsOf(input),
              total: totalOf(input),
              clientMutationId: input.clientMutationId,
              submittedById: principal.id,
              submittedByName: principal.displayName,
              submittedByRole: principal.roles[0] ?? null,
            },
            include: { corrections: true },
          });
          await this.syncProfileIfLatest(tx, row, row);
          await tx.platformAuditEvent.create({
            data: {
              ...actorFields(principal),
              action: 'MEMBERSHIP_MONTH_SUBMITTED',
              targetId: row.id,
              societyId: society.id,
              districtId: society.districtId,
              detail: `${monthName(input.month)}: ${row.total} members`,
            },
          });
          return row;
        }),
      );
    } catch (error) {
      if (isUniqueViolation(error)) {
        const raced = await this.submissionReplay(societyId, input, principal);
        if (raced) return raced;
        throw new ConflictException(
          `Membership for ${monthName(input.month)} was already submitted. Ask for a correction instead.`,
        );
      }
      throw error;
    }
    return { ...toSubmission(created), replayed: false };
  }

  /** The saved correction for a retried request, or null. */
  private async correctionReplay(
    submissionId: string,
    input: MembershipCorrectionDto,
    principal: Principal,
  ) {
    const replay = await executeDatabaseOperation(() =>
      this.prisma.monthlyMembershipCorrection.findUnique({
        where: {
          requestedById_clientMutationId: {
            requestedById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
      }),
    );
    if (!replay) return null;
    if (
      replay.submissionId.toLowerCase() !== submissionId.toLowerCase() ||
      !sameCounts(replay, input) ||
      replay.reason !== input.reason
    ) {
      throw new ConflictException('This correction ID was already used');
    }
    const submission = await this.findSubmission(replay.submissionId);
    return { ...toSubmission(submission!), replayed: true };
  }

  /** M06mr: the Society Officer asks for a correction; the SPC is told. */
  async requestCorrection(
    submissionId: string,
    input: MembershipCorrectionDto,
    principal: Principal,
  ) {
    const replay = await this.correctionReplay(submissionId, input, principal);
    if (replay) return replay;
    const submission = await this.findSubmission(submissionId);
    if (!submission) throw new NotFoundException('Submission not found');
    const society = await this.visibleSociety(
      submission.societyId,
      principal,
    ).catch(() => {
      throw new NotFoundException('Submission not found');
    });
    assertCanSubmitMembership(principal, society);
    const current = toSubmission(submission).current;
    if (sameCounts(current, input)) {
      throw new BadRequestException(
        'The corrected figures are the same as the current ones',
      );
    }
    const month = monthKey(submission.month);
    try {
      await executeDatabaseOperation(() =>
        this.prisma.$transaction(async (tx) => {
          const row = await tx.monthlyMembershipCorrection.create({
            data: {
              submissionId: submission.id,
              ...countsOf(input),
              total: totalOf(input),
              reason: input.reason,
              clientMutationId: input.clientMutationId,
              requestedById: principal.id,
              requestedByName: principal.displayName,
              requestedByRole: principal.roles[0] ?? null,
            },
          });
          await tx.platformAuditEvent.create({
            data: {
              ...actorFields(principal),
              action: 'MEMBERSHIP_CORRECTION_REQUESTED',
              targetId: row.id,
              societyId: society.id,
              districtId: society.districtId,
              detail: `${monthName(month)}: ${current.total} → ${row.total} members`,
            },
          });
        }),
      );
    } catch (error) {
      if (isUniqueViolation(error)) {
        const raced = await this.correctionReplay(
          submissionId,
          input,
          principal,
        );
        if (raced) return raced;
        throw new ConflictException(
          'A correction for this month is already waiting for the SPC',
        );
      }
      throw error;
    }
    await this.notify(
      () => this.spcIds(society.id),
      principal,
      {
        category: 'REQUEST',
        topic: 'RECORDS',
        title: `Membership correction to review: ${society.nameEn}`,
        body: `${principal.displayName} asked to correct ${monthName(month)} from ${current.total} to ${totalOf(input)} members.`,
        linkPath: `/membership/corrections`,
        societyId: society.id,
      },
      submission.id,
    );
    const updated = await this.findSubmission(submission.id);
    return { ...toSubmission(updated!), replayed: false };
  }

  /** SP: the SPC's waiting corrections and recent decisions. */
  async queue(principal: Principal) {
    const where = { submission: { societyId: { in: principal.societyIds } } };
    const [waiting, decided] = await executeDatabaseOperation(() =>
      Promise.all([
        this.prisma.monthlyMembershipCorrection.findMany({
          where: { ...where, status: 'PENDING' },
          include: correctionInclude,
          orderBy: { requestedAt: 'asc' },
          take: 100,
        }),
        this.prisma.monthlyMembershipCorrection.findMany({
          where: { ...where, status: { not: 'PENDING' } },
          include: correctionInclude,
          orderBy: { reviewedAt: 'desc' },
          take: 20,
        }),
      ]),
    );
    return {
      waiting: await this.queueItems(waiting),
      decidedRecently: await this.queueItems(decided),
    };
  }

  private async queueItems(
    rows: Prisma.MonthlyMembershipCorrectionGetPayload<{
      include: typeof correctionInclude;
    }>[],
  ) {
    const submissions = await executeDatabaseOperation(() =>
      this.prisma.monthlyMembershipSubmission.findMany({
        where: { id: { in: [...new Set(rows.map((r) => r.submissionId))] } },
        include: { corrections: true },
      }),
    );
    const byId = new Map(submissions.map((s) => [s.id, toSubmission(s)]));
    return rows.map((row) => ({
      ...toCorrection(row),
      society: {
        id: row.submission.society.id,
        name: row.submission.society.nameEn,
      },
      submission: byId.get(row.submissionId)!,
    }));
  }

  /** M06mrv: the SPC approves; the corrected figures count from now on. */
  approve(id: string, input: CorrectionDecisionDto, principal: Principal) {
    return this.decide(id, 'APPROVED', input, principal);
  }

  /** M06mrv: the SPC rejects with a reason; the figures stay as they were. */
  reject(id: string, input: CorrectionDecisionDto, principal: Principal) {
    if (!input.comment) {
      throw new BadRequestException('Say why the correction is rejected');
    }
    return this.decide(id, 'REJECTED', input, principal);
  }

  private async decide(
    id: string,
    status: 'APPROVED' | 'REJECTED',
    input: CorrectionDecisionDto,
    principal: Principal,
  ) {
    const correction = await executeDatabaseOperation(() =>
      this.prisma.monthlyMembershipCorrection.findUnique({
        where: { id },
        include: correctionInclude,
      }),
    );
    const society = correction?.submission.society;
    if (!correction || !society || !canViewSociety(principal, society)) {
      throw new NotFoundException('Correction not found');
    }
    assertCanReviewMembership(principal, society);
    const month = monthKey(correction.submission.month);
    await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        // Only a waiting correction changes, so two decisions cannot both win.
        const changed = await tx.monthlyMembershipCorrection.updateMany({
          where: { id, status: 'PENDING' },
          data: {
            status,
            reviewedById: principal.id,
            reviewedByName: principal.displayName,
            reviewedByRole: principal.roles[0] ?? null,
            reviewedAt: new Date(),
            reviewComment: input.comment || null,
          },
        });
        if (changed.count === 0) {
          throw new ConflictException('This correction was already reviewed');
        }
        if (status === 'APPROVED') {
          await this.syncProfileIfLatest(tx, correction.submission, correction);
        }
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action:
              status === 'APPROVED'
                ? 'MEMBERSHIP_CORRECTION_APPROVED'
                : 'MEMBERSHIP_CORRECTION_REJECTED',
            targetId: id,
            societyId: society.id,
            districtId: society.districtId,
            detail: `${monthName(month)}: ${correction.total} members`,
          },
        });
      }),
    );
    await this.notify(
      async () => [correction.requestedById],
      principal,
      {
        category: status === 'APPROVED' ? 'APPROVAL' : 'RETURNED',
        topic: 'RECORDS',
        title:
          status === 'APPROVED'
            ? `Membership correction approved: ${monthName(month)}`
            : `Membership correction not approved: ${monthName(month)}`,
        body:
          status === 'APPROVED'
            ? `${principal.displayName} (SPC) approved ${correction.total} members.`
            : `${principal.displayName} (SPC): “${input.comment}”`,
        linkPath: `/societies/${society.id}/membership`,
        societyId: society.id,
      },
      correction.submissionId,
    );
    const updated = await this.findSubmission(correction.submissionId);
    return toSubmission(updated!);
  }

  /**
   * The society's profile figures follow the newest submitted month, so the
   * existing membership screens and reports stay current. Older months
   * never overwrite newer figures.
   */
  private async syncProfileIfLatest(
    tx: Prisma.TransactionClient,
    submission: { id: string; societyId: string; month: Date },
    counts: Counts,
  ) {
    const newest = await tx.monthlyMembershipSubmission.findFirst({
      where: { societyId: submission.societyId },
      orderBy: { month: 'desc' },
      select: { id: true },
    });
    if (newest?.id !== submission.id) return;
    const f = figures(counts);
    await tx.society.update({
      where: { id: submission.societyId },
      data: {
        memberCount: f.total,
        femaleMembers: f.female,
        maleMembers: f.male,
        under18Members: f.under18,
        membershipUpdatedAt: new Date(),
      },
    });
  }

  private async spcIds(societyId: string) {
    const accounts = await executeDatabaseOperation(() =>
      this.prisma.platformAccount.findMany({
        where: {
          role: 'PROGRAMME_COORDINATOR',
          status: 'ACTIVE',
          societyIds: { has: societyId },
        },
        select: { id: true },
      }),
    );
    return accounts.map((a) => a.id);
  }

  /** A failed notification must not undo a saved submission or decision. */
  private async notify(
    recipients: () => Promise<string[]>,
    principal: Principal,
    notification: Parameters<NotificationsService['notifyUsers']>[1],
    submissionId: string,
  ) {
    try {
      const ids = (await recipients()).filter((id) => id !== principal.id);
      await this.notifications.notifyUsers(ids, notification);
    } catch (error) {
      this.logger.warn(
        `Could not send notifications for membership ${submissionId}`,
        error as Error,
      );
    }
  }
}
