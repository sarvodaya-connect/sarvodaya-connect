# Mobile home headers

Issue #120 uses the M05 / M05s / M05d Figma home designs as the reference.

`HomeMasthead` in `apps/mobile/lib/src/widgets/masthead.dart` shares the
approved logo, pavilion drawing, greeting and notifications entry across
Society Officer, SPC, DDM (including temporary access), DM and HQ homes.

The drawing is the Figma layer "Header artwork · pavilion illustration /
Pavilion drawing" from the V6 home frames (M05, M05s, M05d, M05t, M05m, M05h),
exported at 4x without the greeting text as
`apps/mobile/assets/home/home_pavilion.webp`. All six frames use the same
layer, so there is one asset.

- Names and scope come from the signed-in user and existing scoped home APIs.
- Greetings use the phone's local time and the existing English, Sinhala and
  Tamil messages: morning before 12:00, afternoon until 16:59, evening from
  17:00. `LiveGreeting` works the greeting out again when the app resumes and
  when a home stays open across 12:00, 17:00 or midnight.
- The greeting is text laid over the drawing (Figma "Heading/20 Bold" in
  ink/primary, role line "Caption/11 Regular" in ink/soft), not part of the
  image, so it follows language and text size and is a screen-reader heading.
- Text wraps and sets the header height. The drawing fills the header, pinned
  to its ground line, runs behind the status bar and is excluded from pointer
  and accessibility handling. On a header wider than the drawing (tablet,
  landscape) it keeps its full height at the right and fades out at its left.
- Society Officer, SPC, DDM and DM homes scroll the header away with their
  content. The HQ header has a scrollable height limit to leave space for its
  content.
- Existing access rules remain in force. Temporary DDM district access remains
  view-only; assigned societies retain their existing edit rights.
- HQ keeps its search and SarvoAI actions. Its national access banner has
  English, Sinhala and Tamil messages; the new translations require native review.
- The app shell recreates cached page state when the account or role changes.
  Notifications continue using the existing session-isolated API loading flow.

The owner requested manual device testing and no screenshot/evidence submission.
Before merging, check each role, temporary DDM access, notification navigation and
unread counts, account switching, long names, all three languages, narrow screens,
landscape, safe areas and increased system text size on iOS and Android.
