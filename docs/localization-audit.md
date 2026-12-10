# Localization audit checklist

Generated from the frames in [`v5-coverage.md`](v5-coverage.md), so each row is a real screen. Issue #108 stays open until every row is done and reviewed.

**Status:** `Done` means the screen's application-owned text comes from the catalogs. `Partly done` means some of it does and the rest is listed under [Remaining exceptions](#remaining-exceptions). `Not started` means its own text is still English, although the navigation around it is translated on every screen. No Sinhala or Tamil text is reviewed yet, so `Done` doesn't mean approved. Phase assignments are a first grouping and may move as each phase is planned.

## Platform and role combinations

| Role | Dashboard | Phone |
|---|---|---|
| HQ | Yes | Yes |
| DM | Yes | Yes |
| DDM | Yes | Yes |
| SPC | Yes | Yes |
| Society Officer | **Does not exist:** Society Officers use the phone | Yes |

## Delivery phases

| Phase | Scope |
|---|---|
| 1 Foundation (#109) | Catalogs, persistence, checks, sign-in, navigation shell, Settings, More |
| 2 Homes, lists and national views | Dashboard: role homes, society lists, national dashboards, maps, reports, search, requests, temporary access. Phone: the same screens, in a separate PR. |
| 3 Society records | Society record, Exco, grade requests, staff assignment |
| 4 Records and documents | Documents, audits, yearly figures |
| 5 Activities and work plans | Work plans, activities, approvals, SDGs |
| 6 Disaster response | Incidents, assessments, situation reports |
| 7 Administration and notifications | Accounts, change log, alerts, requests |
| 8 SarvoAI | Interface text, then answering in the chosen language |
| 9 API messages | Structured error and notification codes across the 100+ API messages |
| 10 Dates, numbers and final review | Locale formatting across all screens, Sinhala and Tamil speaker review, final sweep |

## Dashboard (101 screens and states)

| Done | Frame | Screen | Roles | Phase |
|---|---|---|---|---|
| Done | D01 | Sign in | All desktop roles | 1 Foundation |
| Done | D02 | National Dashboard | HQ | 2 Homes, lists and national views |
| Done | D04 | Societies list | HQ | 2 Homes, lists and national views |
| Done | D05 | Society record: overview | HQ | 3 Society records |
| Done | D05m | Summary not added yet | HQ | 4 Records and documents |
| Done | D05e | HQ: edit society information | HQ | 3 Society records |
| Done | D05x | Society record: Exco | HQ | 3 Society records |
| Done | D05w | Society record: work plan | HQ | 5 Activities and work plans |
| Done | D05n | Create a society record | HQ | 3 Society records |
| Done | D05c | Create a society: Exco | HQ | 3 Society records |
| Done | D05a | Assign responsible staff | HQ | 3 Society records |
| Done | D16 | Accounts | HQ | 7 Administration and notifications (PR 4) |
| Done | D16i | Create an account | HQ | 7 Administration and notifications (PR 4) |
| Done | D16t | Set a new password | HQ | 7 Administration and notifications (PR 4) |
| Done | D22 | Grade-change queue | HQ | 3 Society records |
| Done | D22r | Grade-change request | HQ | 3 Society records |
| Done | D24 | Change & access log | HQ | 4 Records and documents |
| Done | D21 | Page states | All desktop roles | 3 Society records |
| Done | D30 | Incidents: open an incident | HQ | 6 Disaster response |
| Done | D31 | Live incident | HQ | 6 Disaster response |
| Done | D32 | Response actions: assign helping societies | HQ | 6 Disaster response |
| Done | D33 | Situation report | HQ | 6 Disaster response |
| Done | D01e | Sign in: wrong password | All desktop roles | 1 Foundation |
| Done | D03 | Map view | HQ | 2 Homes, lists and national views |
| Done | D03b | District view | HQ | 2 Homes, lists and national views |
| Done | D08 | Membership | HQ | 2 Homes, lists and national views |
| Done | D11 | Audits and AGM | HQ | 4 Records and documents |
| Done | D07 | Programmes and activities | HQ; DM, DDM and SPC over their own societies (issue #117) | 5 Activities and work plans |
| Done | D18 | Search | HQ | 2 Homes, lists and national views |
| Partly done | D19 | Alerts | HQ | 7 Administration and notifications (PR 4) |
| Done | D13 | Requests and tasks | HQ | 2 Homes, lists and national views |
| Done | D15 | Reports | HQ | 2 Homes, lists and national views |
| Done | D12 | Documents | HQ | 4 Records and documents |
| Done | D17 | Settings | HQ | 7 Administration and notifications |
| Done | D40 | SarvoAI: ask a question | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D40b | SarvoAI: question typed | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D41 | SarvoAI: answering | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D42 | SarvoAI: average profit answer | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D42h | SarvoAI: how was this answered | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D43 | SarvoAI: follow-up question | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D44 | SarvoAI: who is the president | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D44h | SarvoAI: how the president was found | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D45 | SarvoAI: which do you mean | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D46 | SarvoAI: profit above an amount for five years | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D47 | SarvoAI: yearly figures not submitted | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49a | SarvoAI: no matching societies | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49b | SarvoAI: incomplete data | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49c | SarvoAI: unclear question | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49d | SarvoAI: question it cannot answer | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49e | SarvoAI: service error | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D49f | SarvoAI: no access | SPC, DDM, DM | 8 SarvoAI (PR 4, interface) |
| Done | D46h | SarvoAI: how the five-year answer was found | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D47h | SarvoAI: how the not-submitted list was found | HQ | 8 SarvoAI (PR 4, interface) |
| Done | D02k | Dashboard: map zoomed to Kurunegala | HQ | 2 Homes, lists and national views |
| Done | D02o | Dashboard: two societies at the same place | HQ | 3 Society records |
| Done | D02s | Dashboard: society chosen on the map | HQ | 3 Society records |
| Done | D02n | Dashboard: societies with no location | HQ | 3 Society records |
| Done | D02l | Dashboard: loading | HQ | 2 Homes, lists and national views |
| Done | D02e | Dashboard: map could not load | HQ | 2 Homes, lists and national views |
| Done | D02x | Dashboard: period with no data yet | HQ | 2 Homes, lists and national views |
| Done | SP01 | SPC home | SPC | 2 Homes, lists and national views |
| Done | SP02 | SPC: my societies | SPC | 2 Homes, lists and national views |
| Done | SP03 | SPC: society record | SPC | 3 Society records |
| Done | SP04 | SPC: edit society information | SPC | 3 Society records |
| Done | SP05 | SPC: request a grade change | SPC | 3 Society records |
| Done | DD01 | DDM home | DDM | 2 Homes, lists and national views |
| Done | DD02 | DDM home: temporary district access | DDM | 2 Homes, lists and national views |
| Done | DD03 | DDM: my societies | DDM | 2 Homes, lists and national views |
| Done | DD04 | DDM: district societies, view only | DDM | 2 Homes, lists and national views |
| Done | DD05 | DDM: assigned society record | DDM | 3 Society records |
| Done | DD08 | DDM: edit society information | DDM | 3 Society records |
| Done | DD09 | DDM: request a grade change | DDM | 3 Society records |
| Done | DD06 | DDM: district society, view only | DDM | 3 Society records |
| Done | DD07 | DDM: after temporary access ends | DDM | 2 Homes, lists and national views |
| Done | DM01 | DM: district overview | DM | 2 Homes, lists and national views |
| Done | DM02 | DM: societies | DM | 2 Homes, lists and national views |
| Done | DM03 | DM: society record, view only | DM | 3 Society records |
| Done | DM04 | DM: temporary DDM access | DM | 2 Homes, lists and national views |
| Done | DM05 | DM: give temporary access | DM | 2 Homes, lists and national views |
| Done | IR01 | Live incident (SPC) | SPC | 6 Disaster response |
| Done | IR02 | Report an incident (SPC) | SPC | 6 Disaster response |
| Done | IR03 | Rapid assessment (SPC) | SPC | 6 Disaster response |
| Done | IR04 | Close incident (SPC) | SPC | 6 Disaster response |
| Partly done | IR05 | Notifications (SPC) | SPC | 6 Disaster response |
| Done | IR01_DDM | Live incident (DDM) | DDM | 6 Disaster response |
| Done | IR02_DDM | Report an incident (DDM) | DDM | 6 Disaster response |
| Done | IR03_DDM | Rapid assessment (DDM) | DDM | 6 Disaster response |
| Done | IR04_DDM | Close incident (DDM) | DDM | 6 Disaster response |
| Partly done | IR05_DDM | Notifications (DDM) | DDM | 6 Disaster response |
| Done | IR01_DM | Live incident (DM) | DM | 6 Disaster response |
| Done | IR02_DM | Report an incident (DM) | DM | 6 Disaster response |
| Done | IR03_DM | Rapid assessment (DM) | DM | 6 Disaster response |
| Done | IR04_DM | Close incident (DM) | DM | 6 Disaster response |
| Partly done | IR05_DM | Notifications (DM) | DM | 6 Disaster response |
| Done | ST01 | Loading | All desktop roles | 2 Homes, lists and national views |
| Done | ST02 | Empty: no matching societies | All desktop roles | 3 Society records |
| Done | ST03 | Error: page could not load | All desktop roles | 2 Homes, lists and national views |
| Done | ST04 | No access to this society | All desktop roles | 3 Society records |
| Done | SP06 | SPC: activities to approve | SPC | 5 Activities and work plans |
| Done | SP07 | SPC: review activity and choose UN SDGs | SPC | 5 Activities and work plans |
| Done | SP08 | SPC: activity approved | SPC | 5 Activities and work plans |

## Phone (105 screens and states)

| Done | Frame | Screen | Roles | Phase |
|---|---|---|---|---|
| Done | M01 | Splash | All phone roles | 1 Foundation |
| Done | M02 | Choose language | All phone roles | 1 Foundation |
| Done | M03 | Sign in | All phone roles | 1 Foundation |
| Done | M05 | Home: Society Officer | Society Officer | 3 Society records |
| Done | M05s | Home: SPC | SPC | 2 Homes, lists and national views |
| Done | M05d | Home: DDM | DDM | 2 Homes, lists and national views |
| Done | M05t | Home: DDM with temporary access | DDM | 2 Homes, lists and national views |
| Done | M05m | Home: DM | DM | 2 Homes, lists and national views |
| Done | M05h | Home: HQ National Dashboard | HQ | 2 Homes, lists and national views |
| Done | M20 | Society list: filters | DM, HQ | 3 Society records |
| Done | M06 | Society detail (Society Officer) | Society Officer, DM (view only) | 3 Society records |
| Done | M06_SPC | M06 Society detail (SPC) | SPC | 3 Society records |
| Done | M06_DDM | M06 Society detail (DDM) | DDM | 3 Society records |
| Done | M06v | Society detail: view only | Society Officer, DM (view only) | 3 Society records |
| Done | M06g | Request a grade change | SPC, DDM | 3 Society records |
| Done | M06q | Grade-change requests | SPC, DDM | 3 Society records |
| Done | M06e | Edit society information | Society Officer, SPC, DDM | 3 Society records |
| Done | M06u | Unsaved changes warning | Society Officer, DM (view only) | 3 Society records |
| Done | M06f | Edit annual financial summary | Society Officer, SPC | 4 Records and documents |
| Done | M06fx | Summary not added yet | Society Officer, SPC | 4 Records and documents |
| Done | M13a | Upload the audit report | Society Officer, SPC | 4 Records and documents |
| Done | M13 | Documents | Society Officer, SPC | 4 Records and documents |
| Done | M06h | Change history | All phone roles | 3 Society records |
| Done | M07 | Exco members | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07s | Exco: 25 seats, incomplete until filled | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07e | Replace or edit a member | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07o | Choose an office bearer | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07v | Exco member | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07r | Exco member: NIC shown | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07x | Replace, not remove | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M07d | Exco member: DM view | Society Officer, SPC, DDM, DM (M07d) | 3 Society records |
| Done | M09 | Annual work plan | Society Officer | 5 Activities and work plans |
| Done | M09c | Work plan calendar | Society Officer | 5 Activities and work plans |
| Done | M09a | New activity: details and sector | Society Officer | 5 Activities and work plans |
| Done | M30 | Give temporary access | DM (M30–M33), DDM (M32 view) | 2 Homes, lists and national views |
| Done | M31 | Confirm temporary access | DM (M30–M33), DDM (M32 view) | 2 Homes, lists and national views |
| Done | M32 | Active temporary access | DM (M30–M33), DDM (M32 view) | 2 Homes, lists and national views |
| Done | M33 | End access early | DM (M30–M33), DDM (M32 view) | 2 Homes, lists and national views |
| Done | M16 | Notifications | Each role | 1 Foundation |
| Done | M16_SPC | Notifications | Each role | 1 Foundation |
| Done | M16_DDM | Notifications | Each role | 1 Foundation |
| Done | M16_DM | Notifications | Each role | 1 Foundation |
| Done | M16_HQ | Notifications | Each role | 1 Foundation |
| Done | M17 | More | Each role | 7 Administration and notifications |
| Done | M17_SPC | More | Each role | 7 Administration and notifications |
| Done | M17_DDM | More | Each role | 7 Administration and notifications |
| Done | M17_DM | More | Each role | 7 Administration and notifications |
| Done | M17_HQ | More | Each role | 7 Administration and notifications |
| Done | M48 | Report an incident | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Partly done | M48n | Incident notification | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M40 | Home: active incident | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M41 | Rapid assessment: a question | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M42 | Rapid assessment: check and send | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M43 | Assessment sent | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M49 | Close an incident | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M45 | Help for the affected society | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M45h | Helping another society | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M46 | Update delivery | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Done | M47 | Situation report on the phone | Society Officer, SPC, DDM, DM, HQ | 6 Disaster response |
| Partly done | M26_Loading | M26 Loading | All phone roles | 2 Homes, lists and national views |
| Partly done | M26_Empty | M26 Empty | All phone roles | 2 Homes, lists and national views |
| Partly done | M26_Error | M26 Error · retry | All phone roles | 2 Homes, lists and national views |
| Partly done | M26_Success | M26 Success | All phone roles | 2 Homes, lists and national views |
| Done | M03e | Sign in: wrong password | All phone roles | 1 Foundation |
| Partly done | M26_Denied | M26 No access | All phone roles | 2 Homes, lists and national views |
| Done | M09b | New activity: participants and beneficiaries | Society Officer | 5 Activities and work plans |
| Done | M09d | New activity: resources and partners | Society Officer | 5 Activities and work plans |
| Done | M09r | New activity: check and send | Society Officer | 5 Activities and work plans |
| Done | M09s | Activity sent to SPC | Society Officer | 5 Activities and work plans |
| Done | M50 | SPC: activities to approve | SPC | 5 Activities and work plans |
| Done | M51 | SPC: review activity and choose UN SDGs | SPC | 5 Activities and work plans |
| Done | M51b | SPC: send activity back | SPC | 5 Activities and work plans |
| Done | M52 | SPC: activity approved | SPC | 5 Activities and work plans |
| Done | M61 | HQ: membership | HQ | 2 Homes, lists and national views |
| Done | M62 | HQ: audit and AGM | HQ | 4 Records and documents |
| Done | M63 | HQ: profit and expenses | HQ | 4 Records and documents |
| Done | M64 | HQ: activities | HQ; DM, DDM and SPC over their own societies (issue #117) | 5 Activities and work plans |
| Done | M65 | HQ: districts | HQ | 2 Homes, lists and national views |
| Done | M66 | HQ: societies | HQ | 3 Society records |
| Done | M67 | HQ: society summary | HQ | 3 Society records |
| Done | M67x | HQ: society, figures not added | HQ | 3 Society records |
| Done | M68 | HQ: map | HQ | 2 Homes, lists and national views |
| Done | M69a | HQ: dashboard loading | HQ | 2 Homes, lists and national views |
| Done | M69b | HQ: no societies match | HQ | 3 Society records |
| Done | M69c | HQ: could not load | HQ | 2 Homes, lists and national views |
| Done | M69d | No access to the national view | HQ | 2 Homes, lists and national views |
| Done | M80 | SarvoAI: ask a question | HQ | 8 SarvoAI |
| Done | M80b | SarvoAI: question typed | HQ | 8 SarvoAI |
| Done | M81 | SarvoAI: answering | HQ | 8 SarvoAI |
| Done | M82 | SarvoAI: average profit answer | HQ | 8 SarvoAI |
| Done | M82h | SarvoAI: view details | HQ | 8 SarvoAI |
| Done | M83 | SarvoAI: follow-up | HQ | 8 SarvoAI |
| Done | M84 | SarvoAI: who is the president | HQ | 8 SarvoAI |
| Done | M85 | SarvoAI: which do you mean | HQ | 8 SarvoAI |
| Done | M86 | SarvoAI: profit above an amount for five years | HQ | 8 SarvoAI |
| Done | M87 | SarvoAI: yearly figures not submitted | HQ | 8 SarvoAI |
| Done | M89a | SarvoAI: no matching societies | HQ | 8 SarvoAI |
| Done | M89b | SarvoAI: incomplete data | HQ | 8 SarvoAI |
| Done | M89c | SarvoAI: unclear question | HQ | 8 SarvoAI |
| Done | M89d | SarvoAI: question it cannot answer | HQ | 8 SarvoAI |
| Done | M89e | SarvoAI: service error | HQ | 8 SarvoAI |
| Done | M89f | SarvoAI: no access | DM, DDM, SPC, Society Officer | 8 SarvoAI |
| Done | M84h | SarvoAI: how the president was found | HQ | 8 SarvoAI |
| Done | M86h | SarvoAI: how the five-year answer was found | HQ | 8 SarvoAI |
| Done | M87h | SarvoAI: how the not-submitted list was found | HQ | 8 SarvoAI |

## Remaining exceptions

`Done` means the text is in the catalogs, with an AI-assisted Sinhala and Tamil draft. **No Sinhala or Tamil is approved yet**: approval needs a native speaker's review (`docs/localization.md`), and these drafts stay hidden in production and release builds until then.

### Dashboard, phase 6 (disaster response)

- **Notifications (IR05):** the bell, its heading, empty and error states and the note are translated. Each notification's title and text are written by the API and stay English until phase 9 (API messages).
- **Messages from the API:** when the API refuses or fails a request (for example "This incident is closed"), its own words show in English until phase 9. Messages the dashboard writes itself are translated.
- **Stored text stays as entered:** incident titles, descriptions, need titles, units ("packs", "L") and society, district and people's names.

Verified with fictional data: the dashboard disaster screens as HQ and SPC in Sinhala and Tamil, at 1440 px wide, with no sideways overflow (screenshots in `docs/assets/localization/phase-6/`). The phone's disaster screens (M40–M49) follow in phase 6b.

### Mobile shared UI (PR 1)

Sign-in, the language picker, founder welcome, first sign-in society setup, the
navigation shell, More and Settings, and the shared notifications UI use the
catalogs. Notification titles and bodies from the API stay as supplied.
System permission prompts follow the operating system's language. The
[awaiting-translation list](../apps/mobile/test/l10n_awaiting_translation.dart)
tracks English fallbacks in role workflows for the later mobile PR.

### Phone, phase 2 (homes, national views, temporary access)

| Text | Where | Why it is still English | Phase |
|---|---|---|---|
| "Needs attention" reasons on the DM home (M05m) | `GET /home` | Written by the API | 9 |
| Messages the server sends when a request fails, such as a refused temporary access grant | API errors | Sent as English sentences; the app's own connection and server messages are translated | 9 |
| Messages from the demonstration APIs, such as "Could not load your overview." when a demo load fails | `demo_*_api.dart` | They stand in for server messages | 9 |
| UN SDG titles in the SDG tiles' screen-reader label (M05h) | `nationalSdgTile` in `national_screens.dart` | The translated titles exist (phase 5), but this file is also changed by open pull requests #207 and #253, so the one-line switch waits for them | Follow-up |
| Province names in the district list (M65) | API data | Stored place names | — |
| Text each screen passes to the shared states (M26) | Each caller | The shared widgets' own text, such as "Loading" and "You Don't Have Access to This", is translated; each screen's message follows that screen's phase | By screen |

The filter sheet that M20 opens is translated already, because the role homes use the same sheet.

Numbers on the converted screens use the language's digit grouping (Tamil groups by lakh). Dates there use the language's month and day names. Phase 10 covers the rest of the app.

### Phase 3 (society records), dashboard and phone

| Text | Where | Why it is still English | Phase |
|---|---|---|---|
| The Work Plan tabs inside the record | Work plan screens | Their own frames (D05w, M09) | 5 |
| What the API says is still missing from an Exco, such as "No Treasurer chosen yet." | `excoStatus.problems` | Written by the API. The app's own fallback, used when an older API sends none, is translated | 9 |
| Change-history entries, such as "Society information updated" | `history[].summary` | Written by the API and stored with the record | 9 |
| Messages the server sends when saving fails, for example a duplicate S number | API errors | Sent as English sentences; the app's own validation and connection messages are translated | 9 |
| "Creating a society and assigning staff need the live server…" on the phone in demonstration mode | `DemoSocietyAdminApi` | Stands in for a server message | 9 |
| Older demonstration society profiles (non-UUID ids, demo mode only) | `society-profile-tabs.tsx`, `societies/[id]/page.tsx` | Not a V5 frame; the API-backed record (D05) replaces them | Not planned |
| The locked-during-review notice | `NoticeBanner.locked` | Used only by the older V4 submission screen (`submission_detail_screen.dart`), not by the V5 activity screens | Not planned |
| Reasons a society needs attention, Exco office names sent by the API | API data | As in phase 2 | 9 |

D02o, D02s and D02n (two societies at one place, a society chosen on the map, societies with no location) take their text from the catalogs through #110's map components. This PR checked the code and marks them `Done`; they were not rendered here, because no Mapbox token was set.

Office titles (President, Secretary, Treasurer), seat groups, grades and record statuses are stored in English and sent that way to the API. Only their display labels are translated.

### Phase 4 (records and documents), dashboard and phone

The V5 document lists and upload forms, annual financial summaries, and audit screens use the catalogs for application labels and status text. The dashboard change and access log also translates its filters and known action codes.

| Text | Where | Why it is still English | Phase |
|---|---|---|---|
| Audit entry details and API errors | API responses | Written by the API | 9 |
| Uploaded file names and titles, society names and financial-year labels | Both apps | Stored or supplied with the record | — |
| Original audit CSV field names and action codes | Dashboard export | The export retains its existing format | — |
| Older audit checklist and its document picker opened from demonstration notifications | Mobile demo screens | These are outside the V5 records and documents frames | Not planned |

### Programmes and activities (D07, M64; issue #117), dashboard and phone

The page chrome, the 10 sector names, the 17 UN SDG titles on these screens, the scope line and the empty, zero and error states are translated. The SDG chips on D07 use the translated titles, and since phase 5 so do the chips on the work plan and the SPC's approval pages.

| Text | Where | Why it is still English | Phase |
|---|---|---|---|
| Activity names, society names, district names and the "12–14 Sep" dates label | API data | Stored as the Society Officer or HQ wrote them | — |
| "FY 2025/26" on the year choices | Both | The financial-year label the rest of the app uses | 10 |
| "SDG 4" before each goal's title | Both | The goal's number, kept as the UN writes it | — |
| The header subtitle on the dashboard ("Your assigned societies") while a DDM has temporary access | `headingFor` | Shared by every DDM page; the scope line on D07 says what is counted | 2 |

### Phase 5 (activities and work plans), dashboard and phone

The work plan (D05w; M09 and M09c), adding and changing an activity (M09a–M09d, M09r, M09s), the activity detail, and the SPC's queue, review, send-back and approved screens (SP06–SP08; M50–M52) take their text from the catalogs. That includes filters, form labels and hints, the app's own validation, loading, empty, error and no-access states, confirmations and screen-reader labels. Sectors, dimensions, statuses, month names and UN SDG titles reuse the translations from D07 and M64.

Verified with fictional data: the dashboard as HQ, DM and SPC in Sinhala and Tamil (screenshots in `docs/assets/localization/phase-5/`), and the phone as Society Officer and SPC in Sinhala and Tamil, including a 320 × 568 screen with 2× text.

| Text | Where | Why it is still English | Phase |
|---|---|---|---|
| Activity names, descriptions, the dates label ("12–14 Sep"), partners, resources and the SPC's send-back note | API data | Stored as the Society Officer or SPC typed them | — |
| Society names, people's names and society codes | API data | Stored names | — |
| Messages the server sends when creating, approving or sending back fails, such as a refusal or "Activity not found" | API errors | Sent as English sentences; the app's own validation and connection messages are translated | 9 |
| Messages from the phone's demonstration API when an activity request fails | `DemoSocietyRecordApi` | They stand in for server messages | 9 |
| The approval notification itself ("You get a notification when it is approved") | Notifications | Written by the API | 7 and 9 |
| "SDG 4", "LKR" and "SPC" | Both | The UN goal number, the currency code and the role acronym stay as written | — |
| Sinhala month names | Both | The dashboard takes them from the browser's date data, which gives the traditional names (දුරුතු … උඳුවප්); the phone's date library gives ජනවාරි … දෙසැම්බර්. Every Sinhala date in the app follows the same rule, so the reviewer chooses one for both | 10 |
| The older V4 activity-report screens (`submission_detail_screen.dart`, `ActivityValidators`) | Phone | Not a V5 frame; no screen opens a new one | Not planned |
| Development Goals from the V6 approval work (#204, #207, #208, #236) | Not on main yet | Those pull requests add their own text; it needs catalog entries when they merge | With each PR |
| The searchable activity picker and the sector and dimension changes discussed with Sarvodaya | Not built yet | A separate feature pull request | Feature PR |

On the dashboard, English sectors on the work plan and the review page now use the same labels as D07 ("Community Education" for the stored "Community education"). The phone's English is unchanged. In Sinhala, the phone's "Send back" button wraps to two lines on a 390-point screen; it stays readable and reachable.

### Dashboard shared UI (#108 PR 2)

These surfaces aren't V5 frames, so they have no row above. All of them now use the catalogs on the dashboard, for every desktop role.

| Surface | Roles | Status |
|---|---|---|
| Browser tab title and description (`<title>`, meta description), and `<html lang>` | All desktop roles, signed in or out | Done |
| Founder welcome after sign-in (`/welcome`): skip link, portrait description, loading status | All desktop roles | Done |
| Page not found, with the brand tagline | Everyone | Done |
| Language choice in the sidebar and the small-screen navigation | HQ, DM, DDM, SPC, System Administrator | Done |
| Alerts badge count and its accessible name | All desktop roles | Done |
| "Preview as" role names (demonstration mode only) | All desktop roles | Done |
| Password show and hide labels, wherever a password box appears | All desktop roles | Done |
| Status pills (`StatusPill`) | Pages that pass their `t` | Done in the component; callers convert with their phase |

The bell's notification panel for SPC, DM and DDM (`role-alerts.tsx`) is left to the disaster response PR (#284), which already changes that file. Account administration (D16) and the HQ Alerts page (D19) stay in phase 7.

### Phone, PR 3: disaster response, SarvoAI and API messages (#108)

All phone workflows for the Society Officer, SPC, DDM, DM and HQ now take their
own text from the catalogs. That covers the incident list, the incident report
form (from #287), the live incident and closing it, the rapid assessment (every
question, hint, counter and check screen), the assessment receipt, response
actions, helping another society, delivery updates, the situation report,
incidents near you and offers of help (M44n, M44h), the manual map pin with its
coordinate checks, and every SarvoAI state (M80–M89f). Headings, buttons,
filters, hints, screen-reader labels, validation, statuses, confirmations and
counts with plurals are all covered. Incident types, needs, road access, impact
and helper statuses are still stored and sent as their API codes; only the
labels are translated.

`test/localization_disaster_test.dart` checks that no translated English
catalog string is left on these screens in Sinhala or Tamil, walking through
every rapid-assessment question. That walk found one layout bug: a long
road-access answer overflowed its row in Tamil. Choice labels now wrap.

**API messages.** The API's structured error codes (`API_ERROR_CODES` in
`packages/api-contracts`) follow the HTTP status one to one. In Sinhala and
Tamil, a failed request now shows the sentence for its code: details not
accepted, sign in again, not allowed for your role, not found, changed since
you opened it, limit reached, or not available. English still shows the
server's own sentence, exactly as before. Connection and server failures the
app writes itself were already translated. The specific reason the server gives
(for example "This S number does not match your assigned society" or "This
incident is closed") needs a message-level code in the API contract before the
phone can translate it. That is a separate API contract PR, listed below.

| Text | Where | Why it is still English | Next step |
|---|---|---|---|
| The specific reason in an API error, such as a duplicate S number or a refused grant | API errors | The contract has only status-level codes; Sinhala and Tamil show the translated sentence for the code, English shows the server's words | API contract PR: a `reason` code per message |
| Notification titles and bodies (M48n) | `GET /notifications` | Written by the API | API contract PR: notification codes with parameters |
| "Needs attention" reasons, Exco problems, change-history summaries | API data | Written by the API | Same API contract PR |
| SarvoAI answers in Tamil | `POST /sarvoai/ask` | SarvoAI replies in English or Sinhala only (#298), so "Reply in" offers those two. In Tamil the interface is Tamil but answers come back in English | SarvoAI PR: add `ta` to the request's `language` and to the model prompt, then add Tamil to the picker |
| SarvoAI answer text, table headings and records used | SarvoAI responses | Written by the model in the reply language chosen | — |
| Example questions on SarvoAI | `sarvoai_screen.dart` | Now translated. Tapping one asks it in the interface language, so in Tamil the question goes to the API in Tamil | Comes with the Tamil reply work above |
| Incident titles, response action titles and units, notes, society, district and people's names | API data | Stored as entered | — |
| Demonstration incidents, offers and messages from `demo_*_api.dart` and `DemoStore` | Demonstration mode | Fictional stand-ins for server data and messages | — |
| The older V4 submission, change-request, replace-member, documents, audit and review screens (`submission_detail_screen.dart`, `changes_requested_screen.dart`, `replace_member_screen.dart`, `documents_screen.dart`, `audit_screen.dart`, `review_submit_screen.dart`, `submission_result_screen.dart`) with `InfoRow`, `ChangeValue` and `NoticeBanner.locked` | Phone | Opened only from demonstration notifications (`demo_data.dart`, `DemoStore`); the real notifications API never targets them, and the V5 screens replace them | Not planned |
| "Sarvodaya Connect", "SarvoAI", "Exco", "HQ", "SPC", "DDM", "DM", "NIC", "GPS", "FY", "LKR" and map attributions (OpenFreeMap, OpenMapTiles, OpenStreetMap) | Both | Names and acronyms kept as written (glossary) | — |

English is unchanged on these screens, with one exception: the SarvoAI
no-access line now names the role as the rest of the app does ("District
Manager (DM)"). Incident counts keep their plain digits ("1200") in English and
use the language's grouping in Sinhala and Tamil.
