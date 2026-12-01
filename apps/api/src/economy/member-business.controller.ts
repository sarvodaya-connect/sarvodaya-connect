import {
  Body,
  Controller,
  Get,
  Header,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';

import { AuthenticationGuard } from '../auth/authentication.guard.js';
import { CurrentPrincipal } from '../auth/current-principal.decorator.js';
import type { Principal } from '../auth/principal.js';
import { RequireRoles } from '../auth/require-roles.decorator.js';
import { RolesGuard } from '../auth/roles.guard.js';
import {
  MemberBusinessInputDto,
  MemberBusinessUpdateDto,
} from './member-business.dto.js';
import { MemberBusinessService } from './member-business.service.js';

const uuid = () => new ParseUUIDPipe();

/**
 * Issue #274: Member Businesses in the Village Economic Profile. Reads follow
 * the society record's scope; only the assigned Society Officer writes
 * (checked per society in the service).
 */
@Controller()
@UseGuards(AuthenticationGuard, RolesGuard)
export class MemberBusinessController {
  constructor(private readonly service: MemberBusinessService) {}

  @Get('societies/:id/member-businesses')
  list(
    @Param('id', uuid()) id: string,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.list(id, principal);
  }

  @Post('societies/:id/member-businesses')
  @RequireRoles('SOCIETY_OFFICER')
  create(
    @Param('id', uuid()) id: string,
    @Body() input: MemberBusinessInputDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.create(id, input, principal);
  }

  @Get('member-businesses/:id')
  detail(
    @Param('id', uuid()) id: string,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.detail(id, principal);
  }

  @Patch('member-businesses/:id')
  @RequireRoles('SOCIETY_OFFICER')
  update(
    @Param('id', uuid()) id: string,
    @Body() input: MemberBusinessUpdateDto,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.update(id, input, principal);
  }

  @Post('member-businesses/:id/nic/reveal')
  @HttpCode(200)
  @Header('Cache-Control', 'no-store')
  revealNic(
    @Param('id', uuid()) id: string,
    @CurrentPrincipal() principal: Principal,
  ) {
    return this.service.revealNic(id, principal);
  }
}
