# Localization

The dashboard and phone app support English, Sinhala (`si`) and Tamil (`ta`). The work is delivered in phases under issue #108, and [`localization-audit.md`](localization-audit.md) tracks every screen. Use the [shared glossary](localization-glossary.md) for recurring terms on both platforms. Screens not yet converted still show English.

## How language choice works

| Question | Dashboard | Phone |
|---|---|---|
| Where it is saved | `sc_locale` cookie on this browser, for one year | On this device |
| Before sign-in | Uses the saved language, and can be changed on the sign-in screen | First run asks. The sign-in screen uses the saved language and offers a language picker |
| After sign-in | Same choice, changed in Settings | Same choice, changed in More or Settings › Language |
| After sign-out, reload or restart | Kept | Kept |
| Nothing chosen yet | English | English |
| Different account on the same device | Keeps this device's language | Keeps this device's language |

The choice belongs to the browser or device, not the account, so this work needs no API or database change. A per-account preference can be added later.

## Translation review

**Sinhala and Tamil are drafts until a native speaker approves them.** Drafts are written with AI assistance and must not reach users without review.

**Phone (December 2026):** the owner approved the current English, Sinhala and Tamil wording of the Flutter app for the mobile launch, so phone store builds offer all three. The dashboard's languages are approved separately through `REVIEWED_LOCALES`. New or changed phone text needs the same review before release.

| Build | Languages offered |
|---|---|
| Dashboard in production | Reviewed languages only (currently English) |
| Dashboard in development, or with `SHOW_UNREVIEWED_TRANSLATIONS=true` | All three |
| Phone release build | Reviewed languages: English, Sinhala and Tamil (approved for the mobile launch, December 2026) |
| Phone debug build, or with `--dart-define=SC_SHOW_UNREVIEWED_TRANSLATIONS=true` | All three |

With only one language available, the dashboard's switcher and the phone's first-run language screen and sign-in language picker are hidden.

To approve a language once reviewed, add it to `REVIEWED_LOCALES` in `apps/dashboard/src/i18n/config.ts` and `reviewedLanguages` in `apps/mobile/lib/src/models/app_language.dart`. Approve only when its whole journey is translated, or people would see mixed languages.

**Review builds** use a test environment only, with `SHOW_UNREVIEWED_TRANSLATIONS` or the Dart define set. Never set either in production.

## Adding text

**Dashboard:** add the key to `src/i18n/messages/en.ts`, `si.ts` and `ta.ts`. Then use `const { t } = useI18n()` in client components, or `const t = await getT()` in server components. For plurals, add `.one` and `.other` forms and call `t.plural("key", count)`.

**Phone:** add the key to `lib/l10n/app_en.arb`, `app_si.arb` and `app_ta.arb`, run `flutter pub get`, and use `context.l10n.key`. Generated files aren't committed.

**Missing translations fail the checks.** A missing dashboard key is a compile error. On both platforms, tests fail if a key is missing, has different placeholders, or is left in English in a translation. On the phone, `build/untranslated-l10n.json` also lists them.

## What stays untranslated

- Brand names and acronyms: Sarvodaya Connect, SarvoAI, HQ, SPC, DDM, DM, NIC, GPS, SDGs, FY, LKR, Exco.
- Society and district names, people's names, uploaded documents, audit records and anything else users enter or the database stores.
- API identifiers, enum values and routes. Map them to display labels instead.

