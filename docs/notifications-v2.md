# Notifications V2 — Specification & Delivery Matrix

- **Issue:** [#277 — Define and implement Notifications V2](https://github.com/sarvodaya-connect/sarvodaya-connect/issues/277)
- **Status:** Draft for Sarvodaya sign-off. Not signed off yet: see [section 6](#6-sign-off-checklist-issue-277) for the decisions still needed.
- **Date:** 3 December 2026, checked against `main` on 8 December 2026 ([section 2.1](#21-checked-against-main-8-december-2026))
- **Scope:** In-app notifications only, covering the **11 workflow events** the API already sends.

---

## 1. Proposed Scope Decisions (awaiting sign-off)

| Decision | Proposed V2 Direction |
| --- | --- |
| **Delivery channel** | **In-app only** (`GET /api/v1/notifications`, `POST /api/v1/notifications/:id/read`, `POST /api/v1/notifications/read-all`). No mobile push (FCM/APNs), email (SES), or SMS in V2. |
| **Delivery timing** | **Immediate on event** inside the originating workflow (best-effort: a notification write failure never rolls back the saved business action). No scheduled digests or cron reminders in V2. |
| **Event catalogue** | **11 existing events only** across Activities (3), Documents (1), Disaster Response (4), HQ Information Requests (1), and Grade-Change Requests (2). No new workflow triggers in V2. |
| **Actor exclusion** | The user who triggered the event never receives a notification for it. This holds for all 11 events with no exception: an HQ user who decides a grade request they sent themselves is not notified. |
| **Account eligibility** | Only active accounts receive notifications (one exception today, event 9: see section 2.1). Temporary DDM district access (`DistrictAccessGrant`) is honoured only while `revokedAt IS NULL` and `startsAt <= now < expiresAt`. |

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
| 5 | **Emergency incident opened** | `EmergenciesService.open` | `INCIDENT` / `EMERGENCY` | **HQ**, **DM** of affected districts, **SO / SPC / DDM** covering societies in affected districts, and **DDM** with active temporary district access | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 6 | **Emergency incident closed** | `EmergenciesService.close` | `INCIDENT` / `EMERGENCY` | Same audience as Event #5 (affected districts + **HQ**) | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 7 | **Rapid assessment due reminder** | `EmergenciesService.remind` (manual HQ trigger) | `INCIDENT` / `EMERGENCY` | **SO / SPC / DDM** covering societies that have not yet submitted an assessment, **DM** of those districts, and **DDM** with active temporary access for those districts | In-app, immediate | `/emergencies/:incidentId` | `IncidentScreen(incidentId)` |
| 8 | **Response helpers assigned** | `EmergenciesService.assignHelpers` | `INCIDENT` / `EMERGENCY` | **SO / SPC / DDM** covering helping societies and the society in need, **DM** of their districts, and **DDM** with active temporary access for those districts | In-app, immediate | `/emergencies/:incidentId?tab=actions` | `IncidentScreen(incidentId)` (the phone's incident screen has no tabs; its response actions are on that screen) |
| 9 | **HQ information request sent** | `RequestsService.create` | `INFORMATION_REQUEST` / `REQUEST` | **SO** of each targeted society. Where a society has no Society Officer account (active or not yet activated), its **SPC** instead | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` |
| 10 | **Grade change requested** | `SocietyRecordService.requestGradeChange` | `GRADE_REQUEST` / `REQUEST` | **HQ** | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` (or `GradeRequestsScreen` for HQ queue) |
| 11 | **Grade change approved / rejected** | `SocietyRecordService.decideGradeRequest` | `GRADE_REQUEST` / `APPROVAL` or `RETURNED` | Request author (`requestedById`: the assigned **SO**, **SPC** or **DDM**) | In-app, immediate | `/societies/:societyId` | `SocietyRecordScreen(societyId)` |

### Notes on current `linkPath` formats and structured metadata
- All 11 events already populate a relative `linkPath` (always starting with `/`, never an external URL).
- Events #1–#4 and #9–#11 also populate `societyId` (and Event #4 populates `documentId`).
- Events #5–#8 carry `incidentId` inside `linkPath` (`/emergencies/:incidentId` or `/emergencies/:incidentId?tab=actions`).
- In V2 implementation, shared contracts in `packages/api-contracts` will define the canonical notification response shape and supported deep-link route patterns so both the dashboard and mobile parse destinations consistently.

### 2.1 Checked against `main` (8 December 2026)

Each row above was compared with the code that sends it. The 11 events, their recipients and their link paths match, with these corrections and gaps:

- **Event 5** is sent by `EmergenciesService.open` (the earlier draft said `create`).
- **Events 10 and 11** do not exclude the actor today. V2 adds the exclusion, so all 11 events follow the rule in section 1.
- **Account status is not checked the same way everywhere.** The proposal in section 1 is "active accounts only". Today:
  - Events 1, 4 and 10, and the role-based recipients of events 5 to 8, already require `ACTIVE`.
  - **Events 2, 3 and 11** notify the stored creator or requester without checking their account's status.
  - **Events 5 to 8** add DDMs with temporary district access without checking their account's status.
  - **Event 9** reaches every account that is not `DISABLED`, so an account not yet activated (`PENDING`) finds the HQ request waiting at its first sign-in. A pending Society Officer also counts as the society's officer, so the SPC is **not** notified in that case.

  A disabled account cannot sign in, so it never reads what it is sent. V2 leaves all of this as it is until Sarvodaya decides (section 6).
- **Events 10 and 11:** a grade change is requested by the assigned Society Officer, SPC or DDM. A District Manager cannot request one, so the decision goes to one of those three, not to the DM as the earlier draft said.
- **Event 8 on the phone** opens the incident screen. It has no separate actions tab.
- **Event 1 is not sent again** when a Society Officer changes an activity that was sent back and resubmits it. That is a new trigger and stays out of V2.

**Three notifications are delivered today that are not in the matrix.** They were added by other work after this draft and are **not** approved as part of V2:

| Notification | Sent by | Recipients | Link |
| --- | --- | --- | --- |
| Help offered on an incident | `EmergenciesService.offerHelp` (#276) | **HQ** and **DM** of the affected districts | `/emergencies/:incidentId` |
| Membership correction to review | `MonthlyMembershipService.requestCorrection` (#273) | **SPC** assigned to the society | `/membership/corrections` |
| Membership correction approved / rejected | `MonthlyMembershipService` decision (#273) | The requesting **SO** | `/societies/:societyId/membership` |

Until Sarvodaya decides (section 6), these three keep working exactly as they do now and get no V2 behaviour: no duplicate protection, and no phone destination. The dashboard still follows their links.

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

- **Problem in V1:** `Notification` rows have no deduplication key, so a retried request or a repeated manual trigger can insert a second notification for the same recipient and event.
- **What V2 guarantees.** One recipient gets at most one notification per event. There are two cases, handled differently:

  1. **The same event on a record that already exists** (approve, send back, upload completed, incident opened or closed, helpers assigned, grade decided). Each notification carries a deterministic `dedupeKey`, and the database refuses a second row with the same `(recipient_user_id, dedupe_key)`.
  2. **A create request sent twice** (events 1 and 9: a double-tap, or a retry after a lost answer). A key built from the new record's id cannot help here, because each attempt would create a new record with a new id. Instead the two create endpoints accept an optional **`clientMutationId`** (a UUID the client makes once per submit). A second request with the same id returns the record already created and sends nothing. Installed clients that send no id behave as they do today.

- **Storage:**
  - Add an optional `dedupe_key` (`VARCHAR(191)`) column on `notifications`, with a unique index on `(recipient_user_id, dedupe_key)`. PostgreSQL treats `NULL` as distinct, so existing rows and keyless notifications are unaffected.
  - Insert with `createMany({ data, skipDuplicates: true })`, so a duplicate is skipped without failing the request.
  - Add an optional `client_mutation_id` to activities and HQ information requests, unique per creator.
- **Keys per event:**
  - Activity lifecycle: `activity:{activityId}:created`, `activity:{activityId}:approved`, `activity:{activityId}:sent-back:{reviewedAtIso}` (an activity can be sent back more than once).
  - Document upload: `document:{documentId}:uploaded`.
  - Emergency lifecycle: `incident:{incidentId}:opened`, `incident:{incidentId}:closed`, `incident:{incidentId}:helpers:{actionId}:{hash of the helper record ids}`.
  - **Manual reminder (event 7):** no fixed time buckets, since two taps either side of a bucket boundary would both be delivered. The API records `lastReminderAt` with one atomic update that succeeds only if no reminder was sent in the last **60 seconds**. A second tap inside that window sends nothing and answers with the earlier reminder's time. The key is `incident:{incidentId}:remind:{sentAtIso}`, the reminder's own timestamp, so a later, intended reminder is delivered.
  - HQ information request: `info-request:{requestId}:society:{societyId}`.
  - Grade-change lifecycle: `grade-request:{requestId}:requested`, `grade-request:{requestId}:decided`.

### 3.3 Deep-Linking & Access / Availability Verification
- **Server remains the authority:** Opening a notification never grants access on its own. The destination screen loads the underlying record from the API under the viewer's **current** role, society assignments, and active temporary grants.
- **Safe path validation:** Both clients accept only recognised internal paths/routes (rejecting external URLs, protocol-relative `//` paths, or unknown routes, falling back safely to the Notifications list).
- **What a notification already says stays readable.** A notification is a message its recipient was entitled to when it was sent, and its title or body can name a society (for example "Activity to approve: … · {society}"). The list returns it as stored, so someone who has since lost access to that society can still read that line, although they can no longer open the record. V2 does not rewrite or remove stored notifications. Whether it should is a decision for Sarvodaya (section 6): redacting on read needs an access check per row, and removing them hides history the person already saw.
- **Unavailable record or lost access (e.g., expired/revoked DDM grant, society reassignment, deleted/archived record, or role mismatch):**
  - **Mark read still succeeds** so the user is not stuck with an un-clearable unread badge.
  - **Dashboard:** Opening a link whose target returns `403`/`404` lands on the standard `NoAccessState` (`/no-access`) or `NotFound` state without leaking the refused society's name or details, with a clear link back to Alerts/Dashboard.
  - **Mobile:** Before pushing or inside the target screen, handle `403` / `404` / offline-unavailable gracefully with a clear inline message or snackbar (e.g., *"You no longer have access to this record"* or *"This item is no longer available"*) without revealing protected record details and without crashing or leaving an empty screen.

---

## 4. Role Verification Matrix (Implementation & QA Checklist)

When V2 implementation PRs are built after sign-off, verify every applicable role on its supported client(s):

| Role | Clients | Events to Verify End-to-End | Access-Loss / Edge Cases |
| --- | --- | --- | --- |
| **SO** | Mobile | #2, #3 (Activity approved / sent back), #5–#8 (Incidents), #9 (HQ info request), #11 (own grade request decided) | Reassigned away from society → opening prior notification shows no-access state without leaking society name |
| **SPC** | Mobile & Dashboard | #1 (Activity to approve), #5–#8 (Incidents), #9 (HQ info request fallback when society has no SO), #11 (own grade request decided) | Activity already decided by another SPC or society removed from SPC scope → clear status / no-access response |
| **DDM** | Mobile & Dashboard | #5–#8 (Incidents for assigned societies or via temporary district grant), #11 (own grade request decided) | Temporary district grant expires or is revoked → opening prior incident notification shows no-access message |
| **DM** | Mobile & Dashboard | #4 (Document uploaded), #5–#8 (Incidents in district) | Navigating to `/documents?society=:id` and `/societies/:id` opens scoped view; restricted member lists remain DM/HQ-only |
| **HQ** | Mobile & Dashboard | #4 (Document uploaded), #5–#6 (Incident opened / closed), #10 (Grade change requested) | Duplicate retry produces single notification row; mark-read and mark-all-read stay in sync across pages |

---

## 5. Planned Implementation Sequence (After Sign-Off)

1. **PR 1 (this document):** Confirm and merge the Notifications V2 specification & matrix (`docs/notifications-v2.md`) with Sarvodaya.
2. **PR 2 (API & Shared Contracts):** Add `packages/api-contracts/src/notifications.ts`, additive Prisma migration for `dedupe_key` + unique index `(recipient_user_id, dedupe_key)` and the optional `client_mutation_id` columns, deduplicated `notifyUsers` / `notifyReviewers`, the reminder spacing, and unit + DB integration tests for all 11 events and duplicate suppression.
3. **PR 3 (Mobile & Dashboard V2):**
   - Phone: read `linkPath` with the shared rules and open `ActivityReviewScreen`, `SocietyRecordScreen` or `IncidentScreen` through an access check; show the notification body and the topic filters.
   - Dashboard: check access before following an alert's link; make `/documents` read `?society=`, pass it to the API's `societyId` filter and keep it in the type and page links, so event 4 opens that society's documents.
   - Both: handle an unavailable record or lost access with a plain message and a way back.
   - Both: generate one `clientMutationId` per new activity and per HQ request, and send the same one on a retry. Without this the API change alone does not stop a lost-answer retry making a second record. The field stays optional for installed clients.
   - Role-based widget and component tests.

---

## 6. Sign-Off Checklist (Issue #277)

**Not signed off yet.** Nothing new is delivered until each line below is confirmed by Sarvodaya. The V2 work that does not depend on these answers (duplicate protection, safe links, read state and access checks for what is already delivered) goes ahead.

- [ ] **Event list.** Confirm V2 covers the 11 events in section 2 and adds no new triggers.
- [ ] **Recipients and actor exclusion.** Confirm the recipients in each row, and that the person who triggers an event is never notified of it (including an HQ user deciding their own grade request).
- [ ] **Channel and timing.** Confirm in-app only and immediate, with no push, email, SMS or digests.
- [ ] **Destinations and access loss.** Confirm where each notification opens on the dashboard and the phone, and that a record that is gone or no longer accessible shows a plain message with a way back to notifications.
- [ ] **Account status (section 2.1).** Choose one rule for all events: active accounts only, or as today. In particular, should an HQ request still wait for an officer whose account is not yet activated, and should the SPC be told instead while it is?
- [ ] **Old notifications after access is lost (section 3.3).** Someone moved off a society can still read the titles of notifications they were sent about it. Confirm this is acceptable, or ask for them to be hidden or reworded.
- [ ] **Reminder spacing (event 7).** Confirm that a second "send reminder" within 60 seconds is ignored, or give another interval.
- [ ] **The three notifications outside the matrix (section 2.1).** For each, choose: approve it into the matrix with its recipients and destination, or switch it off.
  - Help offered on an incident (HQ and the district's DM).
  - Membership correction to review (assigned SPC).
  - Membership correction approved or rejected (requesting Society Officer).
- [ ] **Monthly membership submitted.** No notification is sent today. Confirm none is wanted, or name the recipients.
