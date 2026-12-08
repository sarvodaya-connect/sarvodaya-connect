import { Module } from '@nestjs/common';

import { NotificationsModule } from '../notifications/notifications.module.js';
import { MonthlyMembershipController } from './monthly-membership.controller.js';
import { MonthlyMembershipService } from './monthly-membership.service.js';

/** Issue #273: monthly membership submissions and SPC corrections. */
@Module({
  imports: [NotificationsModule],
  controllers: [MonthlyMembershipController],
  providers: [MonthlyMembershipService],
})
export class MonthlyMembershipModule {}
