import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Inject,
  Injectable,
  Logger,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { randomUUID } from 'node:crypto';

import type { Principal } from '../auth/principal.js';
import {
  ALLOWED_CONTENT_TYPES,
  maxUploadBytes,
} from '../documents/upload-rules.js';
import type { EmergencyEvidence, Prisma } from '../generated/prisma/client.js';
import {
  notificationKey,
  REMINDER_SPACING_MS,
} from '../notifications/notification-keys.js';
import { NotificationsService } from '../notifications/notifications.service.js';
import { executeDatabaseOperation } from '../prisma/prisma-operation.js';
import { PrismaService } from '../prisma/prisma.service.js';
import {
  DOCUMENT_STORAGE,
  type DocumentStorage,
  StorageUnavailableError,
} from '../storage/document-storage.js';
import {
  actingScope,
  canCoordinate,
  coversSociety,
  type EmergencyScope,
  isEmptyScope,
  societyScopeFilter,
  viewingScope,
} from './emergency-access.policy.js';
import type {
  AssignHelpersDto,
  CreateActionDto,
  CreateEvidenceDto,
  CreateReportDto,
  HelpOfferDto,
  OpenIncidentDto,
  SendAssessmentDto,
  SocietyListQueryDto,
  UpdateDeliveryDto,
} from './emergency.dto.js';
import {
  actionState,
  DEFAULT_ASSESSMENT_WINDOW_MS,
  defaultIncidentTitle,
  distanceKm,
  INCIDENT_EVENTS,
  incidentReference,
  startedAtProblem,
} from './emergency-format.js';
import {
  EmergenciesRepository,
  type SocietyRowRecord,
} from './emergencies.repository.js';

const societyRefSelect = {
  id: true,
  nameEn: true,
  societyCode: true,
  districtId: true,
  district: { select: { nameEn: true } },
} as const;

const incidentInclude = {
  reportingSociety: { select: societyRefSelect },
} as const;

type IncidentRecord = Prisma.EmergencyIncidentGetPayload<{
  include: typeof incidentInclude;
}>;
type SocietyRefRecord = Prisma.SocietyGetPayload<{
  select: typeof societyRefSelect;
}>;

const ROLE_NAMES: Record<string, string> = {
  HQ_ADMIN: 'HQ',
  DISTRICT_MANAGER: 'DM',
  DEPUTY_DISTRICT_MANAGER: 'DDM',
  PROGRAMME_COORDINATOR: 'SPC',
  SOCIETY_OFFICER: 'Society Officer',
};

/** At most this many photos or PDFs per assessment or delivery. */
const MAX_EVIDENCE_PER_RECORD = 10;
const LIST_LIMIT = 100;
const ACTION_LIMIT = 200;
const HISTORY_LIMIT = 10;

function actorFields(principal: Principal) {
  return {
    actorId: principal.id,
    actorName: principal.displayName,
    actorRole: principal.roles[0] ?? null,
  };
}

function societyRef(society: SocietyRefRecord) {
  return {
    id: society.id,
    name: society.nameEn,
    code: society.societyCode,
    districtName: society.district.nameEn,
  };
}

/** "26 Oct, 6:00 p.m." in Sri Lanka time, for notification text. */
function sriLankaTime(value: Date) {
  const local = new Date(value.getTime() + 330 * 60_000);
  const months = 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'.split(' ');
  const hour = local.getUTCHours() % 12 || 12;
  const minute = String(local.getUTCMinutes()).padStart(2, '0');
  return `${local.getUTCDate()} ${months[local.getUTCMonth()]}, ${hour}:${minute} ${local.getUTCHours() < 12 ? 'a.m.' : 'p.m.'}`;
}

/**
 * Two UUIDs are the same whatever their letter case. Route and body UUIDs
 * keep the case the client sent, while PostgreSQL returns them in lower
 * case, so a retry must not be refused only because of case.
 */
function sameId(a: string | null | undefined, b: string | null | undefined) {
  return (a ?? null)?.toLowerCase() === (b ?? null)?.toLowerCase();
}

function isUniqueViolation(error: unknown) {
  return (error as { code?: string } | null)?.code === 'P2002';
}

/**
 * V5 PR 8: disaster response for every role (D30–D33, IR01–IR05, M40–M49).
 * Every request works out what the user may see and do from their scope and
 * the database; deadlines and statuses are never kept in memory.
 */
@Injectable()
export class EmergenciesService {
  private readonly logger = new Logger(EmergenciesService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly repository: EmergenciesRepository,
    private readonly notifications: NotificationsService,
    @Inject(DOCUMENT_STORAGE) private readonly storage: DocumentStorage,
    private readonly config: ConfigService,
  ) {}

  /** V5 D30 list: incidents covering any society the user may see. */
  async list(principal: Principal, status: 'ACTIVE' | 'CLOSED') {
    const scope = viewingScope(principal);
    const visible = await this.visibleIncidentFilter(scope);
    const statusFilter = (s: 'ACTIVE' | 'CLOSED') =>
      s === 'CLOSED'
        ? { status: 'CLOSED' as const }
        : { status: { in: ['ACTIVE' as const, 'CONTAINED' as const] } };
    const [rows, active, closed] = await executeDatabaseOperation(() =>
      Promise.all([
        this.prisma.emergencyIncident.findMany({
          where: { ...visible, ...statusFilter(status) },
          include: incidentInclude,
          orderBy: [{ activatedAt: 'desc' }, { id: 'asc' }],
          take: LIST_LIMIT,
        }),
        this.prisma.emergencyIncident.count({
          where: { ...visible, ...statusFilter('ACTIVE') },
        }),
        this.prisma.emergencyIncident.count({
          where: { ...visible, ...statusFilter('CLOSED') },
        }),
      ]),
    );
    const summaries = await this.summaries(rows);
    return { data: summaries, counts: { active, closed } };
  }

  /**
   * Issue #276 (V6 M44n): active incidents near the Society Officer's
   * society. The client chose "same district": an incident is nearby when its
   * area includes the society's district, with no distance applied.
   */
  async nearby(principal: Principal) {
    const society = await this.officerSociety(principal);
    const rows = await executeDatabaseOperation(() =>
      this.prisma.emergencyIncident.findMany({
        where: {
          areaDistrictIds: { has: society.districtId },
          status: { in: ['ACTIVE', 'CONTAINED'] },
        },
        include: incidentInclude,
        orderBy: [{ activatedAt: 'desc' }, { id: 'asc' }],
        take: LIST_LIMIT,
      }),
    );
    const ids = rows.map((r) => r.id);
    const [summaries, requested, offers] = await Promise.all([
      this.summaries(rows),
      ids.length
        ? executeDatabaseOperation(() =>
            this.prisma.emergencyResponseAction.groupBy({
              by: ['incidentId'],
              where: { incidentId: { in: ids } },
              _count: { _all: true },
            }),
          )
        : Promise.resolve([]),
      ids.length
        ? executeDatabaseOperation(() =>
            this.prisma.emergencyHelpOffer.groupBy({
              by: ['incidentId'],
              where: { incidentId: { in: ids }, helperSocietyId: society.id },
              _count: { _all: true },
            }),
          )
        : Promise.resolve([]),
    ]);
    const count = (list: { incidentId: string; _count: { _all: number } }[]) =>
      new Map(list.map((row) => [row.incidentId, row._count._all]));
    const requestedBy = count(requested);
    const offeredBy = count(offers);
    return {
      society: societyRef(society),
      rule: 'SAME_DISTRICT' as const,
      data: rows.map((row, i) => ({
        incident: summaries[i]!,
        location: row.location,
        hasCoordinates: row.latitude !== null && row.longitude !== null,
        concernsYourSociety: row.reportingSocietyId === society.id,
        requestedItems: requestedBy.get(row.id) ?? 0,
        yourOffers: offeredBy.get(row.id) ?? 0,
      })),
    };
  }

  /**
   * Issue #276 (V6 M44h): "How can I help?". Shows HQ's requests (none when
   * HQ has not asked yet), the affected society's shared contact and what
   * this society has already offered. Closed incidents stay readable but
   * take no new offers.
   */
  async help(id: string, principal: Principal) {
    const society = await this.officerSociety(principal);
    const incident = await this.nearbyIncident(id, society);
    const [[summary], actions, contact, offers] = await Promise.all([
      this.summaries([incident]),
      executeDatabaseOperation(() =>
        this.prisma.emergencyResponseAction.findMany({
          where: { incidentId: incident.id },
          include: {
            society: { select: societyRefSelect },
            helpers: {
              where: { helperSocietyId: society.id },
              select: { id: true },
            },
          },
          orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
          take: ACTION_LIMIT,
        }),
      ),
      this.affectedContact(incident),
      this.helpOffers(incident.id, { helperSocietyId: society.id }),
    ]);
    return {
      incident: summary!,
      location: incident.location,
      hasCoordinates: incident.latitude !== null && incident.longitude !== null,
      canOffer: incident.status !== 'CLOSED',
      requested: actions.map((action) => ({
        id: action.id,
        need: action.need,
        title: action.title,
        description: action.description,
        quantity: action.quantity,
        unit: action.unit,
        dueAt: action.dueAt?.toISOString() ?? null,
        forSociety: action.society ? societyRef(action.society) : null,
        assignedToYourSociety: action.helpers.length > 0,
      })),
      contact,
      yourOffers: offers,
    };
  }

