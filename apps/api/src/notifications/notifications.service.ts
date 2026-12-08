import { Inject, Injectable, NotFoundException } from '@nestjs/common';

import type { Principal } from '../auth/principal.js';
import { USER_DIRECTORY, type UserDirectory } from '../auth/user-directory.js';
import {
  ALERT_FILTERS,
  type NotificationQueryDto,
} from './dto/notification-query.dto.js';
import { NotificationAccessService } from './notification-access.service.js';
import {
  type NewNotification,
  type NotificationRecord,
  NotificationsRepository,
} from './notifications.repository.js';

export function toNotificationResponse(
  record: NotificationRecord,
  hidden = false,
) {
  return {
    id: record.id,
    category: record.category,
    ...(record.topic ? { topic: record.topic } : {}),
    title: hidden ? 'This item is no longer available' : record.title,
    ...(!hidden && record.body ? { body: record.body } : {}),
    ...(!hidden && record.linkPath ? { linkPath: record.linkPath } : {}),
    ...(!hidden && record.societyId ? { societyId: record.societyId } : {}),
    ...(!hidden && record.documentId ? { documentId: record.documentId } : {}),
    read: record.readAt !== null,
    ...(record.readAt ? { readAt: record.readAt.toISOString() } : {}),
    createdAt: record.createdAt.toISOString(),
  };
}

@Injectable()
export class NotificationsService {
  constructor(
    private readonly repository: NotificationsRepository,
    @Inject(USER_DIRECTORY) private readonly users: UserDirectory,
    private readonly access: NotificationAccessService,
  ) {}

  /** The signed-in user's own notifications, newest first. */
  async list(principal: Principal, query: NotificationQueryDto) {
    const { records, totalItems, unreadCount } =
      await this.repository.listForRecipient(principal.id, {
        unreadOnly: query.unreadOnly,
        page: query.page,
        pageSize: query.pageSize,
        ...(query.filter ? { topics: [...ALERT_FILTERS[query.filter]] } : {}),
      });
    const hidden = await this.access.hiddenIds(principal, records);
    return {
      data: records.map((record) =>
        toNotificationResponse(record, hidden.has(record.id)),
      ),
      meta: {
        page: query.page,
        pageSize: query.pageSize,
        totalItems,
        totalPages: Math.ceil(totalItems / query.pageSize),
        unreadCount,
      },
    };
  }

  /** Users can only change their own notifications; others are reported as not found. */
  async markRead(principal: Principal, id: string) {
    const changed = await this.repository.markRead(
      id,
      principal.id,
      new Date(),
    );
    if (changed === 0 && !(await this.repository.exists(id, principal.id))) {
      throw new NotFoundException('Notification not found');
    }
    return { id, read: true };
  }

  async markAllRead(principal: Principal) {
    return {
      updated: await this.repository.markAllRead(principal.id, new Date()),
    };
  }

  /** Sends the same notification to each listed user (SC-65 grade requests and decisions). */
  async notifyUsers(
    recipientUserIds: string[],
    notification: Omit<NewNotification, 'recipientUserId'>,
  ): Promise<number> {
    const recipients = [...new Set(recipientUserIds)];
    if (recipients.length === 0) return 0;
    const result = await this.repository.createMany(
      recipients.map((recipientUserId) => ({
        ...notification,
        recipientUserId,
      })),
    );
    return result.count;
  }

  /** Sends one notification to every reviewer of the district (District Managers and HQ). */
  async notifyReviewers(
    input: Omit<NewNotification, 'recipientUserId'> & {
      districtId: string;
      excludeUserId?: string;
    },
  ): Promise<number> {
    const { districtId, excludeUserId, ...notification } = input;
    const recipients = (await this.users.findReviewerIds(districtId)).filter(
      (id) => id !== excludeUserId,
    );
    if (recipients.length === 0) return 0;
    const result = await this.repository.createMany(
      recipients.map((recipientUserId) => ({
        ...notification,
        recipientUserId,
      })),
    );
    return result.count;
  }
}
