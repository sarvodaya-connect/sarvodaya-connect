/**
 * Issue #274 database tests: Member Businesses in the Village Economic
 * Profile, through the HTTP API against a real PostgreSQL with the
 * migrations applied. Kept apart from society businesses; only the assigned
 * Society Officer writes; the member's NIC is encrypted at rest, masked in
 * every response and kept out of the audit log; reveals are recorded. Every
 * record and NIC here is fictional and removed after.
 */
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { AppModule } from '../../src/app.module.js';
import { ApiExceptionFilter } from '../../src/common/api-exception.filter.js';
import { passwordHash } from '../../src/identity/identity.service.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';

const url = process.env.DATABASE_URL;
if (!url || !['localhost', '127.0.0.1', '::1'].includes(new URL(url).hostname))
  throw new Error('Use a disposable local PostgreSQL DATABASE_URL');

const NIC = '199012345678';
const NEW_NIC = '851234567V';

describe('Issue #274 Member Businesses (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const district = randomUUID();
  const elsewhere = randomUUID();
  const society = { mine: randomUUID(), other: randomUUID() };
  const ids = {
    officer: randomUUID(),
    spc: randomUUID(),
    dm: randomUUID(),
    stranger: randomUUID(),
  };
  const tokens = {} as Record<keyof typeof ids, string>;

  const send = (
    method: 'get' | 'post' | 'patch',
    path: string,
    who: keyof typeof ids,
    body?: object,
  ) => {
    const call = request(app.getHttpServer())
      [method](`/api/v1${path}`)
      .set('Authorization', `Bearer ${tokens[who]}`);
    return body ? call.send(body) : call;
  };
  const business = (overrides: object = {}) => ({
    name: `Fictional Lanka Spices ${suffix}`,
    memberName: 'Fictional Kumari Perera',
    memberNic: NIC,
    industry: 'FOOD_PROCESSING',
    products: ['RICE_FLOUR'],
    description: 'Spice packets sold at the weekly fair',
    ...overrides,
  });

  beforeAll(async () => {
    process.env.NIC_ENCRYPTION_KEY = '22'.repeat(32);
    const module = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = module.createNestApplication();
    app.setGlobalPrefix('api/v1');
    app.useGlobalPipes(
      new ValidationPipe({
        whitelist: true,
        forbidNonWhitelisted: true,
        transform: true,
      }),
    );
    app.useGlobalFilters(new ApiExceptionFilter());
    await app.init();
    db = app.get(PrismaService);

    await db.district.createMany({
      data: [
        { id: district, code: `M${suffix}`, nameEn: `Fictional ${suffix}` },
        { id: elsewhere, code: `E${suffix}`, nameEn: `Elsewhere ${suffix}` },
      ],
    });
    await db.society.createMany({
      data: [
        {
          id: society.mine,
          societyCode: `MB1-${suffix}`,
          nameEn: `Fictional Mine ${suffix}`,
          districtId: district,
          status: 'ACTIVE',
        },
        {
          id: society.other,
          societyCode: `MB2-${suffix}`,
          nameEn: `Fictional Other ${suffix}`,
          districtId: elsewhere,
          status: 'ACTIVE',
        },
      ],
    });
    const account = (
      id: string,
      role: string,
      districtId: string,
      societyIds: string[],
    ) => ({
      id,
      username: `p274.${role.toLowerCase()}.${id.slice(0, 6)}`,
      displayName: `Fictional ${role}`,
      phone: '+94000000000',
      role,
      status: 'ACTIVE',
      passwordHash: passwordHash('test-password-123'),
      districtId,
      societyIds,
    });
    await db.platformAccount.createMany({
      data: [
        account(ids.officer, 'SOCIETY_OFFICER', district, [society.mine]),
        account(ids.spc, 'PROGRAMME_COORDINATOR', district, [society.mine]),
        account(ids.dm, 'DISTRICT_MANAGER', district, []),
        account(ids.stranger, 'SOCIETY_OFFICER', elsewhere, [society.other]),
      ],
    });
    for (const key of Object.keys(ids) as (keyof typeof ids)[]) {
      const { username } = await db.platformAccount.findUniqueOrThrow({
        where: { id: ids[key] },
      });
      const login = await request(app.getHttpServer())
        .post('/api/v1/identity/login')
        .send({ username, password: 'test-password-123' })
        .expect(201);
      tokens[key] = login.body.token;
    }
  });

  afterAll(async () => {
    if (db) {
      await db.platformAuditEvent.deleteMany({
        where: { actorId: { in: Object.values(ids) } },
      });
      await db.memberBusiness.deleteMany({
        where: { societyId: { in: Object.values(society) } },
      });
      await db.platformAccount.deleteMany({
        where: { id: { in: Object.values(ids) } },
      });
      await db.society.deleteMany({
        where: { id: { in: Object.values(society) } },
      });
      await db.district.deleteMany({
        where: { id: { in: [district, elsewhere] } },
      });
    }
    await app?.close();
  });

  let created: { id: string; version: number };

  it('starts empty, apart from society businesses', async () => {
    const list = (
      await send(
        'get',
        `/societies/${society.mine}/member-businesses`,
        'officer',
      ).expect(200)
    ).body;
    expect(list).toEqual({ businesses: [], permissions: { canManage: true } });
    // The society's own profile is unchanged by member businesses.
    const profile = (
      await send(
        'get',
        `/societies/${society.mine}/economic-profile`,
        'officer',
      ).expect(200)
    ).body;
    expect(profile.businesses).toEqual([]);
  });

  it('lets the assigned Society Officer add one, with the NIC masked', async () => {
    const response = await send(
      'post',
      `/societies/${society.mine}/member-businesses`,
      'officer',
      business({ memberNic: ' 1990 1234 5678 ' }),
    ).expect(201);
    created = response.body;
    expect(response.body).toMatchObject({
      name: `Fictional Lanka Spices ${suffix}`,
      member: { name: 'Fictional Kumari Perera', nicMasked: '••••5678' },
      industry: 'FOOD_PROCESSING',
      products: ['RICE_FLOUR'],
      status: 'OPERATING',
      version: 1,
    });
    expect(JSON.stringify(response.body)).not.toContain(NIC);

    // Stored encrypted: neither the NIC nor its digits are in the row.
    const row = await db.memberBusiness.findUniqueOrThrow({
      where: { id: created.id },
    });
    expect(row.memberNicCiphertext).not.toContain('1990');
    expect(row.memberNicLastFour).toBe('5678');
  });

  it('checks the details it needs', async () => {
    const add = (body: object) =>
      send(
        'post',
        `/societies/${society.mine}/member-businesses`,
        'officer',
        body,
      );
    await add(business({ memberNic: '12345' })).expect(400);
    await add(business({ memberName: '' })).expect(400);
    await add(business({ industry: 'MINING' })).expect(400);
    const other = await add(business({ industry: 'OTHER' })).expect(400);
    expect(other.body.error.message).toBe(
      'Describe the industry when choosing Other',
    );
    const product = await add(business({ products: ['OTHER'] })).expect(400);
    expect(product.body.error.message).toBe(
      'Describe the product or item when choosing Other',
    );
    await add(business({ products: ['NOT_A_PRODUCT'] })).expect(400);
    await add(business({ products: ['FISH', 'FISH'] })).expect(400);
  });

  it('lets others in scope read but never change; others see nothing', async () => {
    for (const who of ['spc', 'dm'] as const) {
      const list = (
        await send(
          'get',
          `/societies/${society.mine}/member-businesses`,
          who,
        ).expect(200)
      ).body;
      expect(list.permissions.canManage).toBe(false);
      expect(list.businesses.map((b: { id: string }) => b.id)).toEqual([
        created.id,
      ]);
      await send(
        'post',
        `/societies/${society.mine}/member-businesses`,
        who,
        business(),
      ).expect(403);
      await send('patch', `/member-businesses/${created.id}`, who, {
        version: 1,
        name: 'Changed',
      }).expect(403);
    }
    await send(
      'get',
      `/societies/${society.mine}/member-businesses`,
      'stranger',
    ).expect(404);
    await send('get', `/member-businesses/${created.id}`, 'stranger').expect(
      404,
    );
    await send(
      'post',
      `/member-businesses/${created.id}/nic/reveal`,
      'stranger',
    ).expect(404);
  });

  it('changes only what was sent, refuses stale edits and accepts a retry', async () => {
    const edit = (body: object) =>
      send('patch', `/member-businesses/${created.id}`, 'officer', body);
    const first = await edit({
      version: 1,
      industry: 'OTHER',
      otherIndustry: 'Ayurvedic oils',
      products: ['OTHER'],
      otherProduct: 'Herbal balm',
      status: 'CLOSED',
    }).expect(200);
    expect(first.body).toMatchObject({
      industry: 'OTHER',
      otherIndustry: 'Ayurvedic oils',
      otherProduct: 'Herbal balm',
      status: 'CLOSED',
      version: 2,
      member: { nicMasked: '••••5678' },
    });
    expect(first.body.closedAt).not.toBeNull();
    // A retry of the same save changes nothing and is not refused.
    await edit({ version: 1, status: 'CLOSED' }).expect(200);
    // A different change based on the old version is refused.
    await edit({ version: 1, name: 'Older edit' }).expect(409);

    const reopened = await edit({
      version: 2,
      status: 'OPERATING',
      industry: 'FISHERIES',
      products: ['FISH'],
      memberNic: NEW_NIC,
    }).expect(200);
    expect(reopened.body).toMatchObject({
      status: 'OPERATING',
      closedAt: null,
      otherIndustry: null,
      otherProduct: null,
      version: 3,
      member: { nicMasked: '••••567V' },
    });
  });

  it('reveals the full NIC on request and records every reveal', async () => {
    const reveal = await send(
      'post',
      `/member-businesses/${created.id}/nic/reveal`,
      'spc',
    ).expect(200);
    expect(reveal.body).toEqual({ nic: NEW_NIC, hideAfterSeconds: 30 });
    expect(reveal.headers['cache-control']).toBe('no-store');
    const reveals = await db.platformAuditEvent.count({
      where: { action: 'MEMBER_BUSINESS_NIC_REVEALED', targetId: created.id },
    });
    expect(reveals).toBe(1);
  });

  it('keeps every NIC and the member name out of the audit log', async () => {
    const events = await db.platformAuditEvent.findMany({
      where: { targetId: created.id },
      orderBy: { createdAt: 'asc' },
    });
    expect(events.map((event) => event.action)).toEqual([
      'MEMBER_BUSINESS_CREATED',
      'MEMBER_BUSINESS_UPDATED',
      'MEMBER_BUSINESS_UPDATED',
      'MEMBER_BUSINESS_NIC_REVEALED',
    ]);
    const text = JSON.stringify(events);
    for (const value of [NIC, NEW_NIC, '5678', '567V', 'Kumari'])
      expect(text).not.toContain(value);
    expect(events[2]?.detail).toContain('memberNic');
  });

  it('never opens a NIC moved to another record', async () => {
    const second = (
      await send(
        'post',
        `/societies/${society.mine}/member-businesses`,
        'officer',
        business({
          name: `Fictional Second ${suffix}`,
          memberNic: '200011112222',
        }),
      ).expect(201)
    ).body;
    const first = await db.memberBusiness.findUniqueOrThrow({
      where: { id: created.id },
    });
    // Copy the first ciphertext onto the second record: it must not decrypt.
    await db.memberBusiness.update({
      where: { id: second.id },
      data: { memberNicCiphertext: first.memberNicCiphertext },
    });
    const response = await send(
      'post',
      `/member-businesses/${second.id}/nic/reveal`,
      'officer',
    );
    expect(response.status).toBeGreaterThanOrEqual(500);
    expect(JSON.stringify(response.body)).not.toContain(NEW_NIC);
  });
});
