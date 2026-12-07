/**
 * Issue #273 database tests: monthly membership by age and gender (V6
 * M06mm), one regular submission per society per month, and corrections the
 * assigned SPC reviews (M06mr, M06mrv). Every record is fictional and
 * removed afterwards.
 */
import { INestApplication } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { afterAll, beforeAll, describe, expect, it } from 'vitest';

import { passwordHash } from '../../src/identity/identity.service.js';
import {
  previousMonth,
  reportingMonth,
} from '../../src/membership/reporting-month.js';
import { PrismaService } from '../../src/prisma/prisma.service.js';
import { createDbTestApp, signInAll } from './test-app.js';

const url = process.env.DATABASE_URL;
if (!url || !['localhost', '127.0.0.1', '::1'].includes(new URL(url).hostname))
  throw new Error('Use a disposable local PostgreSQL DATABASE_URL');

describe('Issue #273: monthly membership and SPC corrections (PostgreSQL)', () => {
  let app: INestApplication;
  let db: PrismaService;
  const suffix = randomUUID().slice(0, 8).toUpperCase();
  const districtId = randomUUID();
  const a01 = randomUUID();
  const b02 = randomUUID();
  /** An older record: a total and a female/male split, never by age. */
  const legacy = randomUUID();
  const societies = [a01, b02, legacy];
  const ids = {
    so: randomUUID(),
    soB: randomUUID(),
    spc: randomUUID(),
    otherSpc: randomUUID(),
    dm: randomUUID(),
  };
  let tokens: Record<keyof typeof ids, string>;
  const month = reportingMonth();
  const lastMonth = previousMonth(month);

  const api = (method: 'get' | 'post', path: string, who: keyof typeof ids) =>
    request(app.getHttpServer())
      [method](`/api/v1${path}`)
      .set('Authorization', `Bearer ${tokens[who]}`);
  const counts = (m18: number, f18: number, mU: number, fU: number) => ({
    male18Plus: m18,
    female18Plus: f18,
    maleUnder18: mU,
    femaleUnder18: fU,
  });
  const submit = (body: object, who: keyof typeof ids = 'so', society = a01) =>
    api('post', `/societies/${society}/membership/monthly`, who).send({
      month,
      clientMutationId: randomUUID(),
      ...body,
    });
  const view = async (society = a01, who: keyof typeof ids = 'so') =>
    (
      await api('get', `/societies/${society}/membership/monthly`, who).expect(
        200,
      )
    ).body;
  const correct = (submissionId: string, body: object) =>
    api('post', `/membership/monthly/${submissionId}/corrections`, 'so').send({
      reason: 'Two members were counted twice',
      clientMutationId: randomUUID(),
      ...body,
    });

  beforeAll(async () => {
    app = await createDbTestApp();
    db = app.get(PrismaService);
    await db.district.create({
      data: { id: districtId, code: `M${suffix}`, nameEn: `Monthly ${suffix}` },
    });
    const society = (id: string, code: string, extra: object = {}) => ({
      id,
      societyCode: `${code}-${suffix}`,
      nameEn: `Fictional Society ${code}`,
      districtId,
      addressLine: '1 Fictional Lane',
      status: 'ACTIVE' as const,
      ...extra,
    });
    await db.society.createMany({
      data: [
        society(a01, 'A01'),
        society(b02, 'B02'),
        society(legacy, 'L03', {
          memberCount: 120,
          femaleMembers: 70,
          maleMembers: 50,
        }),
      ],
    });
    await db.societyCouncilMember.createMany({
      data: [1, 2, 3].map((seatNumber) => ({
        societyId: a01,
        seatNumber,
        fullName: `Fictional Exco Member ${seatNumber}`,
        position: 'Member',
        seatType: 'ORDINARY' as const,
      })),
    });
    const account = (id: string, role: string, societyIds: string[] = []) => ({
      id,
      username: `mm.${role.toLowerCase()}.${id.slice(0, 6)}`,
      displayName: `Fictional ${role} ${id.slice(0, 4)}`,
      phone: '+94000000000',
      role,
      status: 'ACTIVE',
      passwordHash: passwordHash('test-password-123'),
      districtId,
      societyIds,
    });
    await db.platformAccount.createMany({
      data: [
        account(ids.so, 'SOCIETY_OFFICER', [a01, legacy]),
        account(ids.soB, 'SOCIETY_OFFICER', [b02]),
        account(ids.spc, 'PROGRAMME_COORDINATOR', [a01, legacy]),
        account(ids.otherSpc, 'PROGRAMME_COORDINATOR', [b02]),
        account(ids.dm, 'DISTRICT_MANAGER'),
      ],
    });
    tokens = await signInAll(app, ids);
  });

  afterAll(async () => {
    if (db) {
      const accountIds = Object.values(ids);
      await db.notification.deleteMany({
        where: { recipientUserId: { in: accountIds } },
      });
      await db.platformAuditEvent.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.monthlyMembershipCorrection.deleteMany({
        where: { submission: { societyId: { in: societies } } },
      });
      await db.monthlyMembershipSubmission.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.societyCouncilMember.deleteMany({
        where: { societyId: { in: societies } },
      });
      await db.platformAccount.deleteMany({
        where: { id: { in: accountIds } },
      });
      await db.society.deleteMany({ where: { id: { in: societies } } });
      await db.district.delete({ where: { id: districtId } });
    }
    await app?.close();
  });

  it('M06mm: shows the reporting month, nothing submitted, and Exco seats apart', async () => {
    const body = await view();
    expect(body.reportingMonth).toBe(month);
    expect(body.current).toBeNull();
    expect(body.monthsOpen).toEqual([month]);
    expect(body.executiveCommittee).toEqual({ activeSeats: 3 });
    expect(body.permissions).toEqual({
      canSubmit: true,
      canRequestCorrection: true,
      canReview: false,
    });
  });

  it('older records stay readable and gain no age-by-gender figures', async () => {
    const body = await view(legacy);
    expect(body.submissions).toEqual([]);
    expect(body.profile).toMatchObject({
      total: 120,
      female: 70,
      male: 50,
      under18: null,
      byAgeAndGender: null,
    });
  });

  it('refuses counts that are not non-negative whole numbers, a sent total, or a closed month', async () => {
    await submit(counts(-1, 0, 0, 0)).expect(400);
    await submit(counts(1.5, 0, 0, 0)).expect(400);
    await submit({ ...counts(1, 1, 1, 1), total: 99 }).expect(400);
    await submit({ ...counts(1, 1, 1, 1), month: '2020-01' }).expect(400);
    // V6: only the current month; the month before is closed too.
    await submit({ ...counts(1, 1, 1, 1), month: lastMonth }).expect(400);
    await submit({ ...counts(1, 1, 1, 1), month: '2026-13' }).expect(400);
    expect(
      await db.monthlyMembershipSubmission.count({ where: { societyId: a01 } }),
    ).toBe(0);
  });

  it('only the society’s own Society Officer submits', async () => {
    await submit(counts(1, 1, 1, 1), 'spc').expect(403);
    await submit(counts(1, 1, 1, 1), 'dm').expect(403);
    await submit(counts(1, 1, 1, 1), 'soB').expect(404);
  });

  let submissionId: string;

  it('M06mm: submits once, derives the total, and a retry returns the same record', async () => {
    const clientMutationId = randomUUID();
    const body = { ...counts(40, 52, 18, 20), clientMutationId };
    const first = await submit(body).expect(201);
    submissionId = first.body.id;
    expect(first.body).toMatchObject({
      month,
      replayed: false,
      corrected: false,
      original: { total: 130, male: 58, female: 72, adults: 92, under18: 38 },
      current: { total: 130 },
    });
    const again = await submit(body).expect(201);
    expect(again.body).toMatchObject({ id: submissionId, replayed: true });
    // The same retry ID with other figures is a different request.
    await submit({ ...body, ...counts(41, 52, 18, 20) }).expect(409);
    // The submitted state, and the profile follows the newest month.
    const state = await view();
    expect(state.current).toMatchObject({ id: submissionId });
    expect(state.monthsOpen).toEqual([]);
    expect(state.profile).toMatchObject({
      total: 130,
      female: 72,
      male: 58,
      under18: 38,
    });
  });

  it('one regular submission per society per month, also for a new request ID', async () => {
    const res = await submit(counts(1, 1, 1, 1)).expect(409);
    expect(res.body.error.message).toMatch(
      /already submitted\. Ask for a correction/,
    );
  });

  it('two different submissions arriving together: exactly one is saved', async () => {
    const results = await Promise.all(
      [counts(10, 10, 0, 0), counts(11, 11, 0, 0), counts(12, 12, 0, 0)].map(
        (c) => submit(c, 'so', legacy),
      ),
    );
    expect(results.map((r) => r.status).sort((a, b) => a - b)).toEqual([
      201, 409, 409,
    ]);
    expect(
      await db.monthlyMembershipSubmission.count({
        where: { societyId: legacy, month: new Date(`${month}-01`) },
      }),
    ).toBe(1);
  });

  it('the same submission retried while the first is in flight is saved once', async () => {
    const body = { ...counts(5, 6, 7, 8), clientMutationId: randomUUID() };
    const results = await Promise.all(
      [1, 2, 3].map(() => submit(body, 'soB', b02)),
    );
    expect(results.map((r) => r.status)).toEqual([201, 201, 201]);
    expect(new Set(results.map((r) => r.body.id)).size).toBe(1);
    expect(results.filter((r) => r.body.replayed === false)).toHaveLength(1);
  });

  let correctionId: string;

  it('M06mr: the officer asks for a correction; the original stays and the SPC is told', async () => {
    await correct(submissionId, counts(40, 52, 18, 20)).expect(400);
    const body = { ...counts(39, 51, 18, 20), clientMutationId: randomUUID() };
    const res = await correct(submissionId, body).expect(201);
    correctionId = res.body.pendingCorrectionId;
    expect(res.body).toMatchObject({
      original: { total: 130 },
      current: { total: 130 },
      corrected: false,
      corrections: [{ status: 'PENDING', figures: { total: 128 } }],
    });
    // A retry returns it; a second request waits for the first.
    const again = await correct(submissionId, body).expect(201);
    expect(again.body).toMatchObject({
      pendingCorrectionId: correctionId,
      replayed: true,
    });
    await correct(submissionId, counts(38, 51, 18, 20)).expect(409);
    const notes = await db.notification.findMany({
      where: { recipientUserId: { in: [ids.spc, ids.otherSpc] } },
    });
    expect(notes.map((n) => [n.recipientUserId, n.category, n.topic])).toEqual([
      [ids.spc, 'REQUEST', 'RECORDS'],
    ]);
  });

  it('M06mrv: only the assigned SPC reviews, and a rejection needs a reason', async () => {
    const queue = await api('get', '/membership/corrections', 'spc').expect(
      200,
    );
    expect(queue.body.waiting).toHaveLength(1);
    expect(queue.body.waiting[0]).toMatchObject({
      id: correctionId,
      society: { id: a01 },
      submission: { original: { total: 130 } },
    });
    const other = await api(
      'get',
      '/membership/corrections',
      'otherSpc',
    ).expect(200);
    expect(other.body.waiting).toEqual([]);
    // Another society's SPC cannot see this one, so it is not found.
    await api(
      'post',
      `/membership/corrections/${correctionId}/approve`,
      'otherSpc',
    )
      .send({})
      .expect(404);
    await api('post', `/membership/corrections/${correctionId}/approve`, 'so')
      .send({})
      .expect(403);
    await api('get', '/membership/corrections', 'dm').expect(403);
    await api('post', `/membership/corrections/${correctionId}/reject`, 'spc')
      .send({})
      .expect(400);
  });

  it('M06mrv: approving and rejecting at once: exactly one decision wins', async () => {
    const results = await Promise.all([
      api(
        'post',
        `/membership/corrections/${correctionId}/approve`,
        'spc',
      ).send({ comment: 'Checked the register' }),
      api('post', `/membership/corrections/${correctionId}/reject`, 'spc').send(
        { comment: 'No' },
      ),
    ]);
    expect(results.map((r) => r.status).sort((a, b) => a - b)).toEqual([
      200, 409,
    ]);
    const winner = results.find((r) => r.status === 200)!.body;
    const decided = winner.corrections[0].status;
    if (decided === 'APPROVED') {
      expect(winner).toMatchObject({
        corrected: true,
        original: { total: 130 },
        current: { total: 128 },
      });
      expect((await view()).profile.total).toBe(128);
    } else {
      expect(winner).toMatchObject({
        corrected: false,
        current: { total: 130 },
      });
    }
    await api('post', `/membership/corrections/${correctionId}/approve`, 'spc')
      .send({})
      .expect(409);
  });

  it('keeps a traceable history: a rejection, then an approved correction', async () => {
    // Make sure the flow below starts from a known state.
    const before = (await view()).current;
    const rejected = await correct(submissionId, counts(1, 1, 1, 1)).expect(
      201,
    );
    const rejectedId = rejected.body.pendingCorrectionId;
    const r = await api(
      'post',
      `/membership/corrections/${rejectedId}/reject`,
      'spc',
    )
      .send({ comment: 'These do not match the register' })
      .expect(200);
    expect(r.body.current.total).toBe(before.current.total);
    const approved = await correct(submissionId, counts(39, 50, 18, 20)).expect(
      201,
    );
    const done = await api(
      'post',
      `/membership/corrections/${approved.body.pendingCorrectionId}/approve`,
      'spc',
    )
      .send({})
      .expect(200);
    expect(done.body).toMatchObject({
      corrected: true,
      original: { total: 130, male18Plus: 40 },
      current: { total: 127, male18Plus: 39 },
      pendingCorrectionId: null,
    });
    expect(done.body.corrections.length).toBeGreaterThanOrEqual(3);
    expect(
      done.body.corrections.map((c: { status: string }) => c.status),
    ).toContain('REJECTED');
    const stored = await db.monthlyMembershipSubmission.findUniqueOrThrow({
      where: { id: submissionId },
    });
    expect(stored.total).toBe(130);
    expect((await view()).profile).toMatchObject({
      total: 127,
      female: 70,
      male: 57,
      under18: 38,
    });
    const officerNotes = await db.notification.findMany({
      where: { recipientUserId: ids.so },
    });
    expect(officerNotes.map((n) => n.category)).toEqual(
      expect.arrayContaining(['APPROVAL', 'RETURNED']),
    );
    const audit = await db.platformAuditEvent.findMany({
      where: { societyId: a01, action: { startsWith: 'MEMBERSHIP_' } },
    });
    expect(new Set(audit.map((a) => a.action))).toEqual(
      new Set([
        'MEMBERSHIP_MONTH_SUBMITTED',
        'MEMBERSHIP_CORRECTION_REQUESTED',
        'MEMBERSHIP_CORRECTION_APPROVED',
        'MEMBERSHIP_CORRECTION_REJECTED',
      ]),
    );
  });

  it('role scope: the District Manager reads, other officers see nothing', async () => {
    const dmView = await view(a01, 'dm');
    expect(dmView.permissions).toEqual({
      canSubmit: false,
      canRequestCorrection: false,
      canReview: false,
    });
    expect(dmView.monthsOpen).toEqual([]);
    await api('get', `/societies/${a01}/membership/monthly`, 'soB').expect(404);
    await api('post', `/membership/monthly/${submissionId}/corrections`, 'soB')
      .send({
        ...counts(1, 1, 1, 1),
        reason: 'Not my society at all',
        clientMutationId: randomUUID(),
      })
      .expect(404);
    expect((await view(a01, 'spc')).permissions.canReview).toBe(true);
  });

  it('a reason needs at least 10 characters (V6 M06mr)', async () => {
    await correct(submissionId, {
      ...counts(1, 2, 3, 4),
      reason: 'Too short',
    }).expect(400);
  });

  it('correcting an older month never overwrites the newer month’s profile figures', async () => {
    const before = (await view()).profile.total;
    // An older month, as one saved before the current-month rule.
    const older = await db.monthlyMembershipSubmission.create({
      data: {
        societyId: a01,
        month: new Date(`${lastMonth}-01T00:00:00Z`),
        ...counts(5, 5, 5, 5),
        total: 20,
        clientMutationId: randomUUID(),
        submittedById: ids.so,
        submittedByName: 'Fictional',
      },
    });
    const asked = await correct(older.id, counts(6, 5, 5, 5)).expect(201);
    await api(
      'post',
      `/membership/corrections/${asked.body.pendingCorrectionId}/approve`,
      'spc',
    )
      .send({})
      .expect(200);
    expect((await view()).profile.total).toBe(before);
  });

  it('the database refuses a total that is not the sum, or a second waiting correction', async () => {
    await expect(
      db.$executeRaw`UPDATE monthly_membership_submissions SET total = total + 1 WHERE id = ${submissionId}::uuid`,
    ).rejects.toThrow();
    const base = {
      submissionId,
      ...counts(1, 1, 1, 1),
      total: 4,
      reason: 'Fictional',
      requestedById: ids.so,
      requestedByName: 'Fictional',
    };
    await db.monthlyMembershipCorrection.create({
      data: { ...base, clientMutationId: randomUUID() },
    });
    await expect(
      db.monthlyMembershipCorrection.create({
        data: { ...base, clientMutationId: randomUUID() },
      }),
    ).rejects.toThrow();
  });
});