  /**
   * Issue #276: a Society Officer offers help on their own. The client chose
   * that an offer counts straight away, with no HQ step; it is kept apart
   * from HQ's assigned helpers so the two stay distinguishable.
   */
  async offerHelp(id: string, input: HelpOfferDto, principal: Principal) {
    const replay = await this.helpOfferReplay(id, input, principal);
    if (replay) return replay;
    const society = await this.officerSociety(principal);
    const incident = await this.nearbyIncident(id, society);
    const request = input.requestId
      ? await executeDatabaseOperation(() =>
          this.prisma.emergencyResponseAction.findFirst({
            where: { id: input.requestId, incidentId: incident.id },
          }),
        )
      : null;
    if (input.requestId && !request) {
      throw new NotFoundException('Request not found');
    }
    const need = request?.need ?? input.need;
    if (!need) {
      throw new BadRequestException('Choose what kind of help you offer');
    }
    const unit = input.unit ?? (input.quantity ? (request?.unit ?? '') : '');
    let created;
    try {
      created = await executeDatabaseOperation(() =>
        this.prisma.$transaction(async (tx) => {
          const [current] = await tx.$queryRaw<{ status: string }[]>`
            SELECT status FROM emergency_incidents WHERE id = ${incident.id}::uuid FOR UPDATE
          `;
          if (!current) {
            throw new NotFoundException('Incident not found');
          }
          if (current.status === 'CLOSED') {
            throw new ConflictException(
              'This incident is closed. It no longer takes offers of help.',
            );
          }
          const offer = await tx.emergencyHelpOffer.create({
            data: {
              incidentId: incident.id,
              helperSocietyId: society.id,
              actionId: request?.id ?? null,
              need,
              quantity: input.quantity ?? null,
              unit,
              note: input.note ?? '',
              clientMutationId: input.clientMutationId,
              offeredById: principal.id,
              offeredByName: principal.displayName,
              offeredByRole: principal.roles[0] ?? null,
            },
          });
          await tx.platformAuditEvent.create({
            data: {
              ...actorFields(principal),
              action: 'INCIDENT_HELP_OFFERED',
              targetId: incident.id,
              districtId: incident.districtId,
              detail: `${society.nameEn}: ${need}`,
            },
          });
          return offer;
        }),
      );
    } catch (error) {
      const cause = (error as { cause?: unknown }).cause ?? error;
      if (isUniqueViolation(cause) || error instanceof ConflictException) {
        const raced = await this.helpOfferReplay(id, input, principal);
        if (raced) return raced;
      }
      throw error;
    }
    await this.notify(
      () =>
        this.audience({
          districtIds: incident.areaDistrictIds,
          societyIds: [],
          includeHq: true,
        }),
      principal,
      {
        title: `Help offered: ${incident.title}`,
        body: `${society.nameEn} offered help${request ? ` with "${request.title}"` : ''}.`,
        linkPath: `/emergencies/${incident.id}`,
      },
      incident.id,
    );
    const [offer] = await this.helpOffers(incident.id, { id: created.id });
    return { ...offer!, replayed: false };
  }

