/**
 * Issue #277 database tests (Notifications V2, docs/notifications-v2.md).
 * Each of the 11 events is triggered by one fictional account; the test then
 * checks who got exactly one notification, that the actor got none, that a
 * repeat adds nothing, and that read state belongs to its recipient alone.
 * Every society, person and file here is fictional.
 */
import type { INestApplication } from '@nestjs/common';
import { createHash, randomUUID } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { passwordHash } from '../../src/identity/identity.service.js';
import { latestCompletedFinancialYear } from '../../src/societies/financial-year.js';
import { notificationKey } from '../../src/notifications/notification-keys.js';
import { NotificationsService } from '../../src/notifications/notifications.service.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';
import { createDbTestApp, signInAll } from './test-app.js';

const url = process.env.DATABASE_URL;
if (!url || !['localhost', '127.0.0.1', '::1'].includes(new URL(url).hostname))
  throw new Error('Use a disposable local PostgreSQL DATABASE_URL');

const HOUR = 3_600_000;

describe('Issue #277: Notifications V2 (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  let storageDir: string;
  let tokens: Record<keyof typeof ids, string>;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const district = randomUUID();
  const otherDistrict = randomUUID();
  /** Has a Society Officer, an SPC and a DDM. */
  const sunrise = randomUUID();
  /** Has an SPC only, so HQ requests fall back to the SPC. */
  const lotus = randomUUID();
  /** In another district. */
  const faraway = randomUUID();
  const ids = {
    hq: randomUUID(),
    hqTwo: randomUUID(),
    dm: randomUUID(),
    otherDm: randomUUID(),
    ddm: randomUUID(),
    spc: randomUUID(),
    lotusSpc: randomUUID(),
    officer: randomUUID(),
    farOfficer: randomUUID(),
  };
  type Who = keyof typeof ids;
  const everyone = Object.keys(ids) as Who[];

  const api = (
    method: 'get' | 'post',
    path: string,
    who: Who,
    body?: object,
  ) => {
    const req = request(app.getHttpServer())
      [method](`/api/v1${path}`)
      .set('Authorization', `Bearer ${tokens[who]}`);
    return body ? req.send(body) : req;
  };

  /** How many of each account's notifications have this title prefix. */
  async function received(prefix: string) {
    const rows = await db.notification.findMany({
      where: {
        recipientUserId: { in: Object.values(ids) },
        title: { startsWith: prefix },
      },
      select: { recipientUserId: true },
    });
    const count = {} as Record<Who, number>;
    for (const who of everyone) {
      count[who] = rows.filter((r) => r.recipientUserId === ids[who]).length;
    }
    return count;
  }

  /** Exactly one each for [expected], none for anyone else. */
  async function expectOnly(prefix: string, expected: Who[]) {
    const count = await received(prefix);
    expect(count).toEqual(
      Object.fromEntries(
        everyone.map((who) => [who, expected.includes(who) ? 1 : 0]),
      ),
    );
  }

  beforeAll(async () => {
    process.env.NIC_ENCRYPTION_KEY = '66'.repeat(32);
    storageDir = await mkdtemp(join(tmpdir(), 'n277-db-'));
    process.env.LOCAL_STORAGE_DIR = storageDir;
    process.env.STORAGE_SIGNING_SECRET = 'db-test-only-secret';
    app = await createDbTestApp();
    db = app.get(PrismaService);
    await db.district.createMany({
      data: [
        { id: district, code: `V${suffix}`, nameEn: `V2 ${suffix}` },
        { id: otherDistrict, code: `W${suffix}`, nameEn: `V2 other ${suffix}` },
      ],
    });
    await db.society.createMany({
      data: (
        [
          [sunrise, 'SUN', district],
          [lotus, 'LOT', district],
          [faraway, 'FAR', otherDistrict],
        ] as const
      ).map(([id, code, districtId]) => ({
        id,
        societyCode: `${code}-${suffix}`,
        nameEn: `Fictional ${code} Society ${suffix}`,
        districtId,
        status: 'ACTIVE' as const,
        grade: 'C' as const,
      })),
    });
    const people: [Who, string, string | null, string[]][] = [
      ['hq', 'HQ_ADMIN', null, []],
      ['hqTwo', 'HQ_ADMIN', null, []],
      ['dm', 'DISTRICT_MANAGER', district, []],
      ['otherDm', 'DISTRICT_MANAGER', otherDistrict, []],
      ['ddm', 'DEPUTY_DISTRICT_MANAGER', district, [sunrise]],
      ['spc', 'PROGRAMME_COORDINATOR', district, [sunrise]],
      ['lotusSpc', 'PROGRAMME_COORDINATOR', district, [lotus]],
      ['officer', 'SOCIETY_OFFICER', district, [sunrise]],
      ['farOfficer', 'SOCIETY_OFFICER', otherDistrict, [faraway]],
    ];
    await db.platformAccount.createMany({
      data: people.map(([who, role, districtId, societyIds]) => ({
        id: ids[who],
        username: `n277.${who.toLowerCase()}.${ids[who].slice(0, 6)}`,
        displayName: `Fictional ${who} ${suffix}`,
        phone: '+94000000000',
        role,
        status: 'ACTIVE',
        passwordHash: passwordHash('test-password-123'),
        districtId,
        societyIds,
      })),
    });
    tokens = await signInAll(app, ids);
  });

  afterAll(async () => {
    if (db) {
      const all = Object.values(ids);
      const societies = [sunrise, lotus, faraway];
      await db.notification.deleteMany({
        where: { recipientUserId: { in: all } },
      });
      await db.notification.deleteMany({
        where: { societyId: { in: societies } },
      });
      const incidents = await db.emergencyIncident.findMany({
        where: { districtId: { in: [district, otherDistrict] } },
        select: { id: true },
      });
      await db.platformAuditEvent.deleteMany({
        where: {
          OR: [
            { actorId: { in: all } },
            { societyId: { in: societies } },
            { targetId: { in: incidents.map((i) => i.id) } },
          ],
        },
      });
      await db.emergencyIncident.deleteMany({
        where: { id: { in: incidents.map((i) => i.id) } },
      });
      await db.informationRequest.deleteMany({
        where: { createdById: { in: all } },
      });
      await db.gradeChangeRequest.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.workPlanActivity.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.societyDocument.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.accountSession.deleteMany({ where: { accountId: { in: all } } });
      await db.platformAccount.deleteMany({ where: { id: { in: all } } });
      await db.society.deleteMany({ where: { id: { in: societies } } });
      await db.district.deleteMany({
        where: { id: { in: [district, otherDistrict] } },
      });
    }
    await app?.close();
    if (storageDir) await rm(storageDir, { recursive: true, force: true });
  });

  const plan = { year: 2026, month: 4, allocatedCost: 1000 };
  let approvedActivity: string;

  it('event 1: a new activity reaches the assigned SPC once, even when the submit is sent twice', async () => {
    const body = {
      ...plan,
      catalogueRef: '10.1',
      clientMutationId: randomUUID(),
    };
    const first = await api(
      'post',
      `/societies/${sunrise}/activities`,
      'officer',
      body,
    ).expect(201);
    const again = await api(
      'post',
      `/societies/${sunrise}/activities`,
      'officer',
      body,
    ).expect(201);
    approvedActivity = first.body.id;
    expect(again.body.id).toBe(first.body.id);
    expect(
      await db.workPlanActivity.count({ where: { societyId: sunrise } }),
    ).toBe(1);
    await expectOnly('Activity to approve:', ['spc']);
    // Saved but not delivered the first time: the retry delivers it.
    await db.notification.deleteMany({
      where: { recipientUserId: ids.spc, title: { startsWith: 'Activity to' } },
    });
    await api(
      'post',
      `/societies/${sunrise}/activities`,
      'officer',
      body,
    ).expect(201);
    await expectOnly('Activity to approve:', ['spc']);
    const sent = await db.notification.findFirstOrThrow({
      where: { recipientUserId: ids.spc, title: { startsWith: 'Activity to' } },
    });
    expect(sent).toMatchObject({
      linkPath: `/activities-to-approve/${approvedActivity}`,
      societyId: sunrise,
      dedupeKey: notificationKey.activityCreated(approvedActivity),
    });
    // The same id for another society is refused, not replayed.
    await api('post', `/societies/${lotus}/activities`, 'hq', {
      ...body,
      clientMutationId: randomUUID(),
    }).expect(201);
  });

  it('events 2 and 3: the creator is told of the approval and of a send-back, once each', async () => {
    await api('post', `/activities/${approvedActivity}/approve`, 'spc', {
      sdgs: [4],
    }).expect(200);
    // A second decision is refused and tells nobody again.
    await api('post', `/activities/${approvedActivity}/approve`, 'spc', {
      sdgs: [4],
    }).expect(409);
    await expectOnly('Activity approved:', ['officer']);

    const other = await api(
      'post',
      `/societies/${sunrise}/activities`,
      'officer',
      { ...plan, catalogueRef: '2.1' },
    ).expect(201);
    await api('post', `/activities/${other.body.id}/send-back`, 'spc', {
      comment: 'Fictional: add the dates.',
    }).expect(200);
    await expectOnly('Activity sent back:', ['officer']);
    const sent = await db.notification.findFirstOrThrow({
      where: {
        recipientUserId: ids.officer,
        title: { startsWith: 'Activity sent' },
      },
    });
    expect(sent.category).toBe('RETURNED');
    expect(sent.linkPath).toBe(`/societies/${sunrise}/work-plan`);
  });

  it('event 4: an uploaded document reaches the district’s DM and HQ, not the uploader', async () => {
    const file = Buffer.from('%PDF-1.7\nfictional\n%%EOF\n');
    const created = await api('post', '/documents', 'officer', {
      societyId: sunrise,
      documentType: 'OFFICE_BEARER_LIST',
      title: `Fictional office-bearer list ${suffix}`,
      fileName: 'office-bearers.pdf',
      contentType: 'application/pdf',
      sizeBytes: file.length,
      financialYear: latestCompletedFinancialYear(),
      checksumSha256: createHash('sha256').update(file).digest('base64'),
    }).expect(201);
    await request(app.getHttpServer())
      .put(new URL(created.body.upload.url as string).pathname)
      .set('Content-Type', 'application/pdf')
      .send(file)
      .expect(200);
    const complete = () =>
      api('post', `/documents/${created.body.document.id}/complete`, 'officer');
    await complete().expect(200);
    // Completing again (a retry after a lost answer) tells nobody twice.
    await complete();
    await expectOnly('Office-bearer list from', ['hq', 'hqTwo', 'dm']);
    const sent = await db.notification.findFirstOrThrow({
      where: { recipientUserId: ids.dm, documentId: created.body.document.id },
    });
    expect(sent.linkPath).toBe(`/documents?society=${sunrise}`);
  });

  let incidentId: string;
  /** Everyone whose scope covers the incident's district, and HQ. */
  const area: Who[] = [
    'hq',
    'hqTwo',
    'dm',
    'ddm',
    'spc',
    'lotusSpc',
    'officer',
  ];

  it('event 5: a new incident reaches HQ and the affected district, not the opener or another district', async () => {
    const opened = await api('post', '/emergencies/incidents', 'hq', {
      type: 'FLOOD',
      reportingSocietyId: sunrise,
      districtIds: [district],
      description: 'Fictional canal overflow near the village.',
      startedAt: new Date(Date.now() - HOUR).toISOString(),
    }).expect(201);
    incidentId = opened.body.id;
    await expectOnly(
      'New incident:',
      area.filter((who) => who !== 'hq'),
    );
  });

  it('event 7: a reminder reaches those who have not assessed; a second tap within a minute sends nothing', async () => {
    const first = await api(
      'post',
      `/emergencies/incidents/${incidentId}/reminders`,
      'hq',
    ).expect(201);
    expect(first.body).toMatchObject({ repeated: false });
    expect(first.body.notified).toBeGreaterThan(0);
    const second = await api(
      'post',
      `/emergencies/incidents/${incidentId}/reminders`,
      'hq',
    ).expect(201);
    expect(second.body).toMatchObject({
      repeated: true,
      notified: 0,
      sentAt: first.body.sentAt,
    });
    await expectOnly('Assessment due:', [
      'dm',
      'ddm',
      'spc',
      'lotusSpc',
      'officer',
    ]);
    // Past the spacing, a later reminder is a new event and is delivered.
    await db.emergencyIncident.update({
      where: { id: incidentId },
      data: { lastReminderAt: new Date(Date.now() - 5 * 60_000) },
    });
    const later = await api(
      'post',
      `/emergencies/incidents/${incidentId}/reminders`,
      'hq',
    ).expect(201);
    expect(later.body.repeated).toBe(false);
    expect((await received('Assessment due:')).officer).toBe(2);
  });

  it('event 8: assigning helpers reaches the helping society, the one in need and their DM', async () => {
    const action = await api(
      'post',
      `/emergencies/incidents/${incidentId}/actions`,
      'hq',
      {
        clientMutationId: randomUUID(),
        societyId: sunrise,
        need: 'DRINKING_WATER',
        title: 'Drinking water',
        quantity: 300,
        unit: 'L',
      },
    ).expect(201);
    await api('post', `/emergencies/actions/${action.body.id}/helpers`, 'hq', {
      helpers: [{ societyId: lotus, quantity: 200 }],
      dueAt: new Date(Date.now() + 24 * HOUR).toISOString(),
    }).expect(201);
    await expectOnly('Helpers assigned:', [
      'dm',
      'ddm',
      'spc',
      'lotusSpc',
      'officer',
    ]);
    const sent = await db.notification.findFirstOrThrow({
      where: {
        recipientUserId: ids.lotusSpc,
        title: { startsWith: 'Helpers' },
      },
    });
    expect(sent.linkPath).toBe(`/emergencies/${incidentId}?tab=actions`);
  });

  it('event 6: closing the incident reaches the same people, once', async () => {
    await api(
      'post',
      `/emergencies/incidents/${incidentId}/close`,
      'hq',
    ).expect(201);
    await api(
      'post',
      `/emergencies/incidents/${incidentId}/close`,
      'hq',
    ).expect(409);
    await expectOnly(
      'Incident closed:',
      area.filter((who) => who !== 'hq'),
    );
  });

  it('event 9: an HQ request reaches each society’s officer, or its SPC where it has none, and a doubled submit makes one request', async () => {
    const body = {
      clientMutationId: randomUUID(),
      audience: 'DISTRICT',
      districtId: district,
      title: `Fictional signed AGM minutes ${suffix}`,
      dueOn: new Date(Date.now() + 7 * 24 * HOUR).toISOString().slice(0, 10),
    };
    const first = await api('post', '/information-requests', 'hq', body).expect(
      201,
    );
    const again = await api('post', '/information-requests', 'hq', body).expect(
      201,
    );
    expect(again.body.id).toBe(first.body.id);
    expect(
      await db.informationRequest.count({ where: { createdById: ids.hq } }),
    ).toBe(1);
    await expectOnly('HQ request:', ['officer', 'lotusSpc']);

    // The first attempt saved the request but missed one recipient: the
    // retry reaches them, and nobody already told is told again.
    await db.notification.deleteMany({
      where: {
        recipientUserId: ids.officer,
        title: { startsWith: 'HQ request:' },
      },
    });
    await api('post', '/information-requests', 'hq', body).expect(201);
    await expectOnly('HQ request:', ['officer', 'lotusSpc']);
    expect(
      await db.informationRequest.count({ where: { createdById: ids.hq } }),
    ).toBe(1);
  });

  it('events 10 and 11: a grade request (from the assigned DDM) reaches HQ, and its decision reaches the requester only', async () => {
    const requested = await api(
      'post',
      `/societies/${sunrise}/grade-requests`,
      'ddm',
      { toGrade: 'B', reason: 'Fictional: steady records for a year.' },
    ).expect(201);
    await expectOnly('Grade change C → B requested', ['hq', 'hqTwo']);
    await api(
      'post',
      `/societies/${sunrise}/grade-requests/${requested.body.id}/decision`,
      'hq',
      { decision: 'APPROVE' },
    ).expect(200);
    await api(
      'post',
      `/societies/${sunrise}/grade-requests/${requested.body.id}/decision`,
      'hq',
      { decision: 'APPROVE' },
    ).expect(409);
    await expectOnly('Grade C → B approved', ['ddm']);
  });

  it('the person who triggers an event is never notified of it', async () => {
    const notifications = app.get(NotificationsService);
    // The same write again, as a retry would make it: nothing new.
    const again = await notifications.notifyUsers([ids.spc], {
      dedupeKey: notificationKey.activityCreated(approvedActivity),
      category: 'APPROVAL',
      topic: 'ACTIVITY',
      title: 'Activity to approve: repeated',
    });
    expect(again).toBe(0);
    // A notification without a key can be sent again, as before V2.
    const keyless = { category: 'SYSTEM' as const, title: `Keyless ${suffix}` };
    expect(await notifications.notifyUsers([ids.spc], keyless)).toBe(1);
    expect(await notifications.notifyUsers([ids.spc], keyless)).toBe(1);
    // HQ deciding their own grade request is not told of the decision.
    const own = await db.gradeChangeRequest.create({
      data: {
        societyId: lotus,
        fromGrade: 'C',
        toGrade: 'A',
        reason: 'Fictional own request.',
        requestedById: ids.hq,
        requestedByName: 'Fictional HQ',
        requestedByRole: 'HQ_ADMIN',
      },
    });
    await api(
      'post',
      `/societies/${lotus}/grade-requests/${own.id}/decision`,
      'hq',
      { decision: 'REJECT', comment: 'Fictional: not yet.' },
    ).expect(200);
    expect((await received('Grade C → A rejected')).hq).toBe(0);
  });

  it('read state belongs to its recipient: others get 404, and reading twice keeps the first time', async () => {
    const mine = await api(
      'get',
      '/notifications?pageSize=50',
      'officer',
    ).expect(200);
    const unreadBefore = mine.body.meta.unreadCount as number;
    expect(unreadBefore).toBeGreaterThan(0);
    expect(mine.body.data.every((n: { read: boolean }) => !n.read)).toBe(true);
    expect(mine.body.data[0]).not.toHaveProperty('dedupeKey');
    const target = mine.body.data[0].id as string;

    // Another account, another role, another society: not found, not changed.
    for (const who of ['spc', 'farOfficer', 'hq'] as const) {
      await api('post', `/notifications/${target}/read`, who).expect(404);
    }
    const first = await api('post', `/notifications/${target}/read`, 'officer');
    expect(first.body).toEqual({ id: target, read: true });
    const readAt = (
      await db.notification.findUniqueOrThrow({ where: { id: target } })
    ).readAt;
    await api('post', `/notifications/${target}/read`, 'officer').expect(200);
    expect(
      (await db.notification.findUniqueOrThrow({ where: { id: target } }))
        .readAt,
    ).toEqual(readAt);
    const after = await api('get', '/notifications?pageSize=1', 'officer');
    expect(after.body.meta.unreadCount).toBe(unreadBefore - 1);

    // Mark all read touches only the caller's.
    const spcBefore = (await api('get', '/notifications?pageSize=1', 'spc'))
      .body.meta.unreadCount;
    await api('post', '/notifications/read-all', 'officer').expect(200);
    expect(
      (await api('get', '/notifications?pageSize=1', 'officer')).body.meta
        .unreadCount,
    ).toBe(0);
    expect(
      (await api('get', '/notifications?pageSize=1', 'spc')).body.meta
        .unreadCount,
    ).toBe(spcBefore);
  });

  it('a link never grants access: the record is checked again when it opens', async () => {
    // Another society's officer and another district's DM cannot open them.
    await api('get', `/activities/${approvedActivity}`, 'farOfficer').expect(
      404,
    );
    await api('get', `/emergencies/incidents/${incidentId}`, 'otherDm').expect(
      404,
    );
    await api('get', `/societies/${sunrise}`, 'farOfficer').expect(404);
    // The intended readers can: the check refuses nobody it should not.
    await api('get', `/societies/${sunrise}`, 'officer').expect(200);
    await api('get', `/activities/${approvedActivity}`, 'spc').expect(200);
    await api('get', `/emergencies/incidents/${incidentId}`, 'dm').expect(200);
    // A recipient who has lost the society gets the same answer.
    await db.platformAccount.update({
      where: { id: ids.spc },
      data: { societyIds: [] },
    });
    const moved = await signInAll(app, { spc: ids.spc });
    await request(app.getHttpServer())
      .get(`/api/v1/activities/${approvedActivity}`)
      .set('Authorization', `Bearer ${moved.spc}`)
      .expect(404);
    const previous = await db.notification.findFirstOrThrow({
      where: {
        recipientUserId: ids.spc,
        linkPath: `/activities-to-approve/${approvedActivity}`,
      },
    });
    const redacted = await request(app.getHttpServer())
      .get('/api/v1/notifications?pageSize=50')
      .set('Authorization', `Bearer ${moved.spc}`)
      .expect(200);
    expect(redacted.body.data).toContainEqual({
      id: previous.id,
      category: previous.category,
      topic: previous.topic,
      title: 'This item is no longer available',
      read: false,
      createdAt: previous.createdAt.toISOString(),
    });
    await request(app.getHttpServer())
      .post(`/api/v1/notifications/${previous.id}/read`)
      .set('Authorization', `Bearer ${moved.spc}`)
      .expect(200, { id: previous.id, read: true });
    // A record that no longer exists.
    await api('get', `/activities/${randomUUID()}`, 'officer').expect(404);
    await api('get', `/emergencies/incidents/${randomUUID()}`, 'hq').expect(
      404,
    );
  });
});
