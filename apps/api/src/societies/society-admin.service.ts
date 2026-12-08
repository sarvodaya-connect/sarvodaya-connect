import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { hasRole, type Principal } from '../auth/principal.js';
import { NicVaultService } from '../identity/nic-vault.service.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type {
  AssignStaffDto,
  CreateSocietyDto,
} from './dto/society-admin.dto.js';
import { EXCO_SEATS, assertValidCouncil } from './societies.service.js';
import { canViewSociety } from './society-access.policy.js';

const STAFF_ROLES = [
  'DISTRICT_MANAGER',
  'DEPUTY_DISTRICT_MANAGER',
  'PROGRAMME_COORDINATOR',
  'SOCIETY_OFFICER',
] as const;
type StaffRole = (typeof STAFF_ROLES)[number];

const accountFields = {
  id: true,
  displayName: true,
  username: true,
  role: true,
  status: true,
  districtId: true,
  societyIds: true,
} as const;

/**
 * Issue #272: the grade a District Manager's new society starts with. Only HQ
 * decides grades, so HQ changes it afterwards if needed.
 */
export const DM_STARTING_GRADE = 'C' as const;

/**
 * Issue #272: HQ administers every district; a District Manager only their
 * own. A DDM's temporary district access is view only and never counts, nor
 * does any other role.
 */
export function canAdministerDistrict(
  principal: Principal,
  districtId: string,
) {
  if (hasRole(principal, 'HQ_ADMIN')) return true;
  return (
    hasRole(principal, 'DISTRICT_MANAGER') &&
    principal.districtIds.includes(districtId)
  );
}

function assertCanAdminister(principal: Principal, districtId: string) {
  if (!canAdministerDistrict(principal, districtId))
    throw new ForbiddenException(
      'Only HQ or the District Manager for this district can do this',
    );
}

/**
 * V5 D05a "Assign responsible staff" and D05n "Create a society record".
 * HQ does both anywhere; since issue #272 a District Manager does both in
 * their own district. The society record itself lists the staff.
 */
