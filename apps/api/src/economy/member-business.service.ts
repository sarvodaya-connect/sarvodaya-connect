import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'node:crypto';

import type { Principal } from '../auth/principal.js';
import type { MemberBusiness } from '../generated/prisma/client.js';
import {
  decryptNic,
  encryptNic,
  nicKey,
} from '../identity/nic-vault.service.js';
import { executeDatabaseOperation } from '../prisma/prisma-operation.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { canViewSociety } from '../societies/society-access.policy.js';
import { assertCanManageEconomy, canManageEconomy } from './economy.policy.js';
import type {
  MemberBusinessInputDto,
  MemberBusinessUpdateDto,
} from './member-business.dto.js';

/** Issue #274: the most member businesses one society can record. */
export const MAX_MEMBER_BUSINESSES = 500;

/** Additional data bound into each encrypted NIC: it opens for this record only. */
const nicContext = (societyId: string, id: string) =>
  `${societyId}:member-business:${id}`;

const masked = (lastFour: string) => `••••${lastFour}`;

/**
 * What every response shows of a member business. The NIC is only ever
 * masked here; the full number comes from the audited reveal.
 */
export function toMemberBusiness(row: MemberBusiness) {
  return {
    id: row.id,
    societyId: row.societyId,
    name: row.name,
    member: { name: row.memberName, nicMasked: masked(row.memberNicLastFour) },
    industry: row.industry,
    otherIndustry: row.otherIndustry,
    products: row.products,
    otherProduct: row.otherProduct,
    description: row.description,
    status: row.status,
    closedAt: row.closedAt?.toISOString() ?? null,
    version: row.version,
    createdBy: { name: row.createdByName, role: row.createdByRole },
    updatedBy: row.updatedByName
      ? { name: row.updatedByName, role: row.updatedByRole }
      : null,
    createdAt: row.createdAt.toISOString(),
    updatedAt: row.updatedAt.toISOString(),
  };
}

type Fields = {
  name: string;
  memberName: string;
  industry: string;
  otherIndustry: string | null;
  products: string[];
  otherProduct: string | null;
  description: string | null;
  status: MemberBusiness['status'];
  closedAt: Date | null;
};

/**
 * Issue #274: businesses run by society members, kept apart from the
 * society's own businesses and their production records. The same rules as
 * the Village Economic Profile: people who can see the society can read
 * them; only its assigned Society Officer can change them. The member's NIC
 * is encrypted at rest, masked in every response and never written to the
 * audit log, which records only what changed.
 */
