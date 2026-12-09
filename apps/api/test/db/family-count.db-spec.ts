/**
 * Database tests for the society family total: one figure the Society
 * Officer enters, kept apart from the member counts. Not entered (null) stays
 * distinct from 0, a database check refuses negatives, and existing records
 * load unchanged. Every record is fictional and removed afterwards.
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

describe('society family total (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const districtId = randomUUID();
  const farDistrictId = randomUUID();
  /** Total only (an older record) until the officer enters the figures. */
  const a01 = randomUUID();
  const far = randomUUID();
  const societies = [a01, far];
  const ids = { dm: randomUUID(), so: randomUUID(), farSo: randomUUID() };
  const tokens: Record<keyof typeof ids, string> = {} as never;
  const api = (method: 'get' | 'patch', path: string, who: keyof typeof ids) =>
    request(app.getHttpServer())
      [method](`/api/v1${path}`)
      .set('Authorization', `Bearer ${tokens[who]}`);
  const save = (body: object, who: keyof typeof ids = 'so') =>
    api('patch', `/societies/${a01}/profile`, who).send(body);
  const reopen = async () =>
    (await api('get', `/societies/${a01}`, 'so').expect(200)).body;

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
        { id: districtId, code: `H${suffix}`, nameEn: `Families ${suffix}` },
        { id: farDistrictId, code: `J${suffix}`, nameEn: `Far families ${suffix}` },
      ],
    });
    await db.society.createMany({
      data: [
        {
          id: a01,
          societyCode: `A01-${suffix}`,
          nameEn: 'Fictional Test Society A01',
          districtId,
          addressLine: '1 Fictional Lane',
          status: 'ACTIVE',
          memberCount: 42,
          femaleMembers: 25,
          maleMembers: 17,
          under18Members: 10,
        },
        {
          id: far,
          societyCode: `F04-${suffix}`,
          nameEn: 'Fictional Far Society',
          districtId: farDistrictId,
          addressLine: '2 Fictional Lane',
          status: 'ACTIVE',
        },
      ],
    });
    const account = (
      id: string,
      role: string,
      opts: { districtId: string; societyIds?: string[] },
    ) => ({
      id,
      username: `fam.${role.toLowerCase()}.${id.slice(0, 6)}`,
      displayName: `Fictional ${role} ${id.slice(0, 4)}`,
      phone: '+94000000000',
      role,
      status: 'ACTIVE',
      passwordHash: passwordHash('test-password-123'),
      districtId: opts.districtId,
      societyIds: opts.societyIds ?? [],
    });
    await db.platformAccount.createMany({
      data: [
        account(ids.dm, 'DISTRICT_MANAGER', { districtId }),
        account(ids.so, 'SOCIETY_OFFICER', { districtId, societyIds: [a01] }),
        account(ids.farSo, 'SOCIETY_OFFICER', {
          districtId: farDistrictId,
          societyIds: [far],
        }),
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
        where: {
          OR: [
            { societyId: { in: societies } },
            { actorId: { in: Object.values(ids) } },
          ],
        },
      });
      await db.platformAccount.deleteMany({
        where: { id: { in: Object.values(ids) } },
      });
      await db.society.deleteMany({ where: { id: { in: societies } } });
      await db.district.deleteMany({
        where: { id: { in: [districtId, farDistrictId] } },
      });
    }
    await app?.close();
  });

  it('loads an existing society with the family total not entered', async () => {
    expect(await reopen()).toMatchObject({
      familyCount: null,
      memberCount: 42,
      femaleMembers: 25,
      maleMembers: 17,
      under18Members: 10,
    });
  });

  it('refuses a negative total in the database', async () => {
    await expect(
      db.society.update({ where: { id: a01 }, data: { familyCount: -1 } }),
    ).rejects.toThrow();
    expect((await reopen()).familyCount).toBeNull();
  });

  it('saves 0 as an entered total, distinct from not entered', async () => {
    await save({ familyCount: 0 }).expect(200);
    const record = await reopen();
    expect(record.familyCount).toBe(0);
    // The member figures and their time are untouched.
    expect(record).toMatchObject({
      memberCount: 42,
      under18Members: 10,
      membershipUpdatedAt: null,
    });
  });

  it('saves and reloads a changed total', async () => {
    await save({ familyCount: 37 }).expect(200);
    expect((await reopen()).familyCount).toBe(37);
  });

  it('refuses invalid totals and keeps the saved one', async () => {
    for (const body of [
      { familyCount: -1 },
      { familyCount: 1.5 },
      { familyCount: '12' },
      { familyCount: 2_000_000 },
      { familyCount: null },
    ]) {
      await save(body).expect(400);
    }
    expect((await reopen()).familyCount).toBe(37);
  });

  it('lets no one outside the society change it', async () => {
    await save({ familyCount: 1 }, 'farSo').expect(403);
    expect((await reopen()).familyCount).toBe(37);
  });
});