  private async helpOfferReplay(
    id: string,
    input: HelpOfferDto,
    principal: Principal,
  ) {
    const replay = await executeDatabaseOperation(() =>
      this.prisma.emergencyHelpOffer.findUnique({
        where: {
          offeredById_clientMutationId: {
            offeredById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
      }),
    );
    if (!replay) return null;
    if (
      !sameId(replay.incidentId, id) ||
      !sameId(replay.actionId, input.requestId) ||
      (!input.requestId && replay.need !== input.need) ||
      replay.quantity !== (input.quantity ?? null) ||
      (input.unit != null && replay.unit !== input.unit) ||
      replay.note !== (input.note ?? '')
    ) {
      throw new ConflictException('This offer ID was already used');
    }
    const [offer] = await this.helpOffers(replay.incidentId, { id: replay.id });
    return { ...offer!, replayed: true };
  }

  /** V5 D30, IR02, M48: the societies the user may report for, and every district. */
  async reportOptions(principal: Principal, search?: string) {
    const acting = actingScope(principal);
    const term = search?.trim();
    const [societies, districts] = await executeDatabaseOperation(() =>
      Promise.all([
        isEmptyScope(acting)
          ? Promise.resolve([])
          : this.prisma.society.findMany({
              where: {
                status: 'ACTIVE',
                ...societyScopeFilter(acting),
                ...(term
                  ? {
                      AND: [
                        {
                          OR: [
                            {
                              nameEn: {
                                contains: term,
                                mode: 'insensitive' as const,
                              },
                            },
                            {
                              societyCode: {
                                contains: term,
                                mode: 'insensitive' as const,
                              },
                            },
                          ],
                        },
                      ],
                    }
                  : {}),
              },
              select: societyRefSelect,
              orderBy: [{ nameEn: 'asc' }, { id: 'asc' }],
              take: 100,
            }),
        this.prisma.district.findMany({
          select: { id: true, nameEn: true },
          orderBy: { nameEn: 'asc' },
        }),
      ]),
    );
    return {
      societies: societies.map((s) => ({
        ...societyRef(s),
        districtId: s.districtId,
      })),
      districts: districts.map((d) => ({ id: d.id, name: d.nameEn })),
    };
  }

  /** V5 D30, IR02, M48: anyone may open an incident for a society they act for. */
  async open(input: OpenIncidentDto, principal: Principal) {
    const now = new Date();
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({
        where: { id: input.reportingSocietyId },
        select: { ...societyRefSelect, status: true },
      }),
    );
    if (!society) throw new NotFoundException('Society not found');
    if (!coversSociety(actingScope(principal), society)) {
      throw new ForbiddenException(
        'You can report an incident only for a society you look after',
      );
    }
    const districtIds = [
      ...new Set([society.districtId, ...input.districtIds]),
    ];
    const districts = await executeDatabaseOperation(() =>
      this.prisma.district.findMany({
        where: { id: { in: districtIds } },
        select: { id: true, nameEn: true },
      }),
    );
    if (districts.length !== districtIds.length) {
      throw new BadRequestException('Choose districts from the list');
    }
    const startedAt = new Date(input.startedAt);
    const problem = startedAtProblem(startedAt, now);
    if (problem) throw new BadRequestException(problem);
    const dueAt = input.assessmentsDueAt
      ? new Date(input.assessmentsDueAt)
      : new Date(startedAt.getTime() + DEFAULT_ASSESSMENT_WINDOW_MS);
    if (dueAt <= startedAt) {
      throw new BadRequestException(
        'Assessments must be due after the incident started',
      );
    }
    const names = new Map(districts.map((d) => [d.id, d.nameEn]));
    const areaNames = districtIds.map((id) => names.get(id)!);
    const incident = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const created = await tx.emergencyIncident.create({
          data: {
            districtId: society.districtId,
            areaDistrictIds: districtIds,
            reportingSocietyId: society.id,
            title: input.title ?? defaultIncidentTitle(input.type, areaNames),
            type: input.type,
            description: input.description ?? '',
            message: input.message ?? '',
            location: areaNames.join(', ').slice(0, 200),
            createdById: principal.id,
            createdByName: principal.displayName,
            createdByRole: principal.roles[0] ?? null,
            startedAt,
            assessmentsDueAt: dueAt,
          },
          include: incidentInclude,
        });
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_OPENED',
            targetId: created.id,
            societyId: society.id,
            districtId: society.districtId,
            detail: incidentReference(
              created.referenceNumber,
              created.activatedAt,
            ),
          },
        });
        return created;
      }),
    );
    await this.notify(
      () => this.audience({ districtIds, includeHq: true }),
      principal,
      {
        dedupeKey: notificationKey.incidentOpened(incident.id),
        title: `New incident: ${incident.title}`,
        body: `Opened by ${principal.displayName} (${society.nameEn}). ${areaNames.join(' and ')}. Send a rapid assessment by ${sriLankaTime(dueAt)}${incident.message ? ` ${incident.message}` : ''}`,
        linkPath: `/emergencies/${incident.id}`,
      },
      incident.id,
    );
    return (await this.summaries([incident]))[0]!;
  }

  /** V5 D31 / IR01: the live incident for the user's scope. */
  async details(id: string, principal: Principal) {
    const now = new Date();
    const scope = viewingScope(principal, now);
    const incident = await this.visibleIncident(id, scope);
    const area = incident.areaDistrictIds;
    const acting = actingScope(principal);
    const isActive = incident.status !== 'CLOSED';
    const [
      [summary],
      totals,
      recent,
      actions,
      history,
      reports,
      assessable,
      canAct,
    ] = await Promise.all([
      this.summaries([incident]),
      this.totals(incident.id, area),
      this.repository.societyRows({
        incidentId: incident.id,
        areaDistrictIds: area,
        scope,
        state: 'ALL',
        limit: 5,
        offset: 0,
      }),
      this.actions(incident.id, principal, scope),
      this.history(incident.id, scope),
      executeDatabaseOperation(() =>
        this.prisma.emergencySituationReport.findMany({
          where: { incidentId: incident.id, number: { not: null } },
          orderBy: { number: 'desc' },
          take: 50,
        }),
      ),
      isActive
        ? executeDatabaseOperation(() =>
            this.prisma.society.findMany({
              where: {
                districtId: { in: area },
                status: 'ACTIVE',
                ...societyScopeFilter(acting),
              },
              select: societyRefSelect,
              orderBy: [{ nameEn: 'asc' }, { id: 'asc' }],
              take: 500,
            }),
          )
        : Promise.resolve([]),
      this.coversArea(acting, area),
    ]);
    const helpOffers = await this.helpOffers(
      incident.id,
      scope.national ? {} : { helperSociety: societyScopeFilter(scope) },
    );
    return {
      incident: summary!,
      permissions: {
        canAssess: isActive && assessable.length > 0,
        canClose: isActive && canAct,
        canAssign: isActive && canCoordinate(principal),
        canReport: canCoordinate(principal),
      },
      totals,
      recentAssessments: recent
        .filter((row) => row.lastReceivedAt)
        .map((row) => this.toRow(row, acting, isActive)),
      actions,
      history,
      reports: reports.map((report) => ({
        id: report.id,
        number: report.number!,
        asOf: (report.asOf ?? report.createdAt).toISOString(),
        createdBy: report.createdByName,
      })),
      assessableSocieties: assessable.map(societyRef),
      lastReminderAt: incident.lastReminderAt?.toISOString() ?? null,
      helpOffers,
    };
  }

  /** V5 D31 "All 96": the area's societies in the user's scope, a page at a time. */
  async societies(
    id: string,
    query: SocietyListQueryDto,
    principal: Principal,
  ) {
    const scope = viewingScope(principal);
    const incident = await this.visibleIncident(id, scope);
    const rows = await this.repository.societyRows({
      incidentId: incident.id,
      areaDistrictIds: incident.areaDistrictIds,
      scope,
      state: query.state,
      limit: query.pageSize,
      offset: (query.page - 1) * query.pageSize,
    });
    const totalItems = rows[0]?.total ?? 0;
    return {
      data: rows.map((row) =>
        this.toRow(row, actingScope(principal), incident.status !== 'CLOSED'),
      ),
      meta: {
        page: query.page,
        pageSize: query.pageSize,
        totalItems,
        totalPages: Math.ceil(totalItems / query.pageSize),
      },
    };
  }

  /** V5 M43 and the phone home: one society's state and its sent updates. */
  async society(id: string, societyId: string, principal: Principal) {
    const scope = viewingScope(principal);
    const incident = await this.visibleIncident(id, scope);
    const [row] = await this.repository.societyRows({
      incidentId: incident.id,
      areaDistrictIds: incident.areaDistrictIds,
      scope,
      state: 'ALL',
      societyIds: [societyId],
      limit: 1,
      offset: 0,
    });
    if (!row) throw new NotFoundException('Society not found');
    const updates = await executeDatabaseOperation(() =>
      this.prisma.emergencyAssessment.findMany({
        where: { incidentId: incident.id, societyId, status: 'SUBMITTED' },
        orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
        take: 200,
        select: {
          id: true,
          createdAt: true,
          createdByName: true,
          impact: true,
          _count: {
            select: { evidence: { where: { uploadedAt: { not: null } } } },
          },
        },
      }),
    );
    const [summary] = await this.summaries([incident]);
    return {
      incident: summary!,
      row: this.toRow(
        row,
        actingScope(principal),
        incident.status !== 'CLOSED',
      ),
      updates: updates
        .map((update, index) => ({
          id: update.id,
          number: index + 1,
          sentAt: update.createdAt.toISOString(),
          sentBy: update.createdByName,
          impact: update.impact,
          photos: update._count.evidence,
        }))
        .reverse(),
    };
  }

  /**
   * V5 M41–M43, IR03: a rapid assessment, sent online. Each send is a new
   * update; the latest one counts. A retry with the same clientMutationId
   * returns the update already received.
   */
  async sendAssessment(
    id: string,
    input: SendAssessmentDto,
    principal: Principal,
  ) {
    // Issue #125: the phone retries saved assessments after a lost response.
    // The replay is looked up first, among this user's own sends only, so an
    // assessment already received is confirmed even if the incident has since
    // closed or the user's temporary district access has ended.
    const replay = await this.assessmentReplay(id, input, principal);
    if (replay) return replay;
    const incident = await this.visibleIncident(id, viewingScope(principal));
    this.assertActive(incident);
    const society = await this.areaSociety(input.societyId, incident);
    if (!coversSociety(actingScope(principal), society)) {
      throw new ForbiddenException(
        'You can send an assessment only for a society you look after',
      );
    }
    let record;
    try {
      record = await this.recordAssessment(incident, society, input, principal);
    } catch (error) {
      // Two sends of the same assessment arrived together and the other one
      // was recorded first: confirm that one instead of failing this retry.
      const cause = (error as { cause?: unknown }).cause ?? error;
      if (isUniqueViolation(cause)) {
        const raced = await this.assessmentReplay(id, input, principal);
        if (raced) return raced;
      }
      throw error;
    }
    return {
      id: record.id,
      sentAt: record.createdAt.toISOString(),
      replayed: false,
    };
  }

  /** The assessment this user already sent with this clientMutationId. */
  private async assessmentReplay(
    id: string,
    input: SendAssessmentDto,
    principal: Principal,
  ) {
    const replay = await executeDatabaseOperation(() =>
      this.prisma.emergencyAssessment.findUnique({
        where: {
          createdById_clientMutationId: {
            createdById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
      }),
    );
    if (!replay) return null;
    if (
      !sameId(replay.incidentId, id) ||
      !sameId(replay.societyId, input.societyId)
    ) {
      throw new ConflictException(
        'This assessment ID was already used for another society',
      );
    }
    return {
      id: replay.id,
      sentAt: replay.createdAt.toISOString(),
      replayed: true,
    };
  }

  private recordAssessment(
    incident: Awaited<ReturnType<EmergenciesService['visibleIncident']>>,
    society: Awaited<ReturnType<EmergenciesService['areaSociety']>>,
    input: SendAssessmentDto,
    principal: Principal,
  ) {
    return executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const created = await tx.emergencyAssessment.create({
          data: {
            incidentId: incident.id,
            societyId: society.id,
            clientMutationId: input.clientMutationId,
            status: 'SUBMITTED',
            observedAt: new Date(),
            impact: input.impact,
            householdsAffected: input.families,
            peopleAffected: input.people,
            housesFullyDamaged: input.housesFully,
            housesPartlyDamaged: input.housesPartly,
            injured: input.injured,
            displacedPeople: input.displaced,
            roadAccess: input.roadAccess,
            needs: input.needs,
            notes: input.note,
            confirmedWithPresident: input.confirmedWithPresident,
            createdById: principal.id,
            createdByName: principal.displayName,
          },
        });
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_ASSESSMENT_SENT',
            targetId: incident.id,
            societyId: society.id,
            districtId: society.districtId,
            detail: incidentReference(
              incident.referenceNumber,
              incident.activatedAt,
            ),
          },
        });
        return created;
      }),
    );
  }

  /** V5 IR04, M49: close an incident. Records who closed it and when. */
  async close(id: string, principal: Principal) {
    const incident = await this.visibleIncident(id, viewingScope(principal));
    this.assertActive(incident);
    if (
      !(await this.coversArea(actingScope(principal), incident.areaDistrictIds))
    ) {
      throw new ForbiddenException(
        'You can close an incident only when it covers a society you look after',
      );
    }
    const closedAt = new Date();
    const closed = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const changed = await tx.emergencyIncident.updateMany({
          where: { id, status: { not: 'CLOSED' } },
          data: {
            status: 'CLOSED',
            closedAt,
            closedById: principal.id,
            closedByName: principal.displayName,
            closedByRole: principal.roles[0] ?? null,
          },
        });
        if (changed.count === 0) {
          throw new ConflictException('This incident is already closed');
        }
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_CLOSED',
            targetId: id,
            districtId: incident.districtId,
            detail: incidentReference(
              incident.referenceNumber,
              incident.activatedAt,
            ),
          },
        });
        return tx.emergencyIncident.findUniqueOrThrow({
          where: { id },
          include: incidentInclude,
        });
      }),
    );
    await this.notify(
      () =>
        this.audience({
          districtIds: incident.areaDistrictIds,
          includeHq: true,
        }),
      principal,
      {
        dedupeKey: notificationKey.incidentClosed(id),
        title: `Incident closed: ${incident.title}`,
        body: `Closed by ${principal.displayName} (${ROLE_NAMES[principal.roles[0] ?? ''] ?? 'staff'}) on ${sriLankaTime(closedAt)}`,
        linkPath: `/emergencies/${id}`,
      },
      id,
    );
    return (await this.summaries([closed]))[0]!;
  }

  /** V5 D31 "Reminder sent": HQ tells the societies that have not sent an assessment. */
  async remind(id: string, principal: Principal) {
    this.assertCoordinator(principal);
    const incident = await this.visibleIncident(id, viewingScope(principal));
    this.assertActive(incident);
    const missing = await this.repository.notAssessedSocieties(
      incident.id,
      incident.areaDistrictIds,
    );
    const now = new Date();
    // Issue #277 (event 7): a second tap within a minute sends nothing. One
    // update claims the reminder only when none was sent in that time, so two
    // requests arriving together cannot both pass.
    const claimed = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const taken = await tx.emergencyIncident.updateMany({
          where: {
            id,
            OR: [
              { lastReminderAt: null },
              {
                lastReminderAt: {
                  lt: new Date(now.getTime() - REMINDER_SPACING_MS),
                },
              },
            ],
          },
          data: { lastReminderAt: now },
        });
        if (taken.count === 0) return false;
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_REMINDER_SENT',
            targetId: id,
            detail: `${missing.length} societies`,
          },
        });
        return true;
      }),
    );
    if (!claimed) {
      const latest = await executeDatabaseOperation(() =>
        this.prisma.emergencyIncident.findUnique({
          where: { id },
          select: { lastReminderAt: true },
        }),
      );
      return {
        societies: missing.length,
        notified: 0,
        sentAt: (latest?.lastReminderAt ?? now).toISOString(),
        repeated: true,
      };
    }
    const notified = missing.length
      ? await this.notify(
          () =>
            this.audience({
              societyIds: missing.map((s) => s.id),
              districtIds: [...new Set(missing.map((s) => s.districtId))],
            }),
          principal,
          {
            dedupeKey: notificationKey.incidentReminder(id, now),
            title: `Assessment due: ${incident.title}`,
            body: incident.assessmentsDueAt
              ? `Send a rapid assessment for your society by ${sriLankaTime(incident.assessmentsDueAt)}`
              : 'Send a rapid assessment for your society.',
            linkPath: `/emergencies/${id}`,
          },
          id,
        )
      : 0;
    return {
      societies: missing.length,
      notified,
      sentAt: now.toISOString(),
      repeated: false,
    };
  }

  /** V5 D32: HQ records a need for a society in the area. */
  async createAction(id: string, input: CreateActionDto, principal: Principal) {
    this.assertCoordinator(principal);
    const incident = await this.visibleIncident(id, viewingScope(principal));
    const replay = await executeDatabaseOperation(() =>
      this.prisma.emergencyResponseAction.findUnique({
        where: {
          createdById_clientMutationId: {
            createdById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
      }),
    );
    if (replay) {
      if (replay.incidentId !== incident.id) {
        throw new ConflictException('This action ID was already used');
      }
      return { id: replay.id, replayed: true };
    }
    this.assertActive(incident);
    const society = await this.areaSociety(input.societyId, incident);
    const action = await executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        const created = await tx.emergencyResponseAction.create({
          data: {
            incidentId: incident.id,
            societyId: society.id,
            clientMutationId: input.clientMutationId,
            need: input.need,
            title: input.title,
            quantity: input.quantity,
            unit: input.unit,
            dueAt: input.dueAt ? new Date(input.dueAt) : null,
            createdById: principal.id,
            createdByName: principal.displayName,
          },
        });
        await tx.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_NEED_ADDED',
            targetId: incident.id,
            societyId: society.id,
            districtId: society.districtId,
            detail: `${input.title} · ${input.quantity}${input.unit ? ` ${input.unit}` : ''}`,
          },
        });
        return created;
      }),
    );
    return { id: action.id, replayed: false };
  }

  /** V5 D32: societies HQ could ask to help, nearest unaffected ones first. */
  async helpingCandidates(actionId: string, principal: Principal) {
    this.assertCoordinator(principal);
    const action = await this.findAction(actionId, principal);
    const target = action.society;
    if (!target) return [];
    const societies = await executeDatabaseOperation(() =>
      this.prisma.society.findMany({
        where: {
          status: 'ACTIVE',
          districtId: {
            in: [
              ...new Set([
                target.districtId,
                ...action.incident.areaDistrictIds,
              ]),
            ],
          },
        },
        select: { ...societyRefSelect, latitude: true, longitude: true },
        take: 500,
      }),
    );
    const latest = await executeDatabaseOperation(() =>
      this.prisma.emergencyAssessment.findMany({
        where: {
          incidentId: action.incidentId,
          status: 'SUBMITTED',
          societyId: { in: societies.map((s) => s.id) },
        },
        orderBy: { createdAt: 'desc' },
        select: { societyId: true, impact: true },
        take: 2000,
      }),
    );
    const impactOf = new Map<string, string>();
    for (const row of latest) {
      if (!impactOf.has(row.societyId)) impactOf.set(row.societyId, row.impact);
    }
    const rank = (state: string) =>
      state === 'SAFE' ? 0 : state === 'NOT_ASSESSED' ? 1 : 2;
    return societies
      .filter((s) => s.id !== target.id)
      .map((s) => ({
        society: societyRef(s),
        state: impactOf.get(s.id) ?? 'NOT_ASSESSED',
        distanceKm: distanceKm(target, s),
      }))
      .sort(
        (a, b) =>
          rank(a.state) - rank(b.state) ||
          (a.distanceKm ?? Infinity) - (b.distanceKm ?? Infinity) ||
          a.society.name.localeCompare(b.society.name),
      )
      .slice(0, 30);
  }

  /** V5 D32: HQ assigns the societies that will help with a need. */
  async assignHelpers(
    actionId: string,
    input: AssignHelpersDto,
    principal: Principal,
  ) {
    this.assertCoordinator(principal);
    const action = await this.findAction(actionId, principal);
    this.assertActive(action.incident);
    const ids = input.helpers.map((h) => h.societyId);
    if (new Set(ids).size !== ids.length) {
      throw new BadRequestException('Choose each helping society once');
    }
    const helpers = await executeDatabaseOperation(() =>
      this.prisma.society.findMany({
        where: { id: { in: ids }, status: 'ACTIVE' },
        select: societyRefSelect,
      }),
    );
    if (helpers.length !== ids.length) {
      throw new BadRequestException('Choose active societies to help');
    }
    const dueAt = new Date(input.dueAt);
    try {
      await executeDatabaseOperation(() =>
        this.prisma.$transaction(async (tx) => {
          await tx.emergencyActionHelper.createMany({
            data: input.helpers.map((h) => ({
              actionId,
              helperSocietyId: h.societyId,
              quantity: h.quantity,
              note: input.note ?? '',
              assignedById: principal.id,
              assignedByName: principal.displayName,
            })),
          });
          await tx.emergencyResponseAction.update({
            where: { id: actionId },
            data: { dueAt },
          });
          await tx.platformAuditEvent.create({
            data: {
              ...actorFields(principal),
              action: 'INCIDENT_HELPERS_ASSIGNED',
              targetId: action.incidentId,
              societyId: action.societyId,
              districtId: action.society?.districtId ?? null,
              detail:
                `${action.title} · ${helpers.map((h) => h.nameEn).join(', ')}`.slice(
                  0,
                  2000,
                ),
            },
          });
        }),
      );
    } catch (error) {
      const cause = (error as { cause?: unknown }).cause ?? error;
      if (isUniqueViolation(cause)) {
        throw new ConflictException(
          'One of these societies is already helping with this need',
        );
      }
      throw error;
    }
    const forName = action.society?.nameEn ?? 'the society in need';
    await this.notify(
      () =>
        this.audience({
          societyIds: [...ids, ...(action.societyId ? [action.societyId] : [])],
          districtIds: [
            ...new Set([
              ...helpers.map((h) => h.districtId),
              ...(action.society ? [action.society.districtId] : []),
            ]),
          ],
        }),
      principal,
      {
        dedupeKey: notificationKey.helpersAssigned(
          action.incidentId,
          action.id,
          helpers.map((h) => h.id),
        ),
        title: `Helpers assigned: ${action.title} for ${forName}`,
        body: `${helpers.map((h) => h.nameEn).join(', ')} will help. Deliver by ${sriLankaTime(dueAt)}${input.note ? ` ${input.note}` : ''}`,
        linkPath: `/emergencies/${action.incidentId}?tab=actions`,
      },
      action.incidentId,
    );
    return { assigned: helpers.length };
  }

  /** V5 M46: the helping society (or HQ) records how much it has delivered. */
  async updateDelivery(
    helperId: string,
    input: UpdateDeliveryDto,
    principal: Principal,
  ) {
    const helper = await this.findHelper(helperId, principal);
    this.assertActive(helper.action.incident);
    if (!this.canUpdateHelper(principal, helper.helperSociety)) {
      throw new ForbiddenException(
        'Only the helping society and HQ can update this delivery',
      );
    }
    if (input.deliveredQuantity > helper.quantity) {
      throw new BadRequestException(
        `Delivered so far cannot be more than ${helper.quantity}`,
      );
    }
    if (input.status === 'DELIVERED' && !input.deliveredOn) {
      throw new BadRequestException('Enter the date it was delivered');
    }
    await executeDatabaseOperation(() =>
      this.prisma.$transaction([
        this.prisma.emergencyActionHelper.update({
          where: { id: helperId },
          data: {
            status: input.status,
            deliveredQuantity: input.deliveredQuantity,
            deliveredOn: input.deliveredOn
              ? new Date(`${input.deliveredOn}T00:00:00Z`)
              : null,
            deliveryNote: input.note ?? helper.deliveryNote,
            updatedById: principal.id,
            updatedByName: principal.displayName,
          },
        }),
        this.prisma.platformAuditEvent.create({
          data: {
            ...actorFields(principal),
            action: 'INCIDENT_DELIVERY_UPDATED',
            targetId: helper.action.incidentId,
            societyId: helper.helperSocietyId,
            districtId: helper.helperSociety.districtId,
            detail: `${helper.action.title} · ${input.deliveredQuantity} of ${helper.quantity}`,
          },
        }),
      ]),
    );
    return { id: helperId, status: input.status };
  }

  /** V5 D33: HQ makes a numbered situation report from the latest data. */
  async createReport(id: string, input: CreateReportDto, principal: Principal) {
    this.assertCoordinator(principal);
    const incident = await this.visibleIncident(id, viewingScope(principal));
    const replay = await executeDatabaseOperation(() =>
      this.prisma.emergencySituationReport.findUnique({
        where: {
          createdById_clientMutationId: {
            createdById: principal.id,
            clientMutationId: input.clientMutationId,
          },
        },
      }),
    );
    if (replay) return { id: replay.id, number: replay.number, replayed: true };
    const snapshot = await this.snapshot(incident);
    const asOf = new Date();
    // Two HQ users refreshing at once: the second takes the next number.
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        const report = await executeDatabaseOperation(() =>
          this.prisma.$transaction(async (tx) => {
            const last = await tx.emergencySituationReport.aggregate({
              where: { incidentId: id },
              _max: { number: true },
            });
            const created = await tx.emergencySituationReport.create({
              data: {
                incidentId: id,
                clientMutationId: input.clientMutationId,
                status: 'SUBMITTED',
                number: (last._max.number ?? 0) + 1,
                asOf,
                snapshot: snapshot as unknown as Prisma.InputJsonValue,
                summary: input.summary,
                createdById: principal.id,
                createdByName: principal.displayName,
              },
            });
            await tx.platformAuditEvent.create({
              data: {
                ...actorFields(principal),
                action: 'INCIDENT_REPORT_CREATED',
                targetId: id,
                detail: `Situation report no. ${created.number}`,
              },
            });
            return created;
          }),
        );
        return { id: report.id, number: report.number, replayed: false };
      } catch (error) {
        const cause = (error as { cause?: unknown }).cause ?? error;
        if (!isUniqueViolation(cause) || attempt === 2) throw error;
      }
    }
    throw new ConflictException('Try making the report again');
  }

  /** V5 D33, M47: a situation report, for anyone who can see the incident. */
  async report(reportId: string, principal: Principal) {
    const report = await executeDatabaseOperation(() =>
      this.prisma.emergencySituationReport.findUnique({
        where: { id: reportId },
      }),
    );
    if (!report || report.number == null || !report.snapshot) {
      throw new NotFoundException('Situation report not found');
    }
    const incident = await this.visibleIncident(
      report.incidentId,
      viewingScope(principal),
    );
    const [summary] = await this.summaries([incident]);
    return {
      id: report.id,
      number: report.number,
      asOf: (report.asOf ?? report.createdAt).toISOString(),
      createdBy: report.createdByName,
      incident: summary!,
      summary: report.summary,
      snapshot: report.snapshot,
    };
  }

  /** A pre-signed upload for a photo or PDF with an assessment (M41). */
  async assessmentEvidence(
    assessmentId: string,
    input: CreateEvidenceDto,
    principal: Principal,
  ) {
    const confirmed = await this.completedUpload(input, principal, {
      assessmentId,
    });
    if (confirmed) return confirmed;
    const assessment = await executeDatabaseOperation(() =>
      this.prisma.emergencyAssessment.findUnique({
        where: { id: assessmentId },
        include: {
          incident: { include: incidentInclude },
          society: { select: { id: true, districtId: true } },
          _count: { select: { evidence: true } },
        },
      }),
    );
    if (
      !assessment ||
      !(await this.canSee(viewingScope(principal), assessment.incident))
    ) {
      throw new NotFoundException('Assessment not found');
    }
    this.assertActive(assessment.incident);
    if (
      assessment.createdById !== principal.id &&
      !coversSociety(actingScope(principal), assessment.society)
    ) {
      throw new ForbiddenException(
        'Only people who look after this society can add photos',
      );
    }
    return this.createEvidence(input, principal, {
      incidentId: assessment.incidentId,
      societyId: assessment.societyId,
      assessmentId,
      kind: 'assessments',
      count: assessment._count.evidence,
      limitMessage: `An assessment can have at most ${MAX_EVIDENCE_PER_RECORD} photos`,
    });
  }

  /** A pre-signed upload for a delivery photo (M46). */
  async deliveryEvidence(
    helperId: string,
    input: CreateEvidenceDto,
    principal: Principal,
  ) {
    const confirmed = await this.completedUpload(input, principal, {
      helperId,
    });
    if (confirmed) return confirmed;
    const helper = await this.findHelper(helperId, principal);
    this.assertActive(helper.action.incident);
    if (!this.canUpdateHelper(principal, helper.helperSociety)) {
      throw new ForbiddenException(
        'Only the helping society and HQ can add delivery photos',
      );
    }
    return this.createEvidence(input, principal, {
      incidentId: helper.action.incidentId,
      societyId: helper.helperSocietyId,
      helperId,
      kind: 'deliveries',
      count: helper._count.evidence,
      limitMessage: `A delivery can have at most ${MAX_EVIDENCE_PER_RECORD} photos`,
    });
  }

  /** Confirms the file reached storage with the declared size. */
  async completeEvidence(evidenceId: string, principal: Principal) {
    const evidence = await executeDatabaseOperation(() =>
      this.prisma.emergencyEvidence.findUnique({ where: { id: evidenceId } }),
    );
    if (!evidence || evidence.uploadedById !== principal.id) {
      throw new NotFoundException('Photo not found');
    }
    // Issue #125: completing again (a retry after a lost answer, or two
    // retries at once) confirms the photo. The stored file is not checked or
    // touched again.
    if (evidence.uploadedAt) return { id: evidenceId, uploaded: true };
    const stored = await this.withStorage(() =>
      this.storage.getObjectInfo(evidence.storageKey),
    );
    if (!stored)
      throw new ConflictException('The file has not been uploaded yet');
    if (stored.sizeBytes !== evidence.sizeBytes) {
      throw new ConflictException('The uploaded file size does not match');
    }
    await executeDatabaseOperation(() =>
      this.prisma.emergencyEvidence.update({
        where: { id: evidenceId },
        data: { uploadedAt: new Date() },
      }),
    );
    return { id: evidenceId, uploaded: true };
  }

  /** A short-lived download link, for people who can see the society. */
  async downloadEvidence(evidenceId: string, principal: Principal) {
    const evidence = await executeDatabaseOperation(() =>
      this.prisma.emergencyEvidence.findUnique({
        where: { id: evidenceId },
        include: {
          incident: { include: incidentInclude },
          society: { select: { id: true, districtId: true } },
        },
      }),
    );
    const scope = viewingScope(principal);
    if (
      !evidence ||
      !evidence.uploadedAt ||
      !coversSociety(scope, evidence.society) ||
      !(await this.canSee(scope, evidence.incident))
    ) {
      throw new NotFoundException('Photo not found');
    }
    const extension =
      ALLOWED_CONTENT_TYPES[
        evidence.contentType as keyof typeof ALLOWED_CONTENT_TYPES
      ]?.[0] ?? '';
    return this.withStorage(() =>
      this.storage.createDownloadRequest({
        key: evidence.storageKey,
        fileName: `incident-photo-${evidence.id.slice(0, 8)}${extension}`,
        contentType: evidence.contentType,
      }),
    );
  }

  // ---------------------------------------------------------------------------

  private async createEvidence(
    input: CreateEvidenceDto,
    principal: Principal,
    target: {
      incidentId: string;
      societyId: string;
      assessmentId?: string;
      helperId?: string;
      kind: 'assessments' | 'deliveries';
      /** Evidence records the assessment or delivery already has. */
      count: number;
      limitMessage: string;
    },
  ) {
    const maxBytes = maxUploadBytes(
      this.config.get<string>('DOCUMENT_MAX_UPLOAD_BYTES'),
    );
    if (input.sizeBytes > maxBytes) {
      throw new BadRequestException(
        `The file is larger than ${Math.round(maxBytes / 1_000_000)} MB. Choose a smaller PDF or photo.`,
      );
    }
    // Issue #125: a retry carries the phone's id for the photo. The record
    // with that id is resumed with a new upload link, or confirmed when it
    // was already completed, so a retry never uses up another place.
    if (input.clientUploadId) {
      const existing = await this.uploadById(principal, input.clientUploadId);
      if (existing) return this.resumeUpload(existing, input, target);
    } else {
      // Released clients send no id. A retry of an upload that was cut off
      // is the same file again: it reuses that unfinished record, with a new
      // upload link.
      const pending = input.checksumSha256
        ? await executeDatabaseOperation(() =>
            this.prisma.emergencyEvidence.findFirst({
              where: {
                assessmentId: target.assessmentId ?? null,
                helperId: target.helperId ?? null,
                uploadedById: principal.id,
                uploadedAt: null,
                contentType: input.contentType,
                sizeBytes: input.sizeBytes,
                checksumSha256: input.checksumSha256,
              },
              orderBy: { createdAt: 'desc' },
            }),
          )
        : null;
      if (pending) return this.resumeUpload(pending, input, target);
    }
    // Two retries of the same photo can arrive together. If the other one
    // recorded it first, resume or confirm that record instead of refusing
    // this one, including when that record was the last of the 10 places.
    const raced = async () =>
      input.clientUploadId
        ? this.uploadById(principal, input.clientUploadId)
        : null;
    if (target.count >= MAX_EVIDENCE_PER_RECORD) {
      const existing = await raced();
      if (existing) return this.resumeUpload(existing, input, target);
      throw new BadRequestException(target.limitMessage);
    }
    let created;
    try {
      created = await this.recordEvidence(input, principal, target);
    } catch (error) {
      const cause = (error as { cause?: unknown }).cause ?? error;
      // A unique violation (same id recorded at the same moment) or the
      // locked count reaching the limit because that record took the place.
      if (isUniqueViolation(cause) || error instanceof BadRequestException) {
        const existing = await raced();
        if (existing) return this.resumeUpload(existing, input, target);
      }
      throw error;
    }
    return this.uploadFor(created);
  }

  /**
   * One new evidence record. The assessment or delivery is locked while its
   * photos are counted, so photos sent at the same moment cannot pass the
   * limit between the count and the insert.
   */
  private recordEvidence(
    input: CreateEvidenceDto,
    principal: Principal,
    target: {
      incidentId: string;
      societyId: string;
      assessmentId?: string;
      helperId?: string;
      kind: 'assessments' | 'deliveries';
      limitMessage: string;
    },
  ) {
    const id = randomUUID();
    // Keys hold only ids generated here, never names or other personal data.
    const storageKey = `incidents/${target.incidentId}/${target.kind}/${id}${ALLOWED_CONTENT_TYPES[input.contentType][0]}`;
    return executeDatabaseOperation(() =>
      this.prisma.$transaction(async (tx) => {
        if (target.assessmentId) {
          await tx.$queryRaw`SELECT 1 FROM "emergency_assessments" WHERE "id" = ${target.assessmentId}::uuid FOR UPDATE`;
        } else {
          await tx.$queryRaw`SELECT 1 FROM "emergency_action_helpers" WHERE "id" = ${target.helperId}::uuid FOR UPDATE`;
        }
        const count = await tx.emergencyEvidence.count({
          where: target.assessmentId
            ? { assessmentId: target.assessmentId }
            : { helperId: target.helperId },
        });
        if (count >= MAX_EVIDENCE_PER_RECORD) {
          throw new BadRequestException(target.limitMessage);
        }
        return tx.emergencyEvidence.create({
          data: {
            id,
            incidentId: target.incidentId,
            societyId: target.societyId,
            assessmentId: target.assessmentId ?? null,
            helperId: target.helperId ?? null,
            storageKey,
            contentType: input.contentType,
            sizeBytes: input.sizeBytes,
            checksumSha256: input.checksumSha256 ?? null,
            clientUploadId: input.clientUploadId ?? null,
            uploadedById: principal.id,
          },
        });
      }),
    );
  }

  /** This user's evidence record with the phone's id for one photo. */
  private uploadById(principal: Principal, clientUploadId: string) {
    return executeDatabaseOperation(() =>
      this.prisma.emergencyEvidence.findUnique({
        where: {
          uploadedById_clientUploadId: {
            uploadedById: principal.id,
            clientUploadId,
          },
        },
      }),
    );
  }

  /**
   * Issue #125: a retry of a photo this user already uploaded and completed
   * is confirmed before the incident's state and the user's current access
   * are checked, as an assessment replay is. The lookup is limited to the
   * user's own photos. A photo not completed yet goes through every check.
   */
  private async completedUpload(
    input: CreateEvidenceDto,
    principal: Principal,
    target: { assessmentId?: string; helperId?: string },
  ) {
    if (!input.clientUploadId) return null;
    const existing = await this.uploadById(principal, input.clientUploadId);
    if (!existing?.uploadedAt) return null;
    return this.resumeUpload(existing, input, target);
  }

  /**
   * The same photo again: confirmed when it was completed (no new upload
   * link, so the stored file is never replaced), otherwise a new upload link
   * for the same record and key.
   */
  private async resumeUpload(
    existing: EmergencyEvidence,
    input: CreateEvidenceDto,
    target: { assessmentId?: string; helperId?: string },
  ) {
    if (
      !sameId(existing.assessmentId, target.assessmentId) ||
      !sameId(existing.helperId, target.helperId) ||
      existing.contentType !== input.contentType ||
      existing.sizeBytes !== input.sizeBytes ||
      existing.checksumSha256 !== (input.checksumSha256 ?? null)
    ) {
      throw new ConflictException(
        'This photo ID was already used for a different photo',
      );
    }
    if (existing.uploadedAt) {
      return {
        evidence: {
          id: existing.id,
          contentType: existing.contentType,
          sizeBytes: existing.sizeBytes,
          uploaded: true as const,
        },
        upload: null,
      };
    }
    return this.uploadFor(existing);
  }

  /** A pre-signed upload for an unfinished evidence record. */
  private async uploadFor(evidence: EmergencyEvidence) {
    const upload = await this.withStorage(() =>
      this.storage.createUploadRequest({
        key: evidence.storageKey,
        contentType: evidence.contentType,
        sizeBytes: evidence.sizeBytes,
        ...(evidence.checksumSha256
          ? { checksumSha256: evidence.checksumSha256 }
          : {}),
      }),
    );
    return {
      evidence: {
        id: evidence.id,
        contentType: evidence.contentType,
        sizeBytes: evidence.sizeBytes,
        uploaded: false as const,
      },
      upload,
    };
  }

  /** Incidents whose area includes a society the scope covers. */
  /** The one society a Society Officer looks after (issue #276). */
  private async officerSociety(principal: Principal) {
    const society = principal.societyIds.length
      ? await executeDatabaseOperation(() =>
          this.prisma.society.findFirst({
            where: { id: { in: principal.societyIds }, status: 'ACTIVE' },
            select: societyRefSelect,
            orderBy: { id: 'asc' },
          }),
        )
      : null;
    if (!society) {
      throw new NotFoundException(
        'You are not assigned to a society yet. Ask your District Manager.',
      );
    }
    return society;
  }

  /** Incidents outside the officer's district are reported as not found. */
  private async nearbyIncident(id: string, society: { districtId: string }) {
    const incident = await executeDatabaseOperation(() =>
      this.prisma.emergencyIncident.findUnique({
        where: { id },
        include: incidentInclude,
      }),
    );
    if (!incident || !incident.areaDistrictIds.includes(society.districtId)) {
      throw new NotFoundException('Incident not found');
    }
    return incident;
  }

  /**
   * The client chose to share the affected society's primary contact with
   * helping societies. Only a contact with a phone number is shared, and only
   * the name, position and phone (no email or address).
   */
  private async affectedContact(incident: IncidentRecord) {
    const affected = incident.reportingSociety;
    if (!affected) return null;
    const contact = await executeDatabaseOperation(() =>
      this.prisma.societyContact.findFirst({
        where: {
          societyId: affected.id,
          isPrimary: true,
          phone: { not: null },
        },
        orderBy: [{ createdAt: 'asc' }, { id: 'asc' }],
        select: { fullName: true, position: true, phone: true },
      }),
    );
    if (!contact?.phone?.trim()) return null;
    return {
      society: societyRef(affected),
      name: contact.fullName,
      position: contact.position,
      phone: contact.phone.trim(),
    };
  }

  private async helpOffers(
    incidentId: string,
    where: Prisma.EmergencyHelpOfferWhereInput,
  ) {
    const rows = await executeDatabaseOperation(() =>
      this.prisma.emergencyHelpOffer.findMany({
        where: { incidentId, ...where },
        include: {
          helperSociety: { select: societyRefSelect },
          action: { select: { title: true } },
        },
        orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
        take: ACTION_LIMIT,
      }),
    );
    return rows.map((offer) => ({
      id: offer.id,
      society: societyRef(offer.helperSociety),
      need: offer.need,
      quantity: offer.quantity,
      unit: offer.unit,
      note: offer.note,
      requestId: offer.actionId,
      requestTitle: offer.action?.title ?? null,
      offeredBy: { name: offer.offeredByName, role: offer.offeredByRole },
      offeredAt: offer.createdAt.toISOString(),
    }));
  }

  private async visibleIncidentFilter(
    scope: EmergencyScope,
  ): Promise<Prisma.EmergencyIncidentWhereInput> {
    if (scope.national) return {};
    if (isEmptyScope(scope)) return { id: { in: [] } };
    const districts = await this.scopeDistricts(scope);
    return { areaDistrictIds: { hasSome: districts } };
  }

  /** The districts of a scope's own societies and districts. */
  private async scopeDistricts(
    scope: Exclude<EmergencyScope, { national: true }>,
  ) {
    const societies = scope.societyIds.length
      ? await executeDatabaseOperation(() =>
          this.prisma.society.findMany({
            where: { id: { in: scope.societyIds } },
            select: { districtId: true },
          }),
        )
      : [];
    return [
      ...new Set([...scope.districtIds, ...societies.map((s) => s.districtId)]),
    ];
  }

  private async coversArea(scope: EmergencyScope, area: string[]) {
    if (scope.national) return true;
    if (scope.districtIds.some((id) => area.includes(id))) return true;
    if (!scope.societyIds.length) return false;
    const count = await executeDatabaseOperation(() =>
      this.prisma.society.count({
        where: { id: { in: scope.societyIds }, districtId: { in: area } },
      }),
    );
    return count > 0;
  }

  private canSee(
    scope: EmergencyScope,
    incident: { areaDistrictIds: string[] },
  ) {
    return this.coversArea(scope, incident.areaDistrictIds);
  }

  /** Incidents outside the user's scope are reported as not found. */
  private async visibleIncident(id: string, scope: EmergencyScope) {
    const incident = await executeDatabaseOperation(() =>
      this.prisma.emergencyIncident.findUnique({
        where: { id },
        include: incidentInclude,
      }),
    );
    if (!incident || !(await this.canSee(scope, incident))) {
      throw new NotFoundException('Incident not found');
    }
    return incident;
  }

  private assertActive(incident: { status: string }) {
    if (incident.status === 'CLOSED') {
      throw new ConflictException('This incident is closed');
    }
  }

  private assertCoordinator(principal: Principal) {
    if (!canCoordinate(principal)) {
      throw new ForbiddenException(
        'Response actions and situation reports are decided by HQ',
      );
    }
  }

  /** A society in the incident area, or a 400 when it is outside it. */
  private async areaSociety(
    societyId: string,
    incident: { areaDistrictIds: string[] },
  ) {
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({
        where: { id: societyId },
        select: { id: true, districtId: true, nameEn: true, status: true },
      }),
    );
    if (
      !society ||
      society.status !== 'ACTIVE' ||
      !incident.areaDistrictIds.includes(society.districtId)
    ) {
      throw new BadRequestException('Choose a society in the incident area');
    }
    return society;
  }

  private async findAction(actionId: string, principal: Principal) {
    const action = await executeDatabaseOperation(() =>
      this.prisma.emergencyResponseAction.findUnique({
        where: { id: actionId },
        include: {
          incident: true,
          society: {
            select: {
              ...societyRefSelect,
              latitude: true,
              longitude: true,
            },
          },
        },
      }),
    );
    if (
      !action ||
      !(await this.canSee(viewingScope(principal), action.incident))
    ) {
      throw new NotFoundException('Response action not found');
    }
    return action;
  }

  private async findHelper(helperId: string, principal: Principal) {
    const helper = await executeDatabaseOperation(() =>
      this.prisma.emergencyActionHelper.findUnique({
        where: { id: helperId },
        include: {
          action: { include: { incident: true } },
          helperSociety: { select: { id: true, districtId: true } },
          _count: { select: { evidence: true } },
        },
      }),
    );
    const scope = viewingScope(principal);
    if (
      !helper ||
      !(await this.canSee(scope, helper.action.incident)) ||
      !(
        coversSociety(scope, helper.helperSociety) ||
        scope.national ||
        (helper.action.societyId != null &&
          (await this.coversSocietyId(scope, helper.action.societyId)))
      )
    ) {
      throw new NotFoundException('Response action not found');
    }
    return helper;
  }

  private async coversSocietyId(scope: EmergencyScope, societyId: string) {
    if (scope.national || scope.societyIds.includes(societyId)) return true;
    const society = await executeDatabaseOperation(() =>
      this.prisma.society.findUnique({
        where: { id: societyId },
        select: { id: true, districtId: true },
      }),
    );
    return !!society && coversSociety(scope, society);
  }

  private canUpdateHelper(
    principal: Principal,
    helperSociety: { id: string; districtId: string },
  ) {
    return coversSociety(actingScope(principal), helperSociety);
  }

  private async summaries(incidents: IncidentRecord[]) {
    if (!incidents.length) return [];
    const districtIds = [
      ...new Set(incidents.flatMap((i) => i.areaDistrictIds)),
    ];
    const [districts, perDistrict, assessed] = await Promise.all([
      executeDatabaseOperation(() =>
        this.prisma.district.findMany({
          where: { id: { in: districtIds } },
          select: { id: true, nameEn: true },
        }),
      ),
      this.repository.societiesPerDistrict(districtIds),
      this.repository.assessedPerIncident(incidents.map((i) => i.id)),
    ]);
    const names = new Map(districts.map((d) => [d.id, d.nameEn]));
    return incidents.map((incident) => ({
      id: incident.id,
      reference: incidentReference(
        incident.referenceNumber,
        incident.activatedAt,
      ),
      title: incident.title,
      type: incident.type,
      status: incident.status,
      description: incident.description,
      message: incident.message,
      areaDistricts: incident.areaDistrictIds.map((id) => ({
        id,
        name: names.get(id) ?? 'District',
      })),
      reportingSociety: incident.reportingSociety
        ? societyRef(incident.reportingSociety)
        : null,
      openedBy: { name: incident.createdByName, role: incident.createdByRole },
      startedAt: incident.startedAt.toISOString(),
      openedAt: incident.activatedAt.toISOString(),
      assessmentsDueAt: incident.assessmentsDueAt?.toISOString() ?? null,
      closedAt: incident.closedAt?.toISOString() ?? null,
      closedBy: incident.closedAt
        ? { name: incident.closedByName, role: incident.closedByRole }
        : null,
      societiesInArea: incident.areaDistrictIds.reduce(
        (sum, id) => sum + (perDistrict.get(id) ?? 0),
        0,
      ),
      assessed: assessed.get(incident.id) ?? 0,
    }));
  }

  private async totals(incidentId: string, area: string[]) {
    const [perDistrict, byDistrict, needs, actions, districts] =
      await Promise.all([
        this.repository.societiesPerDistrict(area),
        this.repository.districtTotals(incidentId),
        this.repository.needCounts(incidentId),
        this.repository.actionCounts(incidentId),
        executeDatabaseOperation(() =>
          this.prisma.district.findMany({
            where: { id: { in: area } },
            select: { id: true, nameEn: true },
          }),
        ),
      ]);
    const names = new Map(districts.map((d) => [d.id, d.nameEn]));
    const counted = new Map(byDistrict.map((row) => [row.districtId, row]));
    const rows = area.map((districtId) => {
      const row = counted.get(districtId);
      const inArea = perDistrict.get(districtId) ?? 0;
      return {
        districtId,
        name: names.get(districtId) ?? 'District',
        inArea,
        affected: row?.affected ?? 0,
        critical: row?.critical ?? 0,
        families: row?.families ?? 0,
        people: row?.people ?? 0,
        housesFully: row?.housesFully ?? 0,
        housesPartly: row?.housesPartly ?? 0,
        notAssessed: Math.max(0, inArea - (row?.assessed ?? 0)),
      };
    });
    const sum = (key: keyof (typeof rows)[number]) =>
      rows.reduce((total, row) => total + (row[key] as number), 0);
    const societiesInArea = sum('inArea');
    const notAssessed = sum('notAssessed');
    return {
      societiesInArea,
      assessed: societiesInArea - notAssessed,
      notAssessed,
      affected: sum('affected'),
      critical: sum('critical'),
      families: sum('families'),
      people: sum('people'),
      housesFully: sum('housesFully'),
      housesPartly: sum('housesPartly'),
      actions: actions.total,
      actionsDelivered: actions.delivered,
      byDistrict: rows,
      needs,
    };
  }

  private toRow(
    row: SocietyRowRecord,
    acting: EmergencyScope,
    isActive: boolean,
  ) {
    return {
      society: {
        id: row.id,
        name: row.name,
        code: row.code,
        districtName: row.districtName,
      },
      state: row.impact ?? 'NOT_ASSESSED',
      families: row.families,
      people: row.people,
      housesFully: row.housesFully,
      housesPartly: row.housesPartly,
      injured: row.injured,
      displaced: row.displaced,
      roadAccess: row.roadAccess,
      needs: row.needs ?? [],
      lastReceivedAt: row.lastReceivedAt?.toISOString() ?? null,
      updates: row.updates,
      photos: row.photos,
      canAssess:
        isActive &&
        coversSociety(acting, { id: row.id, districtId: row.districtId }),
    };
  }

  /** Response actions about the user's societies (as the society in need or a helper). */
  private async actions(
    incidentId: string,
    principal: Principal,
    scope: EmergencyScope,
  ) {
    const filter = societyScopeFilter(scope);
    const rows = await executeDatabaseOperation(() =>
      this.prisma.emergencyResponseAction.findMany({
        where: {
          incidentId,
          ...(scope.national
            ? {}
            : {
                OR: [
                  { society: filter },
                  { helpers: { some: { helperSociety: filter } } },
                ],
              }),
        },
        include: {
          society: { select: societyRefSelect },
          helpers: {
            include: {
              helperSociety: { select: societyRefSelect },
              _count: {
                select: { evidence: { where: { uploadedAt: { not: null } } } },
              },
            },
            orderBy: { createdAt: 'asc' },
          },
        },
        orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
        take: ACTION_LIMIT,
      }),
    );
    return rows.map((action) => ({
      id: action.id,
      need: action.need,
      title: action.title,
      description: action.description,
      quantity: action.quantity,
      unit: action.unit,
      dueAt: action.dueAt?.toISOString() ?? null,
      forSociety: action.society ? societyRef(action.society) : null,
      state: actionState(action.helpers),
      delivered: action.helpers.reduce(
        (sum, h) => sum + h.deliveredQuantity,
        0,
      ),
      helpers: action.helpers.map((helper) => ({
        id: helper.id,
        society: societyRef(helper.helperSociety),
        quantity: helper.quantity,
        deliveredQuantity: helper.deliveredQuantity,
        status: helper.status,
        note: helper.note,
        deliveryNote: helper.deliveryNote,
        deliveredOn: helper.deliveredOn?.toISOString().slice(0, 10) ?? null,
        assignedBy: helper.assignedByName,
        assignedAt: helper.createdAt.toISOString(),
        photos: helper._count.evidence,
        canUpdate: this.canUpdateHelper(principal, helper.helperSociety),
      })),
      createdBy: action.createdByName,
      createdAt: action.createdAt.toISOString(),
    }));
  }

  /** V5 IR01 "Incident history", without events about societies outside the user's scope. */
  private async history(incidentId: string, scope: EmergencyScope) {
    const events = await executeDatabaseOperation(() =>
      this.prisma.platformAuditEvent.findMany({
        where: { targetId: incidentId, action: { in: [...INCIDENT_EVENTS] } },
        orderBy: [{ createdAt: 'desc' }, { id: 'asc' }],
        take: 50,
      }),
    );
    const societyIds = [
      ...new Set(events.flatMap((e) => (e.societyId ? [e.societyId] : []))),
    ];
    const societies = societyIds.length
      ? await executeDatabaseOperation(() =>
          this.prisma.society.findMany({
            where: { id: { in: societyIds } },
            select: { id: true, districtId: true, nameEn: true },
          }),
        )
      : [];
    const byId = new Map(societies.map((s) => [s.id, s]));
    return events
      .filter((event) => {
        if (!event.societyId) return true;
        const society = byId.get(event.societyId);
        return !!society && coversSociety(scope, society);
      })
      .slice(0, HISTORY_LIMIT)
      .map((event) => ({
        action: event.action,
        detail: event.detail,
        societyName: event.societyId
          ? (byId.get(event.societyId)?.nameEn ?? null)
          : null,
        actorName: event.actorName,
        actorRole: event.actorRole,
        at: event.createdAt.toISOString(),
      }));
  }

  /** The counts behind a situation report, kept with it. */
  private async snapshot(incident: IncidentRecord) {
    const totals = await this.totals(incident.id, incident.areaDistrictIds);
    const actions = await executeDatabaseOperation(() =>
      this.prisma.emergencyResponseAction.findMany({
        where: { incidentId: incident.id },
        select: {
          need: true,
          title: true,
          unit: true,
          quantity: true,
          societyId: true,
          helpers: {
            select: { helperSocietyId: true, deliveredQuantity: true },
          },
        },
        take: 2000,
      }),
    );
    const items = new Map<
      string,
      {
        need: string;
        title: string;
        unit: string;
        needed: number;
        delivered: number;
        helpers: Set<string>;
      }
    >();
    for (const action of actions) {
      const key = `${action.need}|${action.title.toLowerCase()}|${action.unit}`;
      const item = items.get(key) ?? {
        need: action.need,
        title: action.title,
        unit: action.unit,
        needed: 0,
        delivered: 0,
        helpers: new Set<string>(),
      };
      item.needed += action.quantity;
      for (const helper of action.helpers) {
        item.delivered += helper.deliveredQuantity;
        item.helpers.add(helper.helperSocietyId);
      }
      items.set(key, item);
    }
    const { byDistrict, needs, ...rest } = totals;
    return {
      totals: rest,
      byDistrict,
      needs,
      items: [...items.values()].map(({ helpers, ...item }) => ({
        ...item,
        helpingSocieties: helpers.size,
      })),
      helpingSocieties: new Set(
        actions.flatMap((a) => a.helpers.map((h) => h.helperSocietyId)),
      ).size,
      helpedSocieties: new Set(
        actions
          .filter((a) => a.helpers.length && a.societyId)
          .map((a) => a.societyId),
      ).size,
    };
  }

  /**
   * People whose scope covers the societies or districts involved: Society
   * Officers, SPCs and DDMs of those societies, DMs of those districts, DDMs
   * with temporary access to them and, when asked, HQ.
   */
  private async audience(input: {
    districtIds: string[];
    societyIds?: string[];
    includeHq?: boolean;
  }) {
    const now = new Date();
    const societyIds =
      input.societyIds ??
      (
        await this.prisma.society.findMany({
          where: { districtId: { in: input.districtIds } },
          select: { id: true },
        })
      ).map((s) => s.id);
    const [accounts, grants] = await Promise.all([
      this.prisma.platformAccount.findMany({
        where: {
          status: 'ACTIVE',
          OR: [
            ...(input.includeHq ? [{ role: 'HQ_ADMIN' }] : []),
            {
              role: 'DISTRICT_MANAGER',
              districtId: { in: input.districtIds },
            },
            {
              role: {
                in: [
                  'SOCIETY_OFFICER',
                  'PROGRAMME_COORDINATOR',
                  'DEPUTY_DISTRICT_MANAGER',
                ],
              },
              societyIds: { hasSome: societyIds },
            },
          ],
        },
        select: { id: true },
      }),
      this.prisma.districtAccessGrant.findMany({
        where: {
          districtId: { in: input.districtIds },
          revokedAt: null,
          startsAt: { lte: now },
          expiresAt: { gt: now },
        },
        select: { deputyId: true },
      }),
    ]);
    return [...accounts.map((a) => a.id), ...grants.map((g) => g.deputyId)];
  }

  /** Notifications never undo the change they describe; a failure is logged without content. */
  private async notify(
    recipients: () => Promise<string[]>,
    principal: Principal,
    message: {
      title: string;
      body: string;
      linkPath: string;
      /** Issue #277: names the event so a repeat reaches nobody twice. */
      dedupeKey?: string;
    },
    incidentId: string,
  ) {
    try {
      const ids = (await recipients()).filter((id) => id !== principal.id);
      return await this.notifications.notifyUsers(ids, {
        ...(message.dedupeKey ? { dedupeKey: message.dedupeKey } : {}),
        category: 'EMERGENCY',
        topic: 'INCIDENT',
        title: message.title.slice(0, 200),
        body: message.body.slice(0, 1000),
        linkPath: message.linkPath,
      });
    } catch (error) {
      this.logger.warn(
        `Could not send incident notifications for ${incidentId}`,
        error as Error,
      );
      return 0;
    }
  }

  private async withStorage<T>(operation: () => Promise<T>): Promise<T> {
    try {
      return await operation();
    } catch (error) {
      if (error instanceof StorageUnavailableError) {
        throw new ServiceUnavailableException(
          'Photo storage temporarily unavailable',
          { cause: error },
        );
      }
      throw error;
    }
  }
}