@Injectable()
export class MemberBusinessService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {}

  private async visibleSociety(id: string, principal: Principal) {
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({ where: { id } }),
    );
    if (!society || !canViewSociety(principal, society))
      throw new NotFoundException('Society not found');
    return society;
  }

  private async visibleBusiness(id: string, principal: Principal) {
    const business = await executeDatabaseOperation(() =>
      this.prisma.memberBusiness.findUnique({
        where: { id },
        include: { society: true },
      }),
    );
    if (!business || !canViewSociety(principal, business.society))
      throw new NotFoundException('Member business not found');
    return business;
  }

  private static fields(
    input: Omit<Fields, 'closedAt' | 'status'> & {
      status?: Fields['status'];
    },
    current?: MemberBusiness,
  ): Fields {
    const otherIndustry =
      input.industry === 'OTHER' ? input.otherIndustry : null;
    if (input.industry === 'OTHER' && !otherIndustry)
      throw new BadRequestException(
        'Describe the industry when choosing Other',
      );
    const otherProduct = input.products.includes('OTHER')
      ? input.otherProduct
      : null;
    if (input.products.includes('OTHER') && !otherProduct)
      throw new BadRequestException(
        'Describe the product or item when choosing Other',
      );
    const status = input.status ?? current?.status ?? 'OPERATING';
    return {
      ...input,
      otherIndustry,
      otherProduct,
      status,
      closedAt: status === 'CLOSED' ? (current?.closedAt ?? new Date()) : null,
    };
  }

  private audit(
    action: string,
    business: { id: string; societyId: string },
    districtId: string,
    principal: Principal,
    detail = '',
  ) {
    return {
      actorId: principal.id,
      actorName: principal.displayName,
      actorRole: principal.roles[0] ?? null,
      action,
      targetId: business.id,
      societyId: business.societyId,
      districtId,
      detail,
    };
  }

  /** GET /societies/:id/member-businesses */
  async list(societyId: string, principal: Principal) {
    const society = await this.visibleSociety(societyId, principal);
    const rows = await executeDatabaseOperation(() =>
      this.prisma.memberBusiness.findMany({
        where: { societyId: society.id },
        orderBy: [{ name: 'asc' }, { id: 'asc' }],
      }),
    );
    return {
      businesses: rows.map(toMemberBusiness),
      permissions: { canManage: canManageEconomy(principal, society) },
    };
  }

  /** GET /member-businesses/:id */
  async detail(id: string, principal: Principal) {
    return toMemberBusiness(await this.visibleBusiness(id, principal));
  }

  async create(
    societyId: string,
    input: MemberBusinessInputDto,
    principal: Principal,
  ) {
    const society = await this.visibleSociety(societyId, principal);
    assertCanManageEconomy(principal, society);
    const count = await executeDatabaseOperation(() =>
      this.prisma.memberBusiness.count({ where: { societyId: society.id } }),
    );
    if (count >= MAX_MEMBER_BUSINESSES)
      throw new BadRequestException(
        `A society can record at most ${MAX_MEMBER_BUSINESSES} member businesses`,
      );
    const fields = MemberBusinessService.fields({
      name: input.name,
      memberName: input.memberName,
      industry: input.industry,
      otherIndustry: input.otherIndustry ?? null,
      products: input.products ?? [],
      otherProduct: input.otherProduct ?? null,
      description: input.description ?? null,
      status: input.status,
    });
    const id = randomUUID();
    const ciphertext = encryptNic(
      nicKey(this.config),
      input.memberNic,
      nicContext(society.id, id),
    );
    const created = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const row = await tx.memberBusiness.create({
          data: {
            id,
            societyId: society.id,
            ...fields,
            memberNicCiphertext: ciphertext,
            memberNicLastFour: input.memberNic.slice(-4),
            createdById: principal.id,
            createdByName: principal.displayName,
            createdByRole: principal.roles[0] ?? null,
          },
        });
        await tx.platformAuditEvent.create({
          data: this.audit(
            'MEMBER_BUSINESS_CREATED',
            row,
            society.districtId,
            principal,
            `Member business added: ${row.name}`,
          ),
        });
        return row;
      }),
    );
    return toMemberBusiness(created);
  }

  /** Saving what is already saved changes nothing, so a retry is harmless. */
  async update(
    id: string,
    input: MemberBusinessUpdateDto,
    principal: Principal,
  ) {
    const business = await this.visibleBusiness(id, principal);
    assertCanManageEconomy(principal, business.society);
    const fields = MemberBusinessService.fields(
      {
        name: input.name ?? business.name,
        memberName: input.memberName ?? business.memberName,
        industry: input.industry ?? business.industry,
        otherIndustry:
          input.otherIndustry !== undefined
            ? input.otherIndustry
            : business.otherIndustry,
        products: input.products ?? business.products,
        otherProduct:
          input.otherProduct !== undefined
            ? input.otherProduct
            : business.otherProduct,
        description:
          input.description !== undefined
            ? input.description
            : business.description,
        status: input.status,
      },
      business,
    );
    const changed = (Object.keys(fields) as (keyof Fields)[]).filter(
      (key) =>
        JSON.stringify(fields[key]) !==
        JSON.stringify(business[key as keyof MemberBusiness]),
    );
    const nicChanged =
      input.memberNic !== undefined &&
      decryptNic(
        nicKey(this.config),
        business.memberNicCiphertext,
        nicContext(business.societyId, business.id),
      ) !== input.memberNic;
    // Nothing to change (for example a retry of a save that worked): no
    // version check, as for society businesses.
    if (!changed.length && !nicChanged) return toMemberBusiness(business);
    const updated = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const { count } = await tx.memberBusiness.updateMany({
          where: { id: business.id, version: input.version },
          data: {
            ...fields,
            ...(nicChanged
              ? {
                  memberNicCiphertext: encryptNic(
                    nicKey(this.config),
                    input.memberNic!,
                    nicContext(business.societyId, business.id),
                  ),
                  memberNicLastFour: input.memberNic!.slice(-4),
                }
              : {}),
            version: { increment: 1 },
            updatedByName: principal.displayName,
            updatedByRole: principal.roles[0] ?? null,
          },
        });
        if (count === 0) throw new ConflictException(STALE);
        // Names what changed, never the values: no NIC or member details.
        const what = [
          ...changed.filter((key) => key !== 'closedAt'),
          ...(nicChanged ? ['memberNic'] : []),
        ];
        await tx.platformAuditEvent.create({
          data: this.audit(
            'MEMBER_BUSINESS_UPDATED',
            business,
            business.society.districtId,
            principal,
            `Member business changed: ${what.join(', ')}`,
          ),
        });
        return tx.memberBusiness.findUniqueOrThrow({
          where: { id: business.id },
        });
      }),
    );
    return toMemberBusiness(updated);
  }

  /**
   * POST /member-businesses/:id/nic/reveal: the full NIC for 30 seconds, for
   * the same people as a Council member's NIC (anyone who can see the
   * society), and every reveal is recorded.
   */
  async revealNic(id: string, principal: Principal) {
    const business = await this.visibleBusiness(id, principal);
    const nic = decryptNic(
      nicKey(this.config),
      business.memberNicCiphertext,
      nicContext(business.societyId, business.id),
    );
    await executeDatabaseOperation(() =>
      this.prisma.platformAuditEvent.create({
        data: this.audit(
          'MEMBER_BUSINESS_NIC_REVEALED',
          business,
          business.society.districtId,
          principal,
        ),
      }),
    );
    return { nic, hideAfterSeconds: 30 };
  }
}

const STALE =
  'Someone else changed this since you opened it. Reload to see the latest details, then try again';
