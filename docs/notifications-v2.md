# Notifications V2 — Specification & Delivery Matrix

- **Issue:** [#277 — Define and implement Notifications V2](https://github.com/sarvodaya-connect/sarvodaya-connect/issues/277)
- **Status:** Draft for Sarvodaya sign-off (before enabling V2 client/API delivery behaviour)
- **Date:** 3 December 2026
- **Scope:** In-app notifications only, covering the **11 confirmed workflow events** already emitted by the API.

---

## 1. Confirmed Scope Decisions

| Decision | Confirmed V2 Direction |
| --- | --- |
| **Delivery channel** | **In-app only** (`GET /api/v1/notifications`, `POST /api/v1/notifications/:id/read`, `POST /api/v1/notifications/read-all`). No mobile push (FCM/APNs), email (SES), or SMS in V2. |
| **Delivery timing** | **Immediate on event** inside the originating workflow (best-effort: a notification write failure never rolls back the saved business action). No scheduled digests or cron reminders in V2. |
| **Event catalogue** | **11 existing events only** across Activities (3), Documents (1), Disaster Response (4), HQ Information Requests (1), and Grade-Change Requests (2). No new workflow triggers in V2. |
| **Actor exclusion** | The user who triggered the event does not receive a self-notification (except where an HQ user decides their own prior grade request; V2 standardises excluding `principal.id` consistently across all 11 events). |
| **Account eligibility** | Only active, non-disabled accounts receive notifications. Temporary DDM district access (`DistrictAccessGrant`) is honoured only while `revokedAt IS NULL` and `startsAt <= now < expiresAt`. |

### Explicitly out of scope for V2
- Push notifications (FCM/APNs), email, SMS, or notification preference toggles.
- New workflow triggers (activity resubmission after send-back, membership/Exco updates, Village Economic Profile edits, temporary DDM grant/revocation notices, DM society creation/assignment notices, document review decisions, or automated stale-data reminders). Any of these can be added in a future phase once approved.

---

## 2. Event, Recipient-Role, Channel & Destination Matrix (All 11 Events)

Role abbreviations: **SO** (Society Officer), **SPC** (Society Programme Coordinator), **DDM** (Deputy District Manager), **DM** (District Manager), **HQ** (Headquarters Admin).

| # | Event | Trigger (API Service) | Topic / Category | Recipients (Active, Actor Excluded) | Channel & Timing | Dashboard Destination (`linkPath`) | Mobile Destination (V2 Deep-Link) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | **Activity submitted for approval** | `ActivitiesService.create` | `ACTIVITY` / `APPROVAL` | **SPC** assigned to the society | In-app, immediate | `/activities-to-approve/:activityId` | `ActivityReviewScreen(activityId)` (SPC review) |
| 2 | **Activity approved** | `ActivitiesService.approve` | `ACTIVITY` / `APPROVAL` | Activity creator (`createdById`, typically **SO**) | In-app, immediate | `/societies/:societyId/work-plan` | `SocietyRecordScreen(societyId, initialTab: workPlan)` |
| 3 | **Activity sent back** | `ActivitiesService.sendBack` | `ACTIVITY` / `RETURNED` | Activity creator (`createdById`, typically **SO**) | In-app, immediate | `/societies/:societyId/work-plan` | `SocietyRecordScreen(societyId, initialTab: workPlan)` |
| 4 | **Document uploaded for review** | `DocumentsService.complete` | `RECORDS` / `APPROVAL` | **DM** of the society's district + **HQ** | In-app, immediate | `/documents?society=:societyId` | `SocietyRecordScreen(societyId, initialTab: documents)` |
| 5 | **Emergency incident opened** | `EmergenciesService.create` | `INCIDENT` / `EMERGENCY` | **HQ**, **DM** of affected districts, **SO / SPC / DDM** covering societies in affected districts, and **DDM** with active temporary district access | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 6 | **Emergency incident closed** | `EmergenciesService.close` | `INCIDENT` / `EMERGENCY` | Same audience as Event #5 (affected districts + **HQ**) | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 7 | **Rapid assessment due reminder** | `EmergenciesService.remind` (manual HQ trigger) | `INCIDENT` / `EMERGENCY` | **SO / SPC / DDM** covering societies that have not yet submitted an assessment, **DM** of those districts, and **DDM** with active temporary access for those districts | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 8 | **Response helpers assigned** | `EmergenciesService.assignHelpers` | `INCIDENT` / `EMERGENCY` | **SO / SPC / DDM** covering helping societies and the society in need, **DM** of their districts, and **DDM** with active temporary access for those districts | In-app, immediate | `/emergencies/:incidentId?tab=actions` | `IncidentScreen(incidentId, initialTab: actions)` |
| 9 | **HQ information request sent** | `RequestsService.create` | `INFORMATION_REQUEST` / `REQUEST` | **SO** of each targeted society (falls back to **SPC** where a society has no active SO) | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` |
| 10 | **Grade change requested** | `SocietyRecordService.requestGradeChange` | `GRADE_REQUEST` / `REQUEST` | **HQ** | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` (or `GradeRequestsScreen` for HQ queue) |
| 11 | **Grade change approved / rejected** | `SocietyRecordService.decideGradeRequest` | `GRADE_REQUEST` / `APPROVAL` or `RETURNED` | Request author (`requestedById`, typically **DM**) | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` |

### Notes on current `linkPath` formats and structured metadata
- All 11 events already populate a relative `linkPath` (always starting with `/`, never an external URL).
- Events #1–#4 and #9–#11 also populate `societyId` (and Event #4 populates `documentId`).
- Events #5–#8 carry `incidentId` inside `linkPath` (`/emergencies/:incidentId` or `/emergencies/:incidentId?tab=actions`).
- In V2 implementation, shared contracts in `packages/api-contracts` will define the canonical notification response shape and supported deep-link route patterns so both the dashboard and mobile parse destinations consistently.

---

## 3. V2 Functional & Reliability Requirements

### 3.1 Unread / Read State Management
- **Per-recipient isolation:** Every notification belongs to a single `recipientUserId`. Users can only list or mark read their own notifications; attempts on another user's notification ID return `404 Not Found`.
- **Unread indicators:**
  - Dashboard shell and mobile masthead/nav show the live unread count from `meta.unreadCount`.
  - Unread rows are visually distinct (tinted background, bold title, unread indicator) and announce `"Unread"` to screen readers.
- **Mark read & mark all read:**
  - Opening a notification marks it read (`POST /api/v1/notifications/:id/read`) idempotently — calling it on an already-read notification returns `{ id, read: true }` without error or altering the original `readAt` timestamp.
  - "Mark all read" (`POST /api/v1/notifications/read-all`) marks all unread rows for the signed-in user read and updates the badge count immediately.
- **Mobile UI parity:**
  - Display notification `body` (subtitle/context) visibly on mobile tiles, not only in `Semantics`.
  - Map all active topics (`ACTIVITY`, `RECORDS`, `INCIDENT`, `INFORMATION_REQUEST`, `GRADE_REQUEST`) to distinct icons/colours and provide topic filter chips aligned with the dashboard.

### 3.2 Duplicate-Event Handling (Idempotency)
- **Problem in V1:** `Notification` rows currently have no deduplication key, so network retries, double-clicks, or repeated manual triggers can insert duplicate notifications for the same recipient and event.
- **V2 design:**
  - Add an optional `dedupeKey` (`VARCHAR(191)`) column on `notifications` with a unique constraint on `(recipient_user_id, dedupe_key)` (PostgreSQL treats `NULL` as distinct, keeping legacy rows unaffected).
  - Use `createMany({ data, skipDuplicates: true })` so retries or concurrent writes for the same `(recipientUserId, dedupeKey)` silently skip duplicates without failing the request.
  - Deterministic key formats per event:
    - Activity lifecycle: `activity:{activityId}:created`, `activity:{activityId}:approved`, `activity:{activityId}:sent-back:{updatedAtIso}`
    - Document upload: `document:{documentId}:uploaded`
    - Emergency lifecycle: `incident:{incidentId}:opened`, `incident:{incidentId}:closed`, `incident:{incidentId}:helpers:{actionId}:{helperIdsSortedHash}`
    - Emergency manual reminder (Event #7): time-bucketed or per-reminder-audit-id (`incident:{incidentId}:remind:{reminderBucket}`) so a double-tap within a short window does not spam recipients, while a legitimate later reminder still delivers.
    - HQ information request: `info-request:{requestId}:society:{societyId}`
    - Grade-change lifecycle: `grade-request:{requestId}:requested`, `grade-request:{requestId}:decided`

### 3.3 Deep-Linking & Access / Availability Verification
- **Server remains the authority:** Opening a notification never grants access on its own. The destination screen loads the underlying record from the API under the viewer's **current** role, society assignments, and active temporary grants.
- **Safe path validation:** Both clients accept only recognised internal paths/routes (rejecting external URLs, protocol-relative `//` paths, or unknown routes, falling back safely to the Notifications list).
- **Unavailable record or lost access (e.g., expired/revoked DDM grant, society reassignment, deleted/archived record, or role mismatch):**
  - **Mark read still succeeds** so the user is not stuck with an un-clearable unread badge.
  - **Dashboard:** Opening a link whose target returns `403`/`404` lands on the standard `NoAccessState` (`/no-access`) or `NotFound` state without leaking the refused society's name or details, with a clear link back to Alerts/Dashboard.
  - **Mobile:** Before pushing or inside the target screen, handle `403` / `404` / offline-unavailable gracefully with a clear inline message or snackbar (e.g., *"You no longer have access to this record"* or *"This item is no longer available"*) without revealing protected record details and without crashing or leaving an empty screen.

---

## 4. Role Verification Matrix (Implementation & QA Checklist)

When V2 implementation PRs are built after sign-off, verify every applicable role on its supported client(s):

| Role | Clients | Events to Verify End-to-End | Access-Loss / Edge Cases |
| --- | --- | --- | --- |
| **SO** | Mobile | #2, #3 (Activity approved / sent back), #5–#8 (Incidents), #9 (HQ info request) | Reassigned away from society → opening prior notification shows no-access state without leaking society name |
| **SPC** | Mobile & Dashboard | #1 (Activity to approve), #5–#8 (Incidents), #9 (HQ info request fallback when society has no SO) | Activity already decided by another SPC or society removed from SPC scope → clear status / no-access response |
| **DDM** | Mobile & Dashboard | #5–#8 (Incidents for assigned societies or via temporary district grant) | Temporary district grant expires or is revoked → opening prior incident notification shows no-access message |
| **DM** | Mobile & Dashboard | #4 (Document uploaded), #5–#8 (Incidents in district), #11 (Grade request decided) | Navigating to `/documents?society=:id` and `/societies/:id` opens scoped view; restricted member lists remain DM/HQ-only |
| **HQ** | Mobile & Dashboard | #4 (Document uploaded), #5–#6 (Incident opened / closed), #10 (Grade change requested) | Duplicate retry produces single notification row; mark-read and mark-all-read stay in sync across pages |

---

## 5. Planned Implementation Sequence (After Sign-Off)

1. **PR 1 (this document):** Confirm and merge the Notifications V2 specification & matrix (`docs/notifications-v2.md`) with Sarvodaya.
2. **PR 2 (API & Shared Contracts):** Add `packages/api-contracts/src/notifications.ts`, additive Prisma migration for `dedupe_key` + unique index `(recipient_user_id, dedupe_key)`, deduplicated `notifyUsers` / `notifyReviewers`, and unit + DB integration tests for all 11 events and duplicate suppression.
3. **PR 3 (Mobile & Dashboard V2):** Implement real API deep-link resolution on mobile (`AppNotification.fromApi` parsing `linkPath`/`societyId`/`documentId`, routing to `ActivityReviewScreen`, `SocietyRecordScreen`, and `IncidentScreen`), show notification body & topic filters on mobile, verify unavailable/lost-access responses on both clients, and add role-based widget/component tests.

---

## 6. Sign-Off Checklist (Issue #277)

- [ ] Event list confirmed (11 existing events only; no new triggers in V2).
- [ ] Recipient roles and actor-exclusion rules confirmed per event.
- [ ] Delivery channel & timing confirmed (in-app only, immediate on event).
- [ ] Dashboard and mobile deep-link destinations and access-loss behaviour confirmed.
