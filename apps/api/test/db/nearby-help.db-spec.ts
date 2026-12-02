/**
 * Issue #276 database tests (V6 M44n, M44h): Society Officers see active
 * incidents in their own district and offer help without waiting for HQ.
 * The client chose "same district" as nearby, the affected society's contact
 * as the shared number, and offers that count straight away. Covers the
 * nearby, out-of-area, no-location, closed-incident and no-HQ-request paths.
 * Every record is fictional.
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

describe('Issue #276: nearby incidents and offers of help (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const district = randomUUID();
  const otherDistrict = randomUUID();
  const affected = randomUUID();
  const helper = randomUUID();
  const faraway = randomUUID();
  const ids = {
    hq: randomUUID(),
    dm: randomUUID(),
    officer: randomUUID(),
    farOfficer: randomUUID(),
    unassigned: randomUUID(),
    spc: randomUUID(),
  };
  const tokens: Record<keyof typeof ids, string> = {} as never;
  const incident = {
    nearby: randomUUID(),
    noLocation: randomUUID(),
    noRequest: randomUUID(),
    closed: randomUUID(),
    outOfArea: randomUUID(),
  };
  const request1 = randomUUID();
  const api = (
    method: 'get' | 'post',
    path: string,
    token: string,
    body?: object,
  ) => {
    const req = request(app.getHttpServer())
      [method](`/api/v1/emergencies${path}`)
      .set('Authorization', `Bearer ${token}`);
    return body ? req.send(body) : req;
  };

  beforeAll(async () => {
    process.env.NIC_ENCRYPTION_KEY = '44'.repeat(32);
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
        { id: district, code: `N${suffix}`, nameEn: `Nearby ${suffix}` },
        { id: otherDistrict, code: `O${suffix}`, nameEn: `Other ${suffix}` },
      ],
    });
    const society = (id: string, code: string, name: string, d: string) => ({
      id,
      societyCode: `${code}-${suffix}`,
      nameEn: name,
      districtId: d,
      status: 'ACTIVE' as const,
    });
    await db.society.createMany({
      data: [
        society(affected, 'NA', 'Fictional Affected Society', district),
        society(helper, 'NH', 'Fictional Helper Society', district),
        society(faraway, 'NF', 'Fictional Faraway Society', otherDistrict),
      ],
    });
    await db.societyContact.createMany({
      data: [
        {
          societyId: affected,
          fullName: 'Fictional Secretary',
          position: 'Secretary',
          phone: '+94 77 000 0001',
          email: 'never-shared@example.invalid',
        },
        {
          societyId: affected,
          fullName: 'Fictional President',
          position: 'President',
          phone: '+94 77 000 0002',
          email: 'never-shared@example.invalid',
          isPrimary: true,
        },
      ],
    });
    const account = (
      id: string,
      role: string,
      opts: { districtId?: string; societyIds?: string[] } = {},
    ) => ({
      id,
      username: `near.${role.toLowerCase()}.${id.slice(0, 6)}`,
      displayName: `Fictional ${role} ${id.slice(0, 4)}`,
      phone: '+94000000000',
      role,
      status: 'ACTIVE',
      passwordHash: passwordHash('test-password-123'),
      districtId: opts.districtId ?? null,
      societyIds: opts.societyIds ?? [],
    });
    await db.platformAccount.createMany({
      data: [
        account(ids.hq, 'HQ_ADMIN'),
        account(ids.dm, 'DISTRICT_MANAGER', { districtId: district }),
        account(ids.officer, 'SOCIETY_OFFICER', {
          districtId: district,
          societyIds: [helper],
        }),
        account(ids.farOfficer, 'SOCIETY_OFFICER', {
          districtId: otherDistrict,
          societyIds: [faraway],
        }),
        account(ids.unassigned, 'SOCIETY_OFFICER', { districtId: district }),
        account(ids.spc, 'PROGRAMME_COORDINATOR', {
          districtId: district,
          societyIds: [helper],
        }),
      ],
    });
    const base = (
      id: string,
      title: string,
      extra: { districtId?: string; latitude?: number | null } = {},
    ) => ({
      id,
      districtId: extra.districtId ?? district,
      areaDistrictIds: [extra.districtId ?? district],
      reportingSocietyId: extra.districtId ? faraway : affected,
      title: `${title} ${suffix}`,
      type: 'FLOOD' as const,
      description: 'Fictional flood.',
      location: 'Fictional canal road',
      latitude: extra.latitude === undefined ? 7.5 : extra.latitude,
      longitude: extra.latitude === null ? null : 80.3,
      createdById: ids.hq,
    });
    await db.emergencyIncident.createMany({
      data: [
        base(incident.nearby, 'Nearby flood'),
        base(incident.noLocation, 'Unpinned flood', { latitude: null }),
        base(incident.noRequest, 'Quiet flood'),
        {
          ...base(incident.closed, 'Closed flood'),
          status: 'CLOSED',
          closedAt: new Date(),
        },
        base(incident.outOfArea, 'Faraway flood', {
          districtId: otherDistrict,
        }),
      ],
    });
    await db.emergencyResponseAction.create({
      data: {
        id: request1,
        incidentId: incident.nearby,
        societyId: affected,
        clientMutationId: randomUUID(),
        need: 'DRINKING_WATER',
        title: 'Drinking water for 40 families',
        quantity: 200,
        unit: 'litres',
        createdById: ids.hq,
        createdByName: 'Fictional HQ',
      },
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
      const incidents = Object.values(incident);
      await db.platformAuditEvent.deleteMany({
        where: {
          OR: [
            { targetId: { in: incidents } },
            { actorId: { in: Object.values(ids) } },
          ],
        },
      });
      await db.notification.deleteMany({
        where: { recipientUserId: { in: Object.values(ids) } },
      });
      await db.emergencyIncident.deleteMany({
        where: { id: { in: incidents } },
      });
      await db.accountSession.deleteMany({
        where: { accountId: { in: Object.values(ids) } },
      });
      await db.platformAccount.deleteMany({
        where: { id: { in: Object.values(ids) } },
      });
      await db.society.deleteMany({
        where: { id: { in: [affected, helper, faraway] } },
      });
      await db.district.deleteMany({
        where: { id: { in: [district, otherDistrict] } },
      });
    }
    await app?.close();
  });

  it('M44n: lists only active incidents in the officer’s district', async () => {
    const res = await api('get', '/nearby', tokens.officer).expect(200);
    expect(res.body.rule).toBe('SAME_DISTRICT');
    expect(res.body.society.id).toBe(helper);
    const listed = res.body.data.map(
      (row: { incident: { id: string } }) => row.incident.id,
    );
    expect(listed.sort()).toEqual(
      [incident.nearby, incident.noLocation, incident.noRequest].sort(),
    );
    const nearby = res.body.data.find(
      (row: { incident: { id: string } }) =>
        row.incident.id === incident.nearby,
    );
    expect(nearby).toMatchObject({
      hasCoordinates: true,
      concernsYourSociety: false,
      requestedItems: 1,
      yourOffers: 0,
    });
    const unpinned = res.body.data.find(
      (row: { incident: { id: string } }) =>
        row.incident.id === incident.noLocation,
    );
    expect(unpinned).toMatchObject({
      hasCoordinates: false,
      location: 'Fictional canal road',
    });
  });

  it('M44n: an officer in another district sees nothing here, and no society means a clear refusal', async () => {
    const far = await api('get', '/nearby', tokens.farOfficer).expect(200);
    expect(
      far.body.data.map((row: { incident: { id: string } }) => row.incident.id),
    ).toEqual([incident.outOfArea]);
    const none = await api('get', '/nearby', tokens.unassigned).expect(404);
    expect(none.body.message ?? JSON.stringify(none.body)).toMatch(
      /not assigned to a society/,
    );
  });

  it('M44n: only Society Officers use the nearby view', async () => {
    await api('get', '/nearby', tokens.spc).expect(403);
    await api('get', '/nearby', tokens.hq).expect(403);
    await api('get', `/incidents/${incident.nearby}/help`, tokens.dm).expect(
      403,
    );
  });

  it('M44h: shows HQ’s requests and the affected society’s phone, without its email', async () => {
    const res = await api(
      'get',
      `/incidents/${incident.nearby}/help`,
      tokens.officer,
    ).expect(200);
    expect(res.body.canOffer).toBe(true);
    expect(res.body.requested).toEqual([
      expect.objectContaining({
        id: request1,
        need: 'DRINKING_WATER',
        quantity: 200,
        unit: 'litres',
        assignedToYourSociety: false,
      }),
    ]);
    expect(res.body.contact).toEqual({
      society: expect.objectContaining({ id: affected }),
      name: 'Fictional President',
      position: 'President',
      phone: '+94 77 000 0002',
    });
    expect(JSON.stringify(res.body)).not.toContain('never-shared');
  });

  it('out of area: another district’s incident is not found for help or offers', async () => {
    await api(
      'get',
      `/incidents/${incident.outOfArea}/help`,
      tokens.officer,
    ).expect(404);
    await api(
      'post',
      `/incidents/${incident.outOfArea}/offers`,
      tokens.officer,
      {
        clientMutationId: randomUUID(),
        need: 'VOLUNTEERS',
      },
    ).expect(404);
    const count = await db.emergencyHelpOffer.count({
      where: { incidentId: incident.outOfArea },
    });
    expect(count).toBe(0);
  });

  it('answers an HQ request: the offer counts at once and a retry is not counted twice', async () => {
    const body = {
      clientMutationId: randomUUID(),
      requestId: request1,
      quantity: 80,
      note: 'Fictional: two water tanks by tractor.',
    };
    const first = await api(
      'post',
      `/incidents/${incident.nearby}/offers`,
      tokens.officer,
      body,
    ).expect(201);
    expect(first.body).toMatchObject({
      need: 'DRINKING_WATER',
      quantity: 80,
      unit: 'litres',
      requestId: request1,
      requestTitle: 'Drinking water for 40 families',
      society: expect.objectContaining({ id: helper }),
      replayed: false,
    });
    const again = await api(
      'post',
      `/incidents/${incident.nearby}/offers`,
      tokens.officer,
      body,
    ).expect(201);
    expect(again.body).toMatchObject({ id: first.body.id, replayed: true });
    expect(
      await db.emergencyHelpOffer.count({
        where: { incidentId: incident.nearby },
      }),
    ).toBe(1);

    // HQ sees it apart from the helpers it assigned.
    const detail = await api(
      'get',
      `/incidents/${incident.nearby}`,
      tokens.hq,
    ).expect(200);
    expect(detail.body.helpOffers).toHaveLength(1);
    expect(detail.body.actions[0].helpers).toEqual([]);
    // HQ and the District Manager are told.
    const notes = await db.notification.findMany({
      where: { recipientUserId: { in: [ids.hq, ids.dm] } },
      select: { title: true },
    });
    expect(notes.map((n) => n.title)).toEqual(
      expect.arrayContaining([expect.stringMatching(/^Help offered: Nearby/)]),
    );
    const view = await api('get', '/nearby', tokens.officer).expect(200);
    expect(
      view.body.data.find(
        (row: { incident: { id: string } }) =>
          row.incident.id === incident.nearby,
      ).yourOffers,
    ).toBe(1);
  });

  it('no HQ request: a general offer names its kind of help', async () => {
    const help = await api(
      'get',
      `/incidents/${incident.noRequest}/help`,
      tokens.officer,
    ).expect(200);
    expect(help.body.requested).toEqual([]);
    await api(
      'post',
      `/incidents/${incident.noRequest}/offers`,
      tokens.officer,
      {
        clientMutationId: randomUUID(),
      },
    ).expect(400);
    const res = await api(
      'post',
      `/incidents/${incident.noRequest}/offers`,
      tokens.officer,
      {
        clientMutationId: randomUUID(),
        need: 'VOLUNTEERS',
        quantity: 6,
        unit: 'people',
      },
    ).expect(201);
    expect(res.body).toMatchObject({
      need: 'VOLUNTEERS',
      quantity: 6,
      unit: 'people',
      requestId: null,
    });
    // A request from another incident is refused.
    await api(
      'post',
      `/incidents/${incident.noRequest}/offers`,
      tokens.officer,
      {
        clientMutationId: randomUUID(),
        requestId: request1,
      },
    ).expect(404);
  });

  it('closed incident: stays off the list, readable, and takes no offers', async () => {
    const help = await api(
      'get',
      `/incidents/${incident.closed}/help`,
      tokens.officer,
    ).expect(200);
    expect(help.body.canOffer).toBe(false);
    await api('post', `/incidents/${incident.closed}/offers`, tokens.officer, {
      clientMutationId: randomUUID(),
      need: 'DRY_RATIONS',
    }).expect(409);
    expect(
      await db.emergencyHelpOffer.count({
        where: { incidentId: incident.closed },
      }),
    ).toBe(0);
  });

  it('no location: an unpinned incident still shows and takes offers', async () => {
    const help = await api(
      'get',
      `/incidents/${incident.noLocation}/help`,
      tokens.officer,
    ).expect(200);
    expect(help.body).toMatchObject({
      hasCoordinates: false,
      location: 'Fictional canal road',
      canOffer: true,
    });
    await api(
      'post',
      `/incidents/${incident.noLocation}/offers`,
      tokens.officer,
      { clientMutationId: randomUUID(), need: 'CLOTHING' },
    ).expect(201);
  });
});
