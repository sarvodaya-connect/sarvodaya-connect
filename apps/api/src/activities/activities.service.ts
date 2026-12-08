import {
  BadRequestException,
  ConflictException,
  Injectable,
  Logger,
  NotFoundException,
} from '@nestjs/common';

import type { Principal } from '../auth/principal.js';
import { notificationKey } from '../notifications/notification-keys.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { canViewSociety } from '../societies/society-access.policy.js';
import type {
  ActivityInputDto,
  ApproveActivityDto,
  SendBackActivityDto,
} from './activities.dto.js';
import {
  ActivitiesRepository,
  type ActivityRow,
} from './activities.repository.js';
import { toQueueItem, toWorkPlanActivity } from './activity.mappers.js';
import {
  activityEntry,
  finalClassification,
} from './activity-classification.js';
import {
  assertCanAddActivities,
  assertCanReviewActivities,
  canAddActivities,
  canReviewActivities,
} from './activity.policy.js';

const SRI_LANKA_OFFSET_MS = 5.5 * 60 * 60 * 1000;

/** Work plans can be made for last year, this year and the next two (Sri Lanka time). */
export function plannableYears(now = new Date()) {
  const year = new Date(now.getTime() + SRI_LANKA_OFFSET_MS).getUTCFullYear();
  return { first: year - 1, last: year + 2 };
}

