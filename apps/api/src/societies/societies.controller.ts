import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { CurrentPrincipal } from '../auth/current-principal.decorator.js';
import { AuthenticationGuard } from '../auth/authentication.guard.js';
import { RolesGuard } from '../auth/roles.guard.js';
import type { Principal } from '../auth/principal.js';
import { RequireRoles } from '../auth/require-roles.decorator.js';
import { SocietyQueryDto } from './dto/society-query.dto.js';
import {
  MembershipQueryDto,
  SocietyCouncilUpdateDto,
  SocietyMembershipUpdateDto,
  SocietyProfileUpdateDto,
} from './dto/society-updates.dto.js';
import { DistrictAccessService } from '../identity/district-access.service.js';
import { SocietiesService } from './societies.service.js';
import {
  SocietySetupCompleteDto,
  SocietySetupVerifyDto,
} from './dto/society-setup.dto.js';
import { SocietySetupService } from './society-setup.service.js';

@Controller('societies')
@UseGuards(AuthenticationGuard, RolesGuard)
export class SocietiesController {
  constructor(
    private readonly service: SocietiesService,
    private readonly access: DistrictAccessService,
    private readonly setup: SocietySetupService,
  ) {}

  /** Issue #271: checks the S number the officer typed during setup. */
  @Post(':id/first-login/verify')
  @HttpCode(200)
  @RequireRoles('SOCIETY_OFFICER')
  verifySetup(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietySetupVerifyDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.setup.verify(id, input, principal);
  }

  /** Issue #271: saves the captured location, if any, and finishes setup. */
  @Post(':id/first-login/complete')
  @HttpCode(200)
  @RequireRoles('SOCIETY_OFFICER')
  completeSetup(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietySetupCompleteDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.setup.complete(id, input, principal);
  }

  @Get()
  list(
    @Query() query: SocietyQueryDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.list(query, principal);
  }

  @Get('map')
  map(@CurrentPrincipal() principal: Principal) {
    return this.service.map(principal);
  }

  @Get('membership')
  @UseGuards(AuthenticationGuard, RolesGuard)
  membership(
    @Query() query: MembershipQueryDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.membership(query.year, principal);
  }

  @Patch(':id/profile')
  @UseGuards(AuthenticationGuard, RolesGuard)
  @RequireRoles(
    'SOCIETY_OFFICER',
    'PROGRAMME_COORDINATOR',
    'DEPUTY_DISTRICT_MANAGER',
    'HQ_ADMIN',
  )
  updateProfile(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietyProfileUpdateDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.updateProfile(id, input, principal);
  }

  @Put(':id/profile')
  @UseGuards(AuthenticationGuard, RolesGuard)
  @RequireRoles(
    'SOCIETY_OFFICER',
    'PROGRAMME_COORDINATOR',
    'DEPUTY_DISTRICT_MANAGER',
    'HQ_ADMIN',
  )
  createOrReplaceProfile(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietyProfileUpdateDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.updateProfile(id, input, principal);
  }

  @Put(':id/council')
  @UseGuards(AuthenticationGuard, RolesGuard)
  @RequireRoles(
    'SOCIETY_OFFICER',
    'PROGRAMME_COORDINATOR',
    'DEPUTY_DISTRICT_MANAGER',
    'HQ_ADMIN',
  )
  updateCouncil(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietyCouncilUpdateDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.updateCouncil(id, input, principal);
  }

  @Put(':id/membership')
  @UseGuards(AuthenticationGuard, RolesGuard)
  @RequireRoles(
    'SOCIETY_OFFICER',
    'PROGRAMME_COORDINATOR',
    'DEPUTY_DISTRICT_MANAGER',
    'HQ_ADMIN',
  )
  updateMembership(
    @Param('id', new ParseUUIDPipe()) id: string,
    @Body() input: SocietyMembershipUpdateDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.updateMembership(id, input, principal);
  }

  @Get(':id')
  async getById(
    @Param('id', new ParseUUIDPipe()) id: string,
    @CurrentPrincipal() principal: Principal,
  ) {
    const record = await this.service.getById(id, principal);
    // V5 DD06: opening a district society with temporary access is recorded.
    await this.access.recordOpen(principal, {
      id: record.id,
      districtId: record.district.id,
    });
    return record;
  }
}