@Injectable()
export class SocietyAdminService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly nicVault: NicVaultService,
  ) {}

  private async visibleSociety(id: string, principal: Principal) {
    const society = await this.prisma.society.findUnique({
      where: { id },
      select: { id: true, nameEn: true, societyCode: true, districtId: true },
    });
    // 404 rather than 403, so a society outside the scope is not revealed.
    if (!society || !canViewSociety(principal, society))
      throw new NotFoundException('Society not found');
    return society;
  }

  /** D05a choices: active accounts of each role in the society's district. */
  async staffOptions(id: string, principal: Principal) {
    const society = await this.visibleSociety(id, principal);
    assertCanAdminister(principal, society.districtId);
    const rows = await this.prisma.platformAccount.findMany({
      where: {
        districtId: society.districtId,
        status: 'ACTIVE',
        role: { in: [...STAFF_ROLES] },
      },
      select: accountFields,
      orderBy: { displayName: 'asc' },
    });
    const of = (role: StaffRole) =>
      rows
        .filter((row) => row.role === role)
        .map((row) => ({
          id: row.id,
          displayName: row.displayName,
          username: row.username,
          assignedHere: row.societyIds.includes(society.id),
          // A Society Officer looks after one society; choosing them moves them here.
          otherSocieties: row.societyIds.filter((other) => other !== society.id)
            .length,
        }));
    return {
      districtManagers: of('DISTRICT_MANAGER'),
      deputies: of('DEPUTY_DISTRICT_MANAGER'),
      coordinators: of('PROGRAMME_COORDINATOR'),
      officers: of('SOCIETY_OFFICER'),
    };
  }

  /**
   * D05a: one DDM, one SPC and one Society Officer per society. Choosing
   * someone replaces whoever held that role here; a Society Officer moves from
   * their old society. Everyone whose access changes is signed out, so their
   * next request uses the new scope.
   */
  async assign(id: string, input: AssignStaffDto, principal: Principal) {
    const society = await this.visibleSociety(id, principal);
    assertCanAdminister(principal, society.districtId);
    const wanted: [StaffRole, string | null][] = [
      ['DEPUTY_DISTRICT_MANAGER', input.deputyId],
      ['PROGRAMME_COORDINATOR', input.coordinatorId],
      ['SOCIETY_OFFICER', input.officerId],
    ];
    const chosenIds = wanted.flatMap(([, accountId]) =>
      accountId ? [accountId] : [],
    );
    const chosen = await this.prisma.platformAccount.findMany({
      where: { id: { in: chosenIds } },
      select: accountFields,
    });
    for (const [role, accountId] of wanted) {
      if (!accountId) continue;
      const account = chosen.find((row) => row.id === accountId);
      if (!account || account.role !== role)
        throw new BadRequestException('Choose an account with the right role');
      if (account.status !== 'ACTIVE')
        throw new BadRequestException(
          `${account.displayName}'s account is not active`,
        );
      if (account.districtId !== society.districtId)
        throw new BadRequestException(
          `${account.displayName} works in a different district`,
        );
    }
    const changed: string[] = [];
    await this.prisma.$transaction(async (tx) => {
      for (const [role, accountId] of wanted) {
        const holders = await tx.platformAccount.findMany({
          where: { role, societyIds: { has: society.id } },
          select: accountFields,
        });
        for (const holder of holders) {
          if (holder.id === accountId) continue;
          await tx.platformAccount.update({
            where: { id: holder.id },
            data: {
              societyIds: holder.societyIds.filter(
                (other) => other !== society.id,
              ),
            },
          });
          changed.push(holder.id);
        }
        const account = chosen.find((row) => row.id === accountId);
        if (account && !account.societyIds.includes(society.id)) {
          await tx.platformAccount.update({
            where: { id: account.id },
            data: {
              societyIds:
                role === 'SOCIETY_OFFICER'
                  ? [society.id]
                  : [...account.societyIds, society.id],
            },
          });
          changed.push(account.id);
        }
      }
      if (changed.length) {
        await tx.accountSession.deleteMany({
          where: { accountId: { in: changed } },
        });
        await tx.platformAuditEvent.create({
          data: {
            actorId: principal.id,
            actorName: principal.displayName,
            actorRole: principal.roles[0] ?? null,
            action: 'SOCIETY_STAFF_ASSIGNED',
            targetId: society.id,
            societyId: society.id,
            districtId: society.districtId,
            detail: `Responsible staff changed for ${society.nameEn}; ${changed.length} account(s) signed out`,
          },
        });
      }
    });
    return { changedAccounts: changed.length };
  }

  /**
   * Issue #272: the districts the user may create a society in, with how many
   * active SPCs each has, so a form can fix the district and say when no SPC
   * can be assigned before anything is typed.
   */
  async creationOptions(principal: Principal) {
    const hq = hasRole(principal, 'HQ_ADMIN');
    if (!hq && !hasRole(principal, 'DISTRICT_MANAGER'))
      throw new ForbiddenException(
        'Only HQ or a District Manager can create societies',
      );
    const districts = await this.prisma.district.findMany({
      where: hq ? {} : { id: { in: principal.districtIds } },
      select: { id: true, nameEn: true, code: true },
      orderBy: { nameEn: 'asc' },
    });
    const counts = await this.prisma.platformAccount.groupBy({
      by: ['districtId'],
      where: {
        role: 'PROGRAMME_COORDINATOR',
        status: 'ACTIVE',
        districtId: { in: districts.map((district) => district.id) },
      },
      _count: { _all: true },
    });
    return {
      districts: districts.map((district) => ({
        ...district,
        coordinators:
          counts.find((row) => row.districtId === district.id)?._count._all ??
          0,
      })),
      canSetGrade: hq,
      startingGrade: DM_STARTING_GRADE,
    };
  }

  /**
   * D05n: HQ creates a society with its details and starting grade. The Exco
   * starts empty; the Society Officer assigned next (D05a) enters it, and the
   * record shows it as incomplete until all 25 seats are filled.
   *
   * Issue #272: a District Manager may create one in their own district. They
   * do not choose the grade (it starts at C until HQ decides), and they cannot
   * create one where no active SPC could be assigned to it.
   */
  async create(input: CreateSocietyDto, principal: Principal) {
    const hq = hasRole(principal, 'HQ_ADMIN');
    if (!hq && !hasRole(principal, 'DISTRICT_MANAGER'))
      throw new ForbiddenException(
        'Only HQ or a District Manager can create societies',
      );
    if (!hq && !principal.districtIds.includes(input.districtId))
      throw new ForbiddenException(
        'You can create societies only in your own district',
      );
    // `null` counts as sent: @IsOptional lets it past the grade check.
    if (!hq && input.grade !== undefined)
      throw new ForbiddenException("Only HQ sets a society's grade");
    if (hq && input.grade == null)
      throw new BadRequestException('Choose the starting grade');
    // Exco seats (with NICs) on a new society are an older HQ client's
    // shortcut. A District Manager's society gets its Exco from the Society
    // Officer assigned to it, and the NIC vault would refuse a DM only after
    // the society was saved, so refuse before anything is written.
    if (!hq && input.council !== undefined)
      throw new ForbiddenException(
        'Only HQ can send Exco members with a new society. The Society Officer you assign enters the Exco.',
      );
    const grade = input.grade ?? DM_STARTING_GRADE;
    const code = input.societyCode.trim().toUpperCase();
    const existing = await this.prisma.society.findUnique({
      where: { societyCode: code },
      select: { nameEn: true },
    });
    if (existing)
      throw new ConflictException(
        `${code} is already used by ${existing.nameEn}. Check the number on the registration.`,
      );
    const district = await this.prisma.district.findUnique({
      where: { id: input.districtId },
      select: { nameEn: true },
    });
    if (!district) throw new BadRequestException('Select a valid district');
    // Issue #272: a DM's new society must be able to have an SPC.
    if (
      !hq &&
      !(await this.prisma.platformAccount.count({
        where: {
          role: 'PROGRAMME_COORDINATOR',
          status: 'ACTIVE',
          districtId: input.districtId,
        },
      }))
    )
      throw new ConflictException(
        `No SPC is available in ${district.nameEn}, so the society could not be created. Ask HQ to add or reactivate an SPC for the district, then create it.`,
      );
    // The Exco is entered later by the Society Officer HQ assigns (D05a).
    const council = input.council ?? [];
    assertValidCouncil(council);
    const now = new Date();
    const society = await this.prisma.$transaction(async (tx) => {
      const created = await tx.society.create({
        data: {
          societyCode: code,
          nameEn: input.nameEn,
          nameLocal: input.nameLocal,
          districtId: input.districtId,
          dsDivision: input.dsDivision,
          gnDivision: input.gnDivision,
          addressLine: input.addressLine,
          memberCount: input.memberCount,
          // Issue #143: the first membership figure is saved now.
          membershipUpdatedAt: now,
          landline: input.landline || null,
          businessDescription: input.businessDescription || null,
          latitude: input.latitude,
          longitude: input.longitude,
          status: 'ACTIVE',
          grade,
          // A DM's starting grade is not a grade decision: HQ makes those.
          ...(hq
            ? {
                gradeChangedAt: now,
                gradeChangedByName: principal.displayName,
                gradeChangedByRole: principal.roles[0] ?? null,
              }
            : {}),
        },
      });
      if (council.length)
        await tx.societyCouncilMember.createMany({
          data: council.map((member) => ({
            societyId: created.id,
            seatNumber: member.seatNumber,
            fullName: member.fullName,
            position: member.position,
            seatType: member.seatType,
            phone: member.phone,
            email: member.email,
            age: member.age,
            profession: member.profession,
            addressLine: member.addressLine,
            ...(member.dateOfBirth
              ? { dateOfBirth: new Date(`${member.dateOfBirth}T00:00:00.000Z`) }
              : {}),
            isActive: true,
            isPrimaryContact: member.isPrimaryContact,
          })),
        });
      await tx.platformAuditEvent.create({
        data: {
          actorId: principal.id,
          actorName: principal.displayName,
          actorRole: principal.roles[0] ?? null,
          action: 'SOCIETY_CREATED',
          targetId: created.id,
          societyId: created.id,
          districtId: created.districtId,
          detail: [
            hq
              ? `Society ${code} created with grade ${grade}`
              : `Society ${code} created by the District Manager with starting grade ${grade} for HQ to confirm`,
            council.length
              ? ` and ${council.length} of ${EXCO_SEATS} Exco members`
              : '; Exco not entered yet',
          ].join(''),
        },
      });
      return created;
    });
    // NICs are encrypted by the NIC vault; they never go into the audit log.
    const withNic = council.filter((member) => member.nic);
    if (withNic.length) {
      const members = await this.prisma.societyCouncilMember.findMany({
        where: { societyId: society.id },
        select: { id: true, seatNumber: true },
      });
      for (const member of withNic) {
        const row = members.find(
          (item) => item.seatNumber === member.seatNumber,
        )!;
        await this.nicVault.set(society.id, row.id, member.nic!, principal);
      }
    }
    return { id: society.id, societyCode: society.societyCode };
  }
}