const MONTHS = [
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

/** V5 PR 4: activities, SPC approval and UN SDGs. */
@Injectable()
export class ActivitiesService {
  private readonly logger = new Logger(ActivitiesService.name);

  constructor(
    private readonly repository: ActivitiesRepository,
    private readonly notifications: NotificationsService,
  ) {}

  /** Societies outside the user's scope are reported as not found. */
  private async visibleSociety(id: string, principal: Principal) {
    const society = await this.repository.findSociety(id);
    if (!society || !canViewSociety(principal, society)) {
      throw new NotFoundException('Society not found');
    }
    return society;
  }

  /** Activities of societies outside the user's scope are reported as not found. */
  private async visibleActivity(id: string, principal: Principal) {
    const activity = await this.repository.findActivity(id);
    if (!activity || !canViewSociety(principal, activity.society)) {
      throw new NotFoundException('Activity not found');
    }
    return activity;
  }

  private checkPlan(input: ActivityInputDto) {
    const { first, last } = plannableYears();
    if (input.year < first || input.year > last) {
      throw new BadRequestException(
        `Choose a work-plan year from ${first} to ${last}`,
      );
    }
    if (
      input.youthParticipants != null &&
      input.youthParticipants >
        (input.femaleParticipants ?? 0) + (input.maleParticipants ?? 0)
    ) {
      throw new BadRequestException(
        'Youth are counted inside the female and male participants, so they cannot be more than both together',
      );
    }
    if (
      input.womenHeadedHouseholds != null &&
      input.womenHeadedHouseholds > (input.householdsBenefited ?? 0)
    ) {
      throw new BadRequestException(
        'Women-headed households are part of the households benefited, so they cannot be more',
      );
    }
  }

  private detail(activity: ActivityRow, principal: Principal) {
    return {
      ...toWorkPlanActivity(activity),
      version: activity.updatedAt.toISOString(),
      society: {
        id: activity.society.id,
        name: activity.society.nameEn,
        societyCode: activity.society.societyCode,
      },
      permissions: {
        canEdit:
          activity.status !== 'APPROVED' &&
          canAddActivities(principal, activity.society),
        canReview:
          activity.status === 'WAITING_FOR_SPC' &&
          canReviewActivities(principal, activity.society),
      },
    };
  }

  /** M09a–M09d: the Society Officer sends a new activity to the SPC. */
  async create(
    societyId: string,
    input: ActivityInputDto,
    principal: Principal,
  ) {
    const society = await this.visibleSociety(societyId, principal);
    assertCanAddActivities(principal, society);
    this.checkPlan(input);
    const entry = activityEntry(input);
    // Issue #277: the same submit sent twice returns the activity it already
    // made, and nothing is saved again.
    const mutationId = input.clientMutationId;
    const alreadySent = async () => {
      const existing = mutationId
        ? await this.repository.findByMutation(principal.id, mutationId)
        : null;
      if (existing && existing.societyId !== society.id) {
        throw new ConflictException('This activity ID was already used');
      }
      return existing;
    };
    let activity = await alreadySent();
    if (!activity) {
      try {
        activity = await this.repository.create(
          society,
          input,
          entry,
          principal,
        );
      } catch (error) {
        // Two copies of the submit arrived together and the other one won.
        activity = await alreadySent();
        if (!activity) throw error;
      }
    }
    // A replay sends again only while the activity still waits for the SPC:
    // if the first attempt saved it but could not notify, the retry finishes
    // the job, and the key skips anyone already told.
    if (activity.status !== 'WAITING_FOR_SPC') {
      return this.detail(activity, principal);
    }
    await this.notify(
      () => this.repository.spcRecipientIds(society.id),
      principal,
      {
        dedupeKey: notificationKey.activityCreated(activity.id),
        category: 'APPROVAL',
        topic: 'ACTIVITY',
        title: `Activity to approve: ${activity.name} · ${society.nameEn}`,
        body: `${principal.displayName} planned it for ${MONTHS[activity.month - 1]} ${activity.year}. Review its classification and approve it, or send it back.`,
        linkPath: `/activities-to-approve/${activity.id}`,
        societyId: society.id,
      },
      activity.id,
    );
    return this.detail(activity, principal);
  }

  /** Changes an activity that is waiting or was sent back, and sends it again. */
  async update(
    societyId: string,
    activityId: string,
    input: ActivityInputDto,
    principal: Principal,
  ) {
    const society = await this.visibleSociety(societyId, principal);
    const existing = await this.repository.findActivity(activityId);
    if (!existing || existing.societyId !== society.id) {
      throw new NotFoundException('Activity not found');
    }
    assertCanAddActivities(principal, society);
    this.checkPlan(input);
    const activity = await this.repository.update(
      activityId,
      society,
      input,
      activityEntry(input),
      principal,
    );
    return this.detail(activity, principal);
  }

  async get(activityId: string, principal: Principal) {
    return this.detail(
      await this.visibleActivity(activityId, principal),
      principal,
    );
  }

  /** SP06 / M50: the SPC's waiting activities and recent approvals. */
  async queue(principal: Principal) {
    const { waiting, approved } = await this.repository.queue(
      principal.societyIds,
    );
    return {
      waiting: waiting.map(toQueueItem),
      approvedRecently: approved.map(toQueueItem),
      societyCount: principal.societyIds.length,
    };
  }

  /**
   * SP07 / M51: the SPC approves. Issue #275: a catalogue activity keeps its
   * applied classification and the SPC may only add to it; Other is
   * classified by the SPC. See finalClassification.
   */
  async approve(
    activityId: string,
    input: ApproveActivityDto,
    principal: Principal,
  ) {
    const existing = await this.visibleActivity(activityId, principal);
    assertCanReviewActivities(principal, existing.society);
    // Current clients send the version the SPC reviewed, so an edit made
    // while they were reviewing is refused. Installed clients from before the
    // version field send none: they are checked against the version read
    // here, and their SDGs only add to a catalogue activity's applied ones.
    const reviewedAt =
      input.reviewedVersion == null
        ? existing.updatedAt
        : new Date(input.reviewedVersion);
    if (reviewedAt.getTime() !== existing.updatedAt.getTime()) {
      throw new ConflictException(
        'Reload the activity before approving. It may have changed since you opened it.',
      );
    }
    const final = finalClassification(existing, input);
    const sdgs = final.sdgs;
    const activity = await this.repository.approve(
      activityId,
      { ...existing.society, name: existing.society.nameEn },
      final,
      reviewedAt,
      principal,
    );
    await this.notify(
      async () => (activity.createdById ? [activity.createdById] : []),
      principal,
      {
        dedupeKey: notificationKey.activityApproved(activity.id),
        category: 'APPROVAL',
        topic: 'ACTIVITY',
        title: `Activity approved: ${activity.name}`,
        body: `${principal.displayName} (SPC) approved it with UN SDG ${sdgs.join(', ')}. It now counts in the activity figures.`,
        linkPath: `/societies/${activity.societyId}/work-plan`,
        societyId: activity.societyId,
      },
      activity.id,
    );
    return this.detail(activity, principal);
  }

  /** M51b: the SPC sends the activity back to the Society Officer. */
  async sendBack(
    activityId: string,
    input: SendBackActivityDto,
    principal: Principal,
  ) {
    const existing = await this.visibleActivity(activityId, principal);
    assertCanReviewActivities(principal, existing.society);
    const activity = await this.repository.sendBack(
      activityId,
      existing.society,
      input.comment,
      principal,
    );
    await this.notify(
      async () => (activity.createdById ? [activity.createdById] : []),
      principal,
      {
        dedupeKey: notificationKey.activitySentBack(
          activity.id,
          activity.reviewedAt ?? new Date(),
        ),
        category: 'RETURNED',
        topic: 'ACTIVITY',
        title: `Activity sent back: ${activity.name}`,
        body: input.comment
          ? `${principal.displayName} (SPC): “${input.comment}”`
          : `${principal.displayName} (SPC) asked you to change it before approving.`,
        linkPath: `/societies/${activity.societyId}/work-plan`,
        societyId: activity.societyId,
      },
      activity.id,
    );
    return this.detail(activity, principal);
  }

  /** A failed notification must not undo a saved activity or decision. */
  private async notify(
    recipients: () => Promise<string[]>,
    principal: Principal,
    notification: Parameters<NotificationsService['notifyUsers']>[1],
    activityId: string,
  ) {
    try {
      const ids = (await recipients()).filter((id) => id !== principal.id);
      await this.notifications.notifyUsers(ids, notification);
    } catch (error) {
      this.logger.warn(
        `Could not send notifications for activity ${activityId}`,
        error as Error,
      );
    }
  }
}
