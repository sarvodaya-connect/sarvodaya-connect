import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  UseGuards,
} from '@nestjs/common';

import { AuthenticationGuard } from '../auth/authentication.guard.js';
import { CurrentPrincipal } from '../auth/current-principal.decorator.js';
import type { Principal } from '../auth/principal.js';
import { RequireRoles } from '../auth/require-roles.decorator.js';
import { RolesGuard } from '../auth/roles.guard.js';
import {
  CorrectionDecisionDto,
  MembershipCorrectionDto,
  MonthlySubmissionDto,
} from './monthly-membership.dto.js';
import { MonthlyMembershipService } from './monthly-membership.service.js';

/**
 * Issue #273 endpoints (V6 M06mm, M06mr, M06mrv). Every handler checks the
 * society scope and the role rule on the server.
 */
@Controller()
@UseGuards(AuthenticationGuard, RolesGuard)
export class MonthlyMembershipController {
  constructor(private readonly service: MonthlyMembershipService) {}

  /** M06mm: the reporting month, its submission and the history. */
  @Get('societies/:id/membership/monthly')
  view(
    @Param('id', new ParseUUIDPipe()) id: string,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.view(id, principal);
  }

  /** M06mm: Society Officer only; one regular submission per month. */
  @Post('societies/:id/membership/monthly')
  @RequireRoles('SOCIETY_OFFICER')
  submit(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: MonthlySubmissionDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.submit(id, input, principal);
  }

  /** M06mr: Society Officer only; the SPC reviews it. */
  @Post('membership/monthly/:submissionId/corrections')
  @RequireRoles('SOCIETY_OFFICER')
  requestCorrection(
    @Param('submissionId', new ParseUUIDPipe()) submissionId: string,
    @Body() input: MembershipCorrectionDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.requestCorrection(submissionId, input, principal);
  }

  /** M06mrv: the SPC's waiting corrections. */
  @Get('membership/corrections')
  @RequireRoles('PROGRAMME_COORDINATOR')
  queue(@CurrentPrincipal() principal: Principal) {
    return this.service.queue(principal);
  }

  @Post('membership/corrections/:id/approve')
  @HttpCode(200)
  @RequireRoles('PROGRAMME_COORDINATOR')
  approve(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: CorrectionDecisionDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.approve(id, input, principal);
  }

  @Post('membership/corrections/:id/reject')
  @HttpCode(200)
  @RequireRoles('PROGRAMME_COORDINATOR')
  reject(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: CorrectionDecisionDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.reject(id, input, principal);
  }
}
