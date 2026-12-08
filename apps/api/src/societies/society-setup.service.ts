import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import type { Principal } from '../auth/principal.js';
import { executeDatabaseOperation } from '../prisma/prisma-operation.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type {
  SocietySetupCompleteDto,
  SocietySetupVerifyDto,
} from './dto/society-setup.dto.js';

export const S_NUMBER_MISMATCH =
  'This S number does not match your society. Check the number on your society documents and try again, or ask your DM or HQ to check your assignment';

/** The same S number typed with or without spaces, in any case. */
export function normaliseSocietyCode(code: string) {
  return code.replace(/\s+/g, '').toUpperCase();
}

/**
 * Issue #271: first-sign-in society setup for a Society Officer. The officer
 * confirms their assigned society, types its S number (checked here, never
 * shown to them during setup) and, when the phone allows it, captures the
 * society's GPS location. Finishing marks setup as done for the account, so
 * later sign-ins on any phone go straight to Home.
 */
@Injectable()
export class SocietySetupService {
  constructor(private readonly prisma: PrismaService) {}

  private async assignedSociety(id: string, principal: Principal) {
    if (
      !principal.roles.includes('SOCIETY_OFFICER') ||
      !principal.societyIds.includes(id)
    ) {
      throw new ForbiddenException(
        'Only the Society Officer assigned to this society can set it up',
      );
    }
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({
        where: { id },
        select: { id: true, societyCode: true, districtId: true },
      }),
    );
    if (!society) throw new NotFoundException('Society not found');
    return society;
  }

  private static assertCode(society: { societyCode: string }, typed: string) {
    if (
      normaliseSocietyCode(typed) !== normaliseSocietyCode(society.societyCode)
    ) {
      throw new BadRequestException(S_NUMBER_MISMATCH);
    }
  }

  async verify(id: string, input: SocietySetupVerifyDto, principal: Principal) {
    const society = await this.assignedSociety(id, principal);
    SocietySetupService.assertCode(society, input.societyCode);
    return { matches: true };
  }

  /**
   * Saves the captured location (when there is one) and marks setup done, in
   * one transaction. Finishing again keeps the first completion time; a new
   * location replaces the old one and is recorded in the society history.
   */
  async complete(
    id: string,
    input: SocietySetupCompleteDto,
    principal: Principal,
    now = new Date(),
  ) {
    const society = await this.assignedSociety(id, principal);
    SocietySetupService.assertCode(society, input.societyCode);
    const location = input.location;
    return executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        if (location) {
          await tx.society.update({
            where: { id },
            data: {
              latitude: location.latitude,
              longitude: location.longitude,
              locationAccuracyMeters: location.accuracyMeters,
              locationCapturedAt: now,
            },
          });
          await tx.platformAuditEvent.create({
            data: {
              actorId: principal.id,
              actorName: principal.displayName,
              actorRole: principal.roles[0] ?? null,
              action: 'SOCIETY_PROFILE_UPDATED',
              targetId: id,
              societyId: id,
              districtId: society.districtId,
              detail: `Location set from the Society Officer's phone at first sign-in, accurate to about ${Math.max(1, Math.round(location.accuracyMeters))} m`,
            },
          });
        }
        // Only set the time when it is still empty. A concurrent request
        // waits on the row lock, then matches nothing and reads the first
        // request's time, so every caller gets the same answer.
        await tx.platformAccount.updateMany({
          where: { id: principal.id, societySetupCompletedAt: null },
          data: { societySetupCompletedAt: now },
        });
        const account = await tx.platformAccount.findUnique({
          where: { id: principal.id },
          select: { societySetupCompletedAt: true },
        });
        return {
          societySetupCompletedAt: (
            account?.societySetupCompletedAt ?? now
          ).toISOString(),
        };
      }),
    );
  }
}
