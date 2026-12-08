import { Injectable, Logger } from '@nestjs/common';

import type { Principal } from '../auth/principal.js';
import { canViewDocument } from '../documents/document-access.policy.js';
import { viewingScope } from '../emergencies/emergency-access.policy.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { canViewSociety } from '../societies/society-access.policy.js';
import type { NotificationRecord } from './notifications.repository.js';

const UUID = '[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}';
const ACTIVITY_PATH = new RegExp(`^/activities-to-approve/(${UUID})$`, 'i');
const INCIDENT_PATH = new RegExp(
  `^/emergencies/(${UUID})(?:\\?tab=actions)?$`,
  'i',
);
const SOCIETY_PATH = new RegExp(
  `^/societies/(${UUID})(?:/work-plan|/membership)?$`,
  'i',
);
const DOCUMENTS_PATH = new RegExp(`^/documents\\?society=(${UUID})$`, 'i');
const ACTIVITY_KEY = new RegExp(`^activity:(${UUID}):`, 'i');

type Target =
  | { kind: 'activity' | 'incident' | 'society' | 'document'; id: string }
  | { kind: 'unavailable' }
  | null;

function targetOf(record: NotificationRecord): Target {
  const path = record.linkPath ?? '';
  const documentSociety = DOCUMENTS_PATH.exec(path)?.[1];
  if (record.documentId) return { kind: 'document', id: record.documentId };
  if (documentSociety) return { kind: 'unavailable' };

  const activityId =
    ACTIVITY_PATH.exec(path)?.[1] ??
    ACTIVITY_KEY.exec(record.dedupeKey ?? '')?.[1];
  if (activityId) return { kind: 'activity', id: activityId.toLowerCase() };
  const incidentId = INCIDENT_PATH.exec(path)?.[1];
  if (incidentId) return { kind: 'incident', id: incidentId.toLowerCase() };
  const societyId = record.societyId ?? SOCIETY_PATH.exec(path)?.[1];
  if (societyId) return { kind: 'society', id: societyId.toLowerCase() };
  return record.dedupeKey ? { kind: 'unavailable' } : null;
}

@Injectable()
export class NotificationAccessService {
  private readonly logger = new Logger(NotificationAccessService.name);

  constructor(private readonly prisma: PrismaService) {}

  /** Reads minimal access facts in batches for the current notification page. */
  async hiddenIds(principal: Principal, records: NotificationRecord[]) {
    const linked = records.flatMap((record) => {
      const target = targetOf(record);
      return target ? [{ record, target }] : [];
    });
    if (!linked.length) return new Set<string>();

    const ids = (kind: NonNullable<Target>['kind']) => [
      ...new Set(
        linked.flatMap(({ target }) =>
          target.kind === kind && 'id' in target ? [target.id] : [],
        ),
      ),
    ];
    const activityIds = ids('activity');
    const incidentIds = ids('incident');
    const societyIds = ids('society');
    const documentIds = ids('document');
    const scope = viewingScope(principal);
    const assignedSocietyIds =
      incidentIds.length && !scope.national ? scope.societyIds : [];
    const societyScope = { id: true, districtId: true } as const;

    try {
      const [activities, incidents, societies, documents, assignedSocieties] =
        await Promise.all([
          activityIds.length
            ? this.prisma.workPlanActivity.findMany({
                where: { id: { in: activityIds } },
                select: { id: true, society: { select: societyScope } },
              })
            : [],
          incidentIds.length
            ? this.prisma.emergencyIncident.findMany({
                where: { id: { in: incidentIds } },
                select: { id: true, areaDistrictIds: true },
              })
            : [],
          societyIds.length
            ? this.prisma.society.findMany({
                where: { id: { in: societyIds } },
                select: societyScope,
              })
            : [],
          documentIds.length
            ? this.prisma.societyDocument.findMany({
                where: { id: { in: documentIds } },
                select: {
                  id: true,
                  accessLevel: true,
                  society: { select: societyScope },
                },
              })
            : [],
          assignedSocietyIds.length
            ? this.prisma.society.findMany({
                where: { id: { in: assignedSocietyIds } },
                select: { districtId: true },
              })
            : [],
        ]);

      const districts = new Set([
        ...(scope.national ? [] : scope.districtIds),
        ...assignedSocieties.map(({ districtId }) => districtId),
      ]);
      const visible = {
        activity: new Set(
          activities
            .filter(({ society }) => canViewSociety(principal, society))
            .map(({ id }) => id),
        ),
        incident: new Set(
          incidents
            .filter(
              ({ areaDistrictIds }) =>
                scope.national ||
                areaDistrictIds.some((id) => districts.has(id)),
            )
            .map(({ id }) => id),
        ),
        society: new Set(
          societies
            .filter((society) => canViewSociety(principal, society))
            .map(({ id }) => id),
        ),
        document: new Set(
          documents
            .filter(({ accessLevel, society }) =>
              canViewDocument(principal, {
                societyId: society.id,
                districtId: society.districtId,
                accessLevel,
              }),
            )
            .map(({ id }) => id),
        ),
      };

      return new Set(
        linked
          .filter(
            ({ target }) =>
              target.kind === 'unavailable' ||
              !visible[target.kind].has(target.id),
          )
          .map(({ record }) => record.id),
      );
    } catch {
      this.logger.warn('Could not verify access to notification targets');
      return new Set(linked.map(({ record }) => record.id));
    }
  }
}
