import { Module } from '@nestjs/common';

import { NotificationAccessService } from './notification-access.service.js';
import { NotificationsController } from './notifications.controller.js';
import { NotificationsRepository } from './notifications.repository.js';
import { NotificationsService } from './notifications.service.js';

@Module({
  controllers: [NotificationsController],
  providers: [
    NotificationsService,
    NotificationsRepository,
    NotificationAccessService,
  ],
  exports: [NotificationsService],
})
export class NotificationsModule {}