English Title Case (issue #100) is an English rule. Don't apply it to Sinhala or Tamil.

### Dashboard English Casing

Use Title Case for application-owned headings, subheadings, navigation, tabs,
field labels, table headings, buttons and short status labels. Capitalize main
words; keep connecting words such as “and”, “of”, “to” and “the” lowercase
unless they begin the label. For example: “Active Societies”, “Date of Birth”
and “Back to Societies”.

Paragraphs, full sentences, explanatory copy and validation messages retain
sentence case. Preserve brands and acronyms such as SarvoAI, HQ, NIC and SDGs.
Edit English display wording at its source rather than applying a global CSS
transform or changing interpolated names, stored values, submitted option
values or other languages.

## Known limits of this phase

- **Most screens are still English.** The audit lists them.
- **API messages are still English.** They need structured codes, in a later phase.
- **Browser and device only:** the language doesn't follow someone to another device.
- **Dashboard rendering:** reading the cookie in the root layout makes every dashboard route render per request.

## Translating a dashboard screen

- A server page calls `await getT()`. A synchronous server component takes a `t` prop that defaults to `ENGLISH` from `src/i18n/english.ts`, so screens that have not been converted keep working.
- A client component calls `useI18n()`. Never pass `t` or any other function from a server component to a client one; Next.js refuses it at render time, and unit tests do not catch that. `national/links.tsx` shows how to work out the links on the server side instead.
- Write whole sentences with placeholders. For a styled part inside a sentence use `t.rich("key", { name: <strong>…</strong> })`, so a translation can move it.
- Text that comes from the API, such as report titles and "needs attention" reasons, stays as sent until the API messages phase.
- The shared states in `data-states.tsx` (no access, no results, error, conflict, loading) take an optional `t`. Pass the one from `getT()` or `useI18n()`; without it they keep their English defaults. `NoResultsState` also takes a translated `title`.
- Stored values such as office titles ("President"), seat groups, grades and statuses stay as the API sends them. `src/i18n/society-record.ts` turns them into display labels.

## Translating a phone screen

- Read the messages with `final l = context.l10n;` in `build`. A screen pumped without the localization delegates gets English.
- For numbers, dates and time left, use the `LocalizedFormat` extension in `lib/src/l10n/l10n_format.dart`: `l.number`, `l.date`, `l.accessEndsAt`, `l.accessTimeLeft` and `l.greeting`. English keeps exactly the text it showed before.
- For a styled part inside a sentence, pass `styledSlot` as the placeholder's value and build the spans with `styledSpans`, so a translation can move the styled part.
- When the app, not the server, writes an error message, give the exception a `ClientFailure` and show `l.failure(...)`. Messages the server sends stay as sent until phase 9.
- Society record labels (offices, seat groups, grades, roles, "today 10:02") come from `RecordL10n` in `lib/src/l10n/record_l10n.dart`. The validators take an optional `AppLocalizations`; without it they stay in English.
- Long Sinhala and Tamil labels need room: give dropdowns `isExpanded: true` and check the screen at 320 × 568 with 2× text.


## Dashboard shared UI and checks (#108 PR 2)

- **Every role can change language after sign-in.** The language choice sits at the foot of the sidebar, and under the navigation on small screens. Only HQ can open Settings, so DMs, DDMs and SPCs need this place. It is hidden while only one language is available. The choice is still the `sc_locale` cookie, so it survives navigation, reload, sign-out and the next sign-in.
- **The whole page follows the choice.** The root layout reads the cookie on the server, sets `<html lang>` and the browser tab title, and sends the same catalog to client components. Switching calls `router.refresh()`, so server and client parts change together without a full reload.
- **Formatting:** use `formatNumber`, `formatDate`, `formatDateTime` (Sri Lanka time) and `formatCurrency` from `src/i18n/translate.ts`. Amounts keep the official code "LKR" in every language. `ta-LK` groups large numbers the Indian way (12,34,567). Reviewers should confirm whether Sri Lankan Tamil readers expect that or 1,234,567.
- **Missing translations fail the checks:**
  - `i18n.test.tsx` names the number of keys still shown in English in its test title.
  - It fails if any shared UI group (`SHARED_UI_GROUPS` in `src/i18n/messages/review-notes.ts`: sign-in, shell, navigation, Settings, language, search, roles, shared states, errors, page titles) is left in English or added to the awaiting-translation list.
  - It also checks the glossary terms against the catalogs.
- **Wording that needs a decision** is listed in `NEEDS_FLUENT_REVIEW` in the same file, with a note for the Sinhala or Tamil reviewer. Remove an entry once it is settled.

## Dashboard role screens (#108 PR 4)

Every dashboard screen for HQ, DM, DDM and SPC now takes its own text from the catalogs. The checklist below comes from crawling each role's screens in Sinhala and Tamil and listing any Latin-script text left on them.

### Who has the dashboard

| Role | Dashboard | Notes |
|---|---|---|
| HQ | Yes | All screens below |
| DM | Yes | Home, societies, membership, audits, programmes, economic profile, temporary DDM access, disaster response, society records |
| DDM | Yes | As DM, without giving temporary access |
| SPC | Yes | As DDM, plus Activities to Approve and Membership Corrections |
| Society Officer | **No** | Uses the phone app. Signing in on the dashboard says so |
| System Administrator | **No live account** | `/admin` exists, but no API or sign-in role has it, so everyone sees "no access" there. Its demonstration screen stays English |

### Role-by-screen coverage

| Area | Screens | HQ | DM | DDM | SPC |
|---|---|---|---|---|---|
| Homes | National Overview; District Overview; role home with Your Work, needs attention, latest changes | ✓ | ✓ | ✓ | ✓ |
| Societies | Lists, filters, search, create a society, assign staff | ✓ | ✓ | ✓ | ✓ |
| Society record | Overview, Exco and editing, economy and member businesses, work plan and new activity, documents, grade request, history | ✓ | ✓ | ✓ | ✓ |
| Membership | Membership figures; Membership Corrections (SPC) | ✓ | ✓ | ✓ | ✓ |
| Activities | Programmes & Activities; Activities to Approve and the review | ✓ | ✓ | ✓ | ✓ |
| Audits and documents | Audits & AGM, documents, Registrar totals | ✓ | ✓ | ✓ | ✓ |
| Reports | Report list, preview, print | ✓ | — | — | — |
| Disaster response | Incidents, live incident, assessments, response actions, situation reports, notifications | ✓ | ✓ | ✓ | ✓ |
| Requests and reviews | Requests & Tasks, Review Queue, grade decisions | ✓ | — | — | — |
| Administration | Accounts and its dialogs, Change & Access Log, Settings | ✓ | — | — | — |
| Alerts | HQ Alerts (D19); the bell panel for the other roles | ✓ | ✓ | ✓ | ✓ |
| SarvoAI | The whole interface (D40–D49e); no-access page for the other roles (D49f) | ✓ | ✓ | ✓ | ✓ |
| Temporary access | Give, confirm, active, end early (DM); the DDM's view | — | ✓ | ✓ | — |

"—" means the role cannot open that area.

### Dates, numbers and lists

- Chrome has no Sinhala date or list data. It writes Sinhala dates with English month names, and "A, B and C" in English. The server (Node) has the data, so a page could even change on load.
- `formatDate`, `formatDateTime`, `dateFormatter` and `formatList` in `src/i18n/translate.ts` therefore write Sinhala themselves: year, month and day, with the Gregorian month names the catalogs already use (ජනවාරි …), and සහ or හෝ in lists.
- Tamil and English still use `Intl`, which both Chrome and Node support.
- Use these helpers rather than `toLocaleDateString` or `Intl.DateTimeFormat`.
- Numbers still use `en-GB` grouping on most screens, until reviewers decide on Tamil grouping (see above).

### API messages

- **Errors.** Every error the API sends has a structured `code` (`API_ERROR_CODES`). `apiErrorText()` in `src/lib/api-messages.ts` shows an error in the chosen language:
  - Each of the 77 messages the API sends today is matched by its exact text.
  - Anything else falls back to a translation of its code.
  - English keeps the API's own wording.
- **Fixed sentences without a code.** The API builds some sentences in English with no code: the home "needs attention" reasons, HQ's task list, Exco checks, S-number conflicts and some society history lines. `apiText()` in `src/lib/api-text.ts` matches their exact wording and translates them. Anything it doesn't recognise is shown as sent.

**Still English, needing an API contract change (phase 9):**

| Text | Where | What the API would need |
|---|---|---|
| Notification titles and bodies | HQ Alerts, the bell panel, the SPC home's latest changes | A notification type and its values, instead of finished sentences |
| Report contents: titles, column headings, generated lines, CSV | Reports preview, print and download | Column and title codes, or reports built in the chosen language |
| History details that are free text, such as "Fields: …" and grade request details | Society history, Change & Access Log | An action code and values for each detail |
| Exco checks with variable office or seat-group names ("No President or Treasurer chosen yet") | Society record | A check code with the missing offices as values |
| Validation details on a 400 error (field-by-field) | Any form | A field and rule code per detail; today the code-level message is shown |
| SarvoAI limit and pause messages, which carry dates | SarvoAI | A code plus the date; today they show in English under a translated heading |

### SarvoAI

- The whole interface is translated, including the example questions, which are asked in the chosen language.
- The answer's own text (summary, table headings, records used, calculation) comes from the API in the reply language.
- **SarvoAI can reply in English or Sinhala only.** In Tamil, the reply language defaults to English, and the page says Tamil replies are not available yet. Tamil replies need separate work in the API's assistant, and their output needs evaluating separately.
- Demonstration answers recognise English and Sinhala questions only.

### Other exceptions

- **Names and stored text stay as stored.** This covers society, district and person names; activity names, descriptions and dates the officer typed; reasons; and incident titles.
- **The older fictional society profiles** (`society-profile-tabs.tsx`, `demo-*.ts`) are shown only in demonstration mode, for societies that aren't real records. They stay English.
- **The System Administrator screen** (`platform-admin.tsx`) can't be reached by any account (see above) and stays English.
- **The map's own credits** (© OpenMapTiles, OpenStreetMap) stay as their licences require. MapLibre's buttons and labels are translated.
- **`delete`, the word typed to confirm deleting an account,** stays in English, because the API checks that exact word.

### Terminology still to decide

- **The activity catalogue's 51 activity names** (for example "Organising Tree-Planting And Reforestation Campaigns") are the official names in Sarvodaya's Social Impact Tracking Methodology, which exists in English only.
  - They appear in English on the dashboard and the phone, and they are stored on each activity.
  - The official Sinhala and Tamil names should come from Sarvodaya, then both apps can show them by catalogue reference.
  - Translating them here would create unofficial names.
- **Sinhala month names:** the dashboard writes the Gregorian names (ජනවාරි, පෙබරවාරි …), as the existing catalogs do. Node's own Sinhala data uses the traditional names (බක්, වෙසක් …). A Sinhala reviewer should confirm the Gregorian names, and their short forms in `SI_MONTHS_SHORT`.
- **SPC in Tamil** still has two wordings; see `NEEDS_FLUENT_REVIEW`.

### Not yet reviewed

All Sinhala and Tamil in this phase is an AI-assisted draft. **Translation is not complete until a fluent Sinhala speaker and a fluent Tamil speaker review it**, and production still offers English only (`REVIEWED_LOCALES`). New terms to check are in `NEEDS_FLUENT_REVIEW`. The month names and the SarvoAI and account wording are the most visible.

