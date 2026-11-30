import { Module } from '@nestjs/common';

import { EconomyController } from './economy.controller.js';
import { EconomyRepository } from './economy.repository.js';
import { EconomyService } from './economy.service.js';
import { MemberBusinessController } from './member-business.controller.js';
import { MemberBusinessService } from './member-business.service.js';

/** Issue #145: Village Economic Profile. */
@Module({
  controllers: [EconomyController, MemberBusinessController],
  providers: [EconomyService, EconomyRepository, MemberBusinessService],
})
export class EconomyModule {}
