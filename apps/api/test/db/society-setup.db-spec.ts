/**
 * Issue #271 database tests: first-sign-in society setup for Society
 * Officers, through the HTTP API against a real PostgreSQL with the
 * migrations applied. The S number is checked on the server, the captured
 * GPS location and its accuracy are saved with a history entry, and setup is
 * remembered for the account. Every record here is fictional and removed
 * after.
 */
import { INestApplication } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { passwordHash } from '../../src/identity/identity.service.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';
import { createDbTestApp } from './test-app.js';

const url = process.env.DATABASE_URL;
if (!url || !['localhost', '127.0.0.1', '::1'].includes(new URL(url).hostname))
  throw new Error('Use a disposable local PostgreSQL DATABASE_URL');

describe('Issue #271 first-sign-in society setup (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const district = randomUUID();
  const society = { mine: randomUUID(), other: randomUUID() };
  const code = { mine: `SSS-${suffix}`, other: `SSX-${suffix}` };
  const ids = {
    officer: randomUUID(),
    second: randomUUID(),
    spc: randomUUID(),
  };
  const tokens = {} as Record<keyof typeof ids, string>;
  const login = {} as Record<
    keyof typeof ids,
    { user: Record<string, unknown> }
  >;

  const send =
    (method: 'post' | 'patch') =>
    (path: string, who: keyof typeof ids, body: object) =>
      request(app.getHttpServer())
        [method](`/api/v1${path}`)
        .set('Authorization', `Bearer ${tokens[who]}`)
        .send(body);
  const post = send('post');
  const patch = send('patch');
  const me = async (who: keyof typeof ids) =>
    (
      await request(app.getHttpServer())
        .get('/api/v1/identity/me')
        .set('Authorization', `Bearer ${tokens[who]}`)
        .expect(200)
    ).body;

  beforeAll(async () => {
    process.env.NIC_ENCRYPTION_KEY = '22'.repeat(32);
    app = await createDbTestApp();
    db = app.get(PrismaService);

    await db.district.create({
      data: { id: district, code: `D${suffix}`, nameEn: `Fictional ${suffix}` },
    });
    await db.society.createMany({
      data: [
        {
          id: society.mine,
          societyCode: code.mine,
          nameEn: `Fictional Pahala Ela Shramadana Society ${suffix}`,
          districtId: district,
          status: 'ACTIVE',
        },
        {
          id: society.other,
          societyCode: code.other,
          nameEn: `Fictional Other Society ${suffix}`,
          districtId: district,
          status: 'ACTIVE',
        },
      ],
    });
    const account = (id: string, role: string, societyIds: string[]) => ({
      id,
      username: `p271.${role.toLowerCase()}.${id.slice(0, 6)}`,
      displayName: `Fictional ${role}`,
      phone: '+94000000000',
      role,
      status: 'ACTIVE',
      passwordHash: passwordHash('test-password-123'),
      districtId: district,
      societyIds,
    });
    await db.platformAccount.createMany({
      data: [
        account(ids.officer, 'SOCIETY_OFFICER', [society.mine]),
        account(ids.second, 'SOCIETY_OFFICER', [society.other]),
        account(ids.spc, 'PROGRAMME_COORDINATOR', [society.mine]),
      ],
    });
    for (const key of Object.keys(ids) as (keyof typeof ids)[]) {
      const { username } = await db.platformAccount.findUniqueOrThrow({
        where: { id: ids[key] },
      });
      const response = await request(app.getHttpServer())
        .post('/api/v1/identity/login')
        .send({ username, password: 'test-password-123' })
        .expect(201);
      tokens[key] = response.body.token;
      login[key] = response.body;
    }
  });

  afterAll(async () => {
    if (db) {
      await db.platformAuditEvent.deleteMany({
        where: { actorId: { in: Object.values(ids) } },
      });
      await db.platformAccount.deleteMany({
        where: { id: { in: Object.values(ids) } },
      });
      await db.society.deleteMany({
        where: { id: { in: Object.values(society) } },
      });
      await db.district.deleteMany({ where: { id: district } });
    }
    await app?.close();
  });

  it('tells a new Society Officer that setup is still to do, and nobody else', async () => {
    expect(login.officer.user.societySetupCompletedAt).toBeNull();
    expect((await me('officer')).societySetupCompletedAt).toBeNull();
    expect(login.spc.user).not.toHaveProperty('societySetupCompletedAt');
  });

  it('checks the S number on the server, forgiving case and spaces', async () => {
    const verify = (body: object, who: keyof typeof ids = 'officer') =>
      post(`/societies/${society.mine}/first-login/verify`, who, body);
    await verify({ societyCode: code.mine }).expect(200, { matches: true });
    await verify({ societyCode: ` ${code.mine.toLowerCase()} ` }).expect(200);
    const mismatch = await verify({ societyCode: code.other }).expect(400);
    expect(mismatch.body.error.message).toMatch(/does not match your society/);
    // The other society's number is never confirmed or revealed.
    expect(JSON.stringify(mismatch.body)).not.toContain(code.mine);
    await verify({ societyCode: '' }).expect(400);
  });

  it('only lets the assigned Society Officer set a society up', async () => {
    await post(`/societies/${society.mine}/first-login/verify`, 'second', {
      societyCode: code.mine,
    }).expect(403);
    await post(`/societies/${society.mine}/first-login/verify`, 'spc', {
      societyCode: code.mine,
    }).expect(403);
    await post(`/societies/${society.mine}/first-login/complete`, 'spc', {
      societyCode: code.mine,
    }).expect(403);
  });

  it('refuses a wrong S number or a bad location without saving anything', async () => {
    const complete = (body: object) =>
      post(`/societies/${society.mine}/first-login/complete`, 'officer', body);
    await complete({
      societyCode: code.other,
      location: { latitude: 7.4, longitude: 80.3, accuracyMeters: 9 },
    }).expect(400);
    await complete({
      societyCode: code.mine,
      location: { latitude: 95, longitude: 80.3, accuracyMeters: 9 },
    }).expect(400);
    await complete({
      societyCode: code.mine,
      location: { latitude: 7.4, longitude: 80.3, accuracyMeters: 25_000 },
    }).expect(400);
    await complete({
      societyCode: code.mine,
      location: { latitude: '7.4', longitude: '80.3', accuracyMeters: 9 },
    }).expect(400);
    await complete({ societyCode: code.mine, location: [] }).expect(400);
    const row = await db.society.findUniqueOrThrow({
      where: { id: society.mine },
    });
    expect([row.latitude, row.locationAccuracyMeters]).toEqual([null, null]);
    expect((await me('officer')).societySetupCompletedAt).toBeNull();
  });

  it('saves the GPS location with its accuracy, records it, and remembers setup', async () => {
    const done = await post(
      `/societies/${society.mine}/first-login/complete`,
      'officer',
      {
        societyCode: code.mine,
        location: {
          latitude: 7.48712,
          longitude: 80.36541,
          accuracyMeters: 12.4,
        },
      },
    ).expect(200);
    const completedAt = done.body.societySetupCompletedAt as string;
    expect(Date.parse(completedAt)).not.toBeNaN();
    expect((await me('officer')).societySetupCompletedAt).toBe(completedAt);

    const record = (
      await request(app.getHttpServer())
        .get(`/api/v1/societies/${society.mine}`)
        .set('Authorization', `Bearer ${tokens.officer}`)
        .expect(200)
    ).body;
    expect(record.location).toMatchObject({
      latitude: 7.48712,
      longitude: 80.36541,
      accuracyMeters: 12.4,
    });
    expect(Date.parse(record.location.capturedAt)).not.toBeNaN();

    const history = await db.platformAuditEvent.findMany({
      where: { societyId: society.mine, actorId: ids.officer },
    });
    expect(history.map((event) => event.detail)).toEqual([
      "Location set from the Society Officer's phone at first sign-in, accurate to about 12 m",
    ]);

    // Finishing again (a retry) keeps the first time.
    const again = await post(
      `/societies/${society.mine}/first-login/complete`,
      'officer',
      { societyCode: code.mine },
    ).expect(200);
    expect(again.body.societySetupCompletedAt).toBe(completedAt);
  });

  it('keeps the GPS accuracy for other edits and drops it when the location is moved by hand', async () => {
    const location = async () =>
      (
        await request(app.getHttpServer())
          .get(`/api/v1/societies/${society.mine}`)
          .set('Authorization', `Bearer ${tokens.officer}`)
          .expect(200)
      ).body.location;
    const profile = `/societies/${society.mine}/profile`;
    await patch(profile, 'officer', { village: 'Fictional Ela' }).expect(200);
    expect(await location()).toMatchObject({ accuracyMeters: 12.4 });
    await patch(profile, 'officer', { latitude: 7.5, longitude: 80.4 }).expect(
      200,
    );
    const moved = await location();
    expect(moved).toMatchObject({ latitude: 7.5, longitude: 80.4 });
    expect(moved).not.toHaveProperty('accuracyMeters');
    expect(moved).not.toHaveProperty('capturedAt');
  });

  it('can finish without a location when the phone could not give one', async () => {
    // Two taps at once still agree on a single completion time.
    const finish = () =>
      post(`/societies/${society.other}/first-login/complete`, 'second', {
        societyCode: code.other,
      }).expect(200);
    const [first, second] = await Promise.all([finish(), finish()]);
    const completedAt = first.body.societySetupCompletedAt;
    expect(second.body.societySetupCompletedAt).toBe(completedAt);
    expect((await me('second')).societySetupCompletedAt).toBe(completedAt);
    const row = await db.society.findUniqueOrThrow({
      where: { id: society.other },
    });
    expect([row.latitude, row.longitude, row.locationAccuracyMeters]).toEqual([
      null,
      null,
      null,
    ]);
  });
});
