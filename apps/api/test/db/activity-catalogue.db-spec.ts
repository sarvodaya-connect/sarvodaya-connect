/**
 * Issue #275 database tests: the standard activity catalogue, Other, SPC
 * add-only approval and count-once reporting. Every society and person here
 * is fictional.
 */
import { ConflictException, type INestApplication } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { ActivitiesRepository } from '../../src/activities/activities.repository.js';
import { passwordHash } from '../../src/identity/identity.service.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';
import { createDbTestApp, signInAll } from './test-app.js';

const url = process.env.DATABASE_URL;
if (!url || !['localhost', '127.0.0.1', '::1'].includes(new URL(url).hostname))
  throw new Error('Use a disposable local PostgreSQL DATABASE_URL');

describe('Issue #275: activity catalogue (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  let tokens: Record<keyof typeof ids, string>;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const district = randomUUID();
  const society = randomUUID();
  const elsewhere = randomUUID();
  const ids = {
    hq: randomUUID(),
    officer: randomUUID(),
    spc: randomUUID(),
    otherSpc: randomUUID(),
  };
  // April of the financial year that began in 2026: ended, so it counts as completed.
  const plan = { year: 2026, month: 4, allocatedCost: 1000 };
  const api = (
    method: 'get' | 'post' | 'put',
    path: string,
    token: string,
    body?: object,
  ) => {
    const req = request(app.getHttpServer())
      [method](`/api/v1${path}`)
      .set('Authorization', `Bearer ${token}`);
    return body ? req.send(body) : req;
  };
  const send = (body: object) =>
    api('post', `/societies/${society}/activities`, tokens.officer, {
      ...plan,
      ...body,
    });

  beforeAll(async () => {
    process.env.NIC_ENCRYPTION_KEY = '55'.repeat(32);
    app = await createDbTestApp();
    db = app.get(PrismaService);
    await db.district.create({
      data: { id: district, code: `C${suffix}`, nameEn: `Catalogue ${suffix}` },
    });
    await db.society.createMany({
      data: [society, elsewhere].map((id, index) => ({
        id,
        societyCode: `CT${index}-${suffix}`,
        nameEn: `Fictional Catalogue Society ${index}`,
        districtId: district,
        status: 'ACTIVE' as const,
      })),
    });
    const people: [keyof typeof ids, string, string[]][] = [
      ['hq', 'HQ_ADMIN', []],
      ['officer', 'SOCIETY_OFFICER', [society]],
      ['spc', 'PROGRAMME_COORDINATOR', [society]],
      ['otherSpc', 'PROGRAMME_COORDINATOR', [elsewhere]],
    ];
    await db.platformAccount.createMany({
      data: people.map(([key, role, societyIds]) => ({
        id: ids[key],
        username: `cat.${key.toLowerCase()}.${ids[key].slice(0, 6)}`,
        displayName: `Fictional ${key} ${suffix}`,
        phone: '+94000000000',
        role,
        status: 'ACTIVE',
        passwordHash: passwordHash('test-password-123'),
        districtId: role === 'HQ_ADMIN' ? null : district,
        societyIds,
      })),
    });
    tokens = await signInAll(app, ids);
  });

  afterAll(async () => {
    if (db) {
      const all = Object.values(ids);
      await db.platformAuditEvent.deleteMany({
        where: { OR: [{ actorId: { in: all } }, { societyId: society }] },
      });
      await db.notification.deleteMany({
        where: { recipientUserId: { in: all } },
      });
      await db.workPlanActivity.deleteMany({
        where: { societyId: { in: [society, elsewhere] } },
      });
      await db.accountSession.deleteMany({ where: { accountId: { in: all } } });
      await db.platformAccount.deleteMany({ where: { id: { in: all } } });
      await db.society.deleteMany({
        where: { id: { in: [society, elsewhere] } },
      });
      await db.district.deleteMany({ where: { id: district } });
    }
    await app?.close();
  });

  let catalogueId: string;
  let otherId: string;
  let legacyId: string;
  async function getVersion(id: string) {
    const result = await api('get', `/activities/${id}`, tokens.spc).expect(
      200,
    );
    expect(result.body.version).toEqual(expect.any(String));
    return result.body.version as string;
  }

  it('saves a catalogue activity with its title and applied classification, without a description', async () => {
    const res = await send({ catalogueRef: '10.1' }).expect(201);
    catalogueId = res.body.id;
    expect(res.body).toMatchObject({
      catalogueRef: '10.1',
      programmeArea: 10,
      name: 'Organising Tree-Planting And Reforestation Campaigns',
      description: '',
      dimension: 'SOCIAL',
      status: 'WAITING_FOR_SPC',
      applied: {
        dimension: 'SOCIAL',
        categories: ['ENVIRONMENT'],
        sdgs: [15, 13],
      },
      sdgs: [],
    });
    expect(res.body).not.toHaveProperty('sector');
  });

  it('validates Other on the server and refuses an unknown reference', async () => {
    await send({ catalogueRef: '99.9' }).expect(400);
    await send({
      catalogueRef: 'OTHER',
      name: 'Fictional pond survey',
      description: 'Too short',
    }).expect(400);
    await send({
      catalogueRef: 'OTHER',
      description: 'Fictional survey of the village pond.',
    }).expect(400);
    const res = await send({
      catalogueRef: 'OTHER',
      name: 'Fictional pond survey',
      description: 'Fictional survey of the village pond.',
    }).expect(201);
    otherId = res.body.id;
    expect(res.body).toMatchObject({ catalogueRef: 'OTHER', applied: null });
    expect(res.body).not.toHaveProperty('programmeArea');
  });

  it('still accepts the request installed clients send', async () => {
    const res = await send({
      name: 'Fictional youth camp',
      description: 'Fictional camp for the youth group.',
      sector: 'Child wellbeing',
      dimension: 'SOCIAL',
    }).expect(201);
    legacyId = res.body.id;
    expect(res.body).toMatchObject({ sector: 'Child wellbeing' });
    expect(res.body).not.toHaveProperty('catalogueRef');
  });

  it('shows the applied classification in the SPC queue', async () => {
    const res = await api('get', '/activity-reviews', tokens.spc).expect(200);
    expect(
      res.body.waiting.find((a: { id: string }) => a.id === catalogueId),
    ).toMatchObject({ catalogueRef: '10.1', applied: { sdgs: [15, 13] } });
  });

  it('only the assigned SPC approves', async () => {
    await api('post', `/activities/${catalogueId}/approve`, tokens.otherSpc, {
      sdgs: [4],
    }).expect(404);
    await api('post', `/activities/${catalogueId}/approve`, tokens.officer, {
      sdgs: [4],
    }).expect(403);
  });

  it('keeps the applied classification fixed: a different dimension is refused, additions are kept', async () => {
    const reviewedVersion = await getVersion(catalogueId);
    await api('post', `/activities/${catalogueId}/approve`, tokens.spc, {
      reviewedVersion,
      dimensions: ['ECONOMIC'],
    }).expect(400);
    const res = await api(
      'post',
      `/activities/${catalogueId}/approve`,
      tokens.spc,
      { reviewedVersion, categories: ['COMMUNITY_EDUCATION'], sdgs: [4, 15] },
    ).expect(200);
    expect(res.body).toMatchObject({
      status: 'APPROVED',
      dimension: 'SOCIAL',
      classification: {
        dimensions: ['SOCIAL'],
        categories: ['COMMUNITY_EDUCATION', 'ENVIRONMENT'],
      },
      sdgs: [4, 13, 15],
      applied: { categories: ['ENVIRONMENT'], sdgs: [15, 13] },
    });
  });

  it('Other needs the SPC to choose one dimension and at least one sector and SDG', async () => {
    const reviewedVersion = await getVersion(otherId);
    await api('post', `/activities/${otherId}/approve`, tokens.spc, {
      reviewedVersion,
      sdgs: [6],
    }).expect(400);
    const res = await api(
      'post',
      `/activities/${otherId}/approve`,
      tokens.spc,
      {
        reviewedVersion,
        dimensions: ['SOCIAL'],
        categories: ['ENVIRONMENT', 'HEALTH_AND_NUTRITION'],
        sdgs: [6],
      },
    ).expect(200);
    expect(res.body).toMatchObject({
      dimension: 'SOCIAL',
      classification: {
        dimensions: ['SOCIAL'],
        categories: ['HEALTH_AND_NUTRITION', 'ENVIRONMENT'],
      },
      sdgs: [6],
    });
  });

  it('an older activity is approved with the earlier SDG-only request', async () => {
    await api('post', `/activities/${legacyId}/approve`, tokens.spc, {
      sdgs: [4],
    }).expect(200);
  });

  it('accepts an installed client’s SDG-only approval of a catalogue activity, as additions', async () => {
    const res = await send({ catalogueRef: '10.3' }).expect(201);
    const approved = await api(
      'post',
      `/activities/${res.body.id}/approve`,
      tokens.spc,
      { sdgs: [11, 3] },
    ).expect(200);
    // 10.3 applies SDG 12 and 11; SDG 3 is added.
    expect(approved.body).toMatchObject({
      status: 'APPROVED',
      sdgs: [3, 11, 12],
    });
    expect(approved.body.classification.categories).toEqual([
      'HEALTH_AND_NUTRITION',
      'ENVIRONMENT',
    ]);
  });

  it('refuses an approval worked out from a version the officer has since changed', async () => {
    const res = await send({ catalogueRef: '2.1' }).expect(201);
    const reviewedVersion = await getVersion(res.body.id);
    // The officer changes it to another activity while the SPC reviews.
    await api(
      'put',
      `/societies/${society}/activities/${res.body.id}`,
      tokens.officer,
      {
        ...plan,
        catalogueRef: '2.2',
      },
    ).expect(200);
    // The version presented by the API must make the same assertion end to end.
    await api('post', `/activities/${res.body.id}/approve`, tokens.spc, {
      reviewedVersion,
    }).expect(409);
    const current = await api(
      'get',
      `/activities/${res.body.id}`,
      tokens.spc,
    ).expect(200);
    expect(current.body).toMatchObject({
      status: 'WAITING_FOR_SPC',
      catalogueRef: '2.2',
    });
    const repository = app.get(ActivitiesRepository);
    await expect(
      repository.approve(
        res.body.id,
        { id: society, districtId: district, name: 'Fictional' },
        {
          dimension: 'SOCIAL',
          dimensions: ['SOCIAL'],
          categories: ['HEALTH_AND_NUTRITION'],
          sdgs: [3],
        },
        new Date(reviewedVersion),
        {
          id: ids.spc,
          displayName: 'Fictional SPC',
          roles: ['PROGRAMME_COORDINATOR'],
        } as never,
      ),
    ).rejects.toBeInstanceOf(ConflictException);
    // Approving the current version works and keeps 2.2's mapping.
    const approved = await api(
      'post',
      `/activities/${res.body.id}/approve`,
      tokens.spc,
      { reviewedVersion: current.body.version },
    ).expect(200);
    expect(approved.body).toMatchObject({ catalogueRef: '2.2', sdgs: [3] });
    expect(approved.body.classification.categories).toEqual([
      'COMMUNITY_EDUCATION',
      'HEALTH_AND_NUTRITION',
    ]);
  });

  it('reports each approved activity once overall and once under every dimension, sector and SDG', async () => {
    const res = await api('get', '/programmes?year=2026', tokens.spc).expect(
      200,
    );
    // 10.1 (+ additions), Other, the older activity, 10.3 and 2.2.
    expect(res.body.planned).toBe(5);
    expect(res.body.completed).toBe(5);
    const sector = (name: string) =>
      res.body.sectors.find((s: { sector: string }) => s.sector === name)
        ?.planned ?? 0;
    expect(sector('Environment')).toBe(3);
    expect(sector('Community education')).toBe(2);
    expect(sector('Health and nutrition')).toBe(3);
    expect(sector('Child wellbeing')).toBe(1);
    const sdg = (n: number) =>
      res.body.sdgs.find((s: { sdg: number }) => s.sdg === n)?.completed ?? 0;
    expect([sdg(4), sdg(13), sdg(15), sdg(6), sdg(3), sdg(12)]).toEqual([
      2, 1, 1, 1, 2, 1,
    ]);
    const social = res.body.byDimension.find(
      (d: { dimension: string }) => d.dimension === 'SOCIAL',
    );
    expect(social.planned).toBe(5);
    const recent = res.body.recent.find(
      (a: { id: string }) => a.id === catalogueId,
    );
    expect(recent).toMatchObject({
      catalogueRef: '10.1',
      sector: 'Community education, Environment',
    });
  });
});
