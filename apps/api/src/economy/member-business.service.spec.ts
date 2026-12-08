import { ForbiddenException } from '@nestjs/common';
import { describe, expect, it, vi } from 'vitest';

import type { Principal } from '../auth/principal.js';
import {
  MemberBusinessService,
  toMemberBusiness,
} from './member-business.service.js';

/** Issue #274. Every person and value here is fictional. */
const SOCIETY = '11111111-1111-4111-8111-111111111111';

const row = {
  id: '22222222-2222-4222-8222-222222222222',
  societyId: SOCIETY,
  name: 'Fictional Spices',
  memberName: 'Fictional Member',
  memberNicCiphertext: 'not-opened-here',
  memberNicLastFour: '5678',
  industry: 'FOOD_PROCESSING',
  otherIndustry: null,
  products: ['RICE_FLOUR'],
  otherProduct: null,
  description: null,
  status: 'OPERATING' as const,
  closedAt: null,
  version: 1,
  createdById: 'officer',
  createdByName: 'Fictional Officer',
  createdByRole: 'SOCIETY_OFFICER',
  updatedByName: null,
  updatedByRole: null,
  createdAt: new Date('2026-12-01T00:00:00Z'),
  updatedAt: new Date('2026-12-01T00:00:00Z'),
};

function service() {
  const prisma = {
    memberBusiness: {
      findUnique: vi.fn().mockResolvedValue({
        ...row,
        society: { id: SOCIETY, districtId: 'd1' },
      }),
      updateMany: vi.fn(),
    },
    society: {
      findUnique: vi.fn().mockResolvedValue({ id: SOCIETY, districtId: 'd1' }),
    },
  };
  return {
    prisma,
    service: new MemberBusinessService(prisma as never, {} as never),
  };
}

const spc: Principal = {
  id: 'spc',
  displayName: 'Fictional SPC',
  roles: ['PROGRAMME_COORDINATOR'],
  districtIds: [],
  societyIds: [SOCIETY],
};

describe('Member businesses (issue #274)', () => {
  it('lets someone who can see the society read, but never change it', async () => {
    const { prisma, service: members } = service();
    await expect(members.detail(row.id, spc)).resolves.toMatchObject({
      member: { nicMasked: '••••5678' },
    });
    await expect(
      members.update(row.id, { version: 1, name: 'Changed' }, spc),
    ).rejects.toBeInstanceOf(ForbiddenException);
    await expect(
      members.create(SOCIETY, { name: 'X' } as never, spc),
    ).rejects.toBeInstanceOf(ForbiddenException);
    expect(prisma.memberBusiness.updateMany).not.toHaveBeenCalled();
  });

  it('never puts the encrypted NIC in a response', () => {
    const shown = JSON.stringify(toMemberBusiness(row));
    expect(shown).not.toContain('not-opened-here');
    expect(shown).not.toContain('memberNic');
  });
});
