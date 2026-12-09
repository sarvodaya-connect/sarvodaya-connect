import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/generated/app_localizations.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_api.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

/// Issue #273 (V6 M06mm, M06mc, M06ms, M06mr, M06mrs, M06mrv) on the phone.
/// Every society, person and number here is fictional.

/// 30 November 2026, 9:30 a.m. in Sri Lanka.
final _now = DateTime.utc(2026, 11, 30, 4);

const _counts = MembershipCounts(
  male18Plus: 172,
  female18Plus: 196,
  maleUnder18: 24,
  femaleUnder18: 26,
);

const _october = MembershipCounts(
  male18Plus: 170,
  female18Plus: 193,
  maleUnder18: 24,
  femaleUnder18: 25,
);

MonthlySubmission _submission(
  String month, {
  MembershipCounts counts = _counts,
  MembershipCounts? current,
  List<MembershipCorrection> corrections = const [],
  String? pending,
}) => MonthlySubmission(
  id: 'sub-$month',
  month: month,
  original: counts,
  current: current ?? counts,
  corrected: current != null,
  submittedBy: 'Fictional Officer',
  submittedAt: _now.subtract(const Duration(days: 2)),
  corrections: corrections,
  pendingCorrectionId: pending,
);

MonthlyMembershipView _view({
  List<MonthlySubmission> submissions = const [],
  bool canSubmit = true,
  bool canCorrect = true,
  ProfileMembership profile = const ProfileMembership(),
}) {
  final current = submissions.where((s) => s.month == '2026-11').firstOrNull;
  return MonthlyMembershipView(
    societyId: 'soc-1',
    societyName: 'Fictional Village Society',
    reportingMonth: '2026-11',
    current: current,
    monthsOpen: canSubmit && current == null ? const ['2026-11'] : const [],
    submissions: submissions,
    profile: profile,
    excoSeats: 9,
    canSubmit: canSubmit && current == null,
    canRequestCorrection: canCorrect,
  );
}

/// Answers from fixed data and records what was sent.
class _FakeApi implements MonthlyMembershipApi {
  _FakeApi(this.current, {this.failures = const [], this.queue});

  MonthlyMembershipView current;
  CorrectionQueue? queue;
  final List<MembershipException> failures;
  int _failed = 0;
  final sentIds = <String>[];
  MembershipCounts? sentCounts;
  String? sentReason;
  final decisions = <String>[];

  MembershipException? _nextFailure() =>
      _failed < failures.length ? failures[_failed++] : null;

  @override
  Future<MonthlyMembershipView> view(String societyId) async => current;

  @override
  Future<MonthlySubmission> submit(
    String societyId, {
    required String month,
    required MembershipCounts counts,
    required String clientMutationId,
  }) async {
    sentIds.add(clientMutationId);
    final failure = _nextFailure();
    if (failure != null) throw failure;
    sentCounts = counts;
    final row = _submission(month, counts: counts);
    current = _view(submissions: [row, ...current.submissions]);
    return row;
  }

  @override
  Future<MonthlySubmission> requestCorrection(
    String submissionId, {
    required MembershipCounts counts,
    required String reason,
    required String clientMutationId,
  }) async {
    sentIds.add(clientMutationId);
    final failure = _nextFailure();
    if (failure != null) throw failure;
    sentCounts = counts;
    sentReason = reason;
    final row = _submission(
      '2026-11',
      pending: 'c1',
      corrections: [
        MembershipCorrection(
          id: 'c1',
          status: MembershipCorrectionStatus.pending,
          figures: counts,
          reason: reason,
          requestedBy: 'Fictional Officer',
          requestedAt: _now,
        ),
      ],
    );
    current = _view(submissions: [row]);
    return row;
  }

  @override
  Future<CorrectionQueue> corrections() async =>
      queue ?? const CorrectionQueue(waiting: [], decided: []);

  @override
  Future<MonthlySubmission> approveCorrection(
    String id, {
    String? comment,
  }) async {
    final failure = _nextFailure();
    if (failure != null) throw failure;
    decisions.add('approve:$id');
    queue = const CorrectionQueue(waiting: [], decided: []);
    return _submission('2026-11');
  }

  @override
  Future<MonthlySubmission> rejectCorrection(
    String id, {
    required String comment,
  }) async {
    decisions.add('reject:$id:$comment');
    queue = const CorrectionQueue(waiting: [], decided: []);
    return _submission('2026-11');
  }
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 1100) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light(), home: home));
  await tester.pumpAndSettle();
}

Widget _month(MonthlyMembershipApi api) =>
    MonthlyMembershipScreen(api: api, societyId: 'soc-1');

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _enter(WidgetTester tester, List<String> values) async {
  const keys = ['male18Plus', 'female18Plus', 'maleUnder18', 'femaleUnder18'];
  for (var i = 0; i < 4; i++) {
    await tester.enterText(
      find.byKey(ValueKey('membershipForm.${keys[i]}')),
      values[i],
    );
  }
  await tester.pump();
}

String _text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

final _waitingItem = CorrectionQueueItem(
  societyId: 'soc-1',
  societyName: 'Fictional Village Society',
  correction: MembershipCorrection(
    id: 'c9',
    status: MembershipCorrectionStatus.pending,
    figures: const MembershipCounts(
      male18Plus: 172,
      female18Plus: 196,
      maleUnder18: 24,
      femaleUnder18: 28,
    ),
    reason: 'Two girls who joined on 28 November were left out of the count.',
    requestedBy: 'N. Fictional',
    requestedAt: _now,
  ),
  submission: _submission('2026-11', pending: 'c9'),
);

void main() {
  testWidgets(
    'M06mm: the month, four counts, the total with a donut and the rules',
    (tester) async {
      final api = _FakeApi(
        _view(submissions: [_submission('2026-10', counts: _october)]),
      );
      await _pump(tester, _month(api));
      expect(find.text('November 2026'), findsOneWidget);
      expect(find.text('This Month'), findsOneWidget);
      expect(
        find.text('How Many Members at the End of November?'),
        findsOneWidget,
      );
      // Sarvodaya's labels and order: Male and Female first, the 0–17
      // groups below, each with its own icon, and no helper text.
      expect(find.textContaining('Count every member once'), findsNothing);
      final male = tester.getTopLeft(find.text('Male'));
      final female = tester.getTopLeft(find.text('Female'));
      final maleYoung = tester.getTopLeft(find.text('Male 0–17'));
      final femaleYoung = tester.getTopLeft(find.text('Female 0–17'));
      expect(male.dy, closeTo(female.dy, 4));
      expect(male.dx, lessThan(female.dx));
      expect(maleYoung.dy, closeTo(femaleYoung.dy, 4));
      expect(male.dy, lessThan(maleYoung.dy));
      for (final icon in [Icons.man, Icons.woman, Icons.boy, Icons.girl]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(find.text('Total Members'), findsOneWidget);
      expect(_text(tester, 'membershipForm.total'), '—');

      await _enter(tester, ['172', '196', '24', '26']);
      expect(_text(tester, 'membershipForm.total'), '418');
      // The month before, for comparison: 412 in October, 6 more now.
      expect(
        _text(tester, 'membershipForm.previous'),
        'Calculated · 412 in October (+6)',
      );
      expect(find.text('172 · 41%'), findsOneWidget);
      expect(find.text('196 · 47%'), findsOneWidget);
      expect(find.text('24 · 6%'), findsOneWidget);
      // The donut's accessible name lists every value and its share.
      final semantics = tester.ensureSemantics();
      expect(
        find.bySemanticsLabel(
          RegExp(r'Male 172 \(41%\).*Male 0–17 24 \(6%\).*Total 418'),
        ),
        findsOneWidget,
      );
      semantics.dispose();
      expect(
        find.textContaining('After you submit, November is locked'),
        findsOneWidget,
      );
      expect(find.text('Executive Committee Is Separate'), findsOneWidget);
      expect(find.text('Submit November Count'), findsOneWidget);
    },
  );

  testWidgets(
    'M06mc → M06ms: confirms in a sheet, sends once, then shows it locked',
    (tester) async {
      final api = _FakeApi(_view());
      await _pump(tester, _month(api));
      // Not whole numbers: refused before the sheet opens.
      await _enter(tester, ['40', '-1', '2.5', '']);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      expect(
        find.text('Enter a whole number from 0 to 100,000'),
        findsNWidgets(3),
      );
      expect(
        find.byKey(const ValueKey('membershipForm.confirm')),
        findsNothing,
      );

      await _enter(tester, ['172', '196', '24', '26']);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      expect(find.text('Submit the November Count?'), findsOneWidget);
      expect(
        find.text('Fictional Village Society · 418 members'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Once sent, the count is locked. Your SPC sees it straight away.',
        ),
        findsOneWidget,
      );
      // Check again closes the sheet without sending.
      await _tap(tester, find.text('Check Again'));
      expect(api.sentIds, isEmpty);

      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(api.sentCounts!.sameAs(_counts), isTrue);
      expect(find.text('Membership Sent'), findsOneWidget);
      expect(find.text('November Membership Sent'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
      expect(_text(tester, 'membership.monthlyTotal'), '418');
      expect(find.text('Locked. Ask your SPC to correct it.'), findsOneWidget);
      expect(find.text('Request a Correction'), findsOneWidget);
      expect(
        find.text('One update per month. December opens on 1 December.'),
        findsOneWidget,
      );
      expect(find.text('Back to My Society'), findsOneWidget);
    },
  );

  testWidgets('a failed send keeps the figures and retries with the same ID', (
    tester,
  ) async {
    final api = _FakeApi(
      _view(),
      failures: const [
        MembershipException('You are offline. Try again.', offline: true),
      ],
    );
    await _pump(tester, _month(api));
    await _enter(tester, ['172', '196', '24', '26']);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('You are offline. Try again.'), findsOneWidget);
    expect(_text(tester, 'membershipForm.total'), '418');

    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('November Membership Sent'), findsOneWidget);
    expect(api.sentIds, hasLength(2));
    expect(api.sentIds.toSet(), hasLength(1));
  });

  testWidgets(
    'M06mr → M06mrs: one count, a different number, a 10-character reason',
    (tester) async {
      final api = _FakeApi(_view(submissions: [_submission('2026-11')]));
      await _pump(tester, _month(api));
      await _tap(tester, find.text('Request a Correction'));
      expect(find.text('Which Count Is Wrong?'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('membershipCorrection.send')),
      );
      expect(find.text('Choose the count that is wrong'), findsOneWidget);
      expect(find.text('At least 10 characters · 0 used'), findsOneWidget);
      expect(api.sentIds, isEmpty);

      await _tap(
        tester,
        find.byKey(const ValueKey('membershipCorrection.group.femaleUnder18')),
      );
      // The number sent is shown read only; the same number is refused.
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('membershipCorrection.sent')),
          matching: find.text('26'),
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('membershipCorrection.number')),
        '26',
      );
      await tester.pump();
      expect(
        find.text('Enter a different number from the one sent'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('membershipCorrection.number')),
        '28',
      );
      await tester.enterText(
        find.byKey(const ValueKey('membershipCorrection.reason')),
        'Too short',
      );
      await tester.pump();
      expect(find.text('420 members (was 418)'), findsOneWidget);
      expect(find.text('At least 10 characters · 9 used'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipCorrection.send')),
      );
      expect(api.sentIds, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('membershipCorrection.reason')),
        'Two girls who joined on 28 November were left out of the count.',
      );
      await tester.pump();
      expect(
        find.textContaining('Until then, the November count stays at 418.'),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipCorrection.send')),
      );
      // Only the chosen count changed.
      expect(api.sentCounts!.femaleUnder18, 28);
      expect(api.sentCounts!.male18Plus, 172);
      expect(find.text('Correction Sent to Your SPC'), findsOneWidget);
      expect(find.text('Waiting for SPC'), findsOneWidget);
      expect(find.text('Female 0–17: 26 → 28'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('membershipCorrection.done')),
      );
      expect(
        find.byKey(const ValueKey('membershipMonthly.pending')),
        findsOneWidget,
      );
      expect(find.text('Request a Correction'), findsNothing);
    },
  );

  testWidgets(
    'history keeps the original and every correction with its decision',
    (tester) async {
      const fixed = MembershipCounts(
        male18Plus: 170,
        female18Plus: 193,
        maleUnder18: 24,
        femaleUnder18: 27,
      );
      final october = _submission(
        '2026-10',
        counts: _october,
        current: fixed,
        corrections: [
          MembershipCorrection(
            id: 'c2',
            status: MembershipCorrectionStatus.approved,
            figures: fixed,
            reason: 'Recounted with the register book',
            requestedBy: 'Fictional Officer',
            requestedAt: _now.subtract(const Duration(days: 20)),
            reviewedBy: 'Fictional SPC',
            reviewedAt: _now.subtract(const Duration(days: 19)),
          ),
          MembershipCorrection(
            id: 'c1',
            status: MembershipCorrectionStatus.rejected,
            figures: _october,
            reason: 'Typed it wrongly last time',
            requestedBy: 'Fictional Officer',
            requestedAt: _now.subtract(const Duration(days: 25)),
            reviewedBy: 'Fictional SPC',
            reviewedAt: _now.subtract(const Duration(days: 24)),
            reviewComment: 'These do not match the register',
          ),
        ],
      );
      await _pump(
        tester,
        _month(_FakeApi(_view(submissions: [october], canSubmit: false))),
      );
      expect(find.text('414 members · Corrected'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.history.2026-10')),
      );
      expect(find.text('Corrected'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('membershipDetail.original')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Declined'), 200);
      expect(find.text('Approved'), findsOneWidget);
      expect(find.text('Declined'), findsOneWidget);
      expect(
        find.textContaining('These do not match the register'),
        findsOneWidget,
      );
    },
  );

  testWidgets('older records show their figures with no invented split', (
    tester,
  ) async {
    await _pump(
      tester,
      _month(
        _FakeApi(
          _view(
            canSubmit: false,
            profile: const ProfileMembership(total: 120, female: 70, male: 50),
          ),
        ),
      ),
    );
    expect(find.text('Before Monthly Reporting'), findsOneWidget);
    expect(
      find.text(
        'Recorded without an age-by-gender split. No figures are guessed.',
      ),
      findsOneWidget,
    );
    expect(find.text('Not Submitted Yet'), findsOneWidget);
    expect(find.text('Male 0–17'), findsNothing);
  });

  testWidgets('someone who only views sees the count but no actions', (
    tester,
  ) async {
    await _pump(
      tester,
      _month(
        _FakeApi(
          _view(
            submissions: [_submission('2026-11')],
            canSubmit: false,
            canCorrect: false,
          ),
        ),
      ),
    );
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Request a Correction'), findsNothing);
    expect(
      find.byKey(const ValueKey('membershipMonthly.submit')),
      findsNothing,
    );
  });

  testWidgets(
    'M06mrv: the SPC sees sent and corrected, the change highlighted, and approves',
    (tester) async {
      final api = _FakeApi(
        _view(),
        queue: CorrectionQueue(waiting: [_waitingItem], decided: const []),
      );
      await _pump(tester, MembershipCorrectionsScreen(api: api));
      await _tap(tester, find.byKey(const ValueKey('membershipQueue.c9')));
      expect(
        find.text('N. Fictional asks to change the November count'),
        findsOneWidget,
      );
      expect(find.text('Sent'), findsOneWidget);
      expect(find.text('Corrected'), findsOneWidget);
      expect(find.text('28'), findsOneWidget);
      expect(find.text('420'), findsOneWidget);
      expect(
        find.text(
          'Two girls who joined on 28 November were left out of the count.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Declining keeps 418'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipReview.approve')),
      );
      expect(api.decisions, ['approve:c9']);
      // Back on the list, which is now empty.
      expect(find.text('Nothing to Review'), findsOneWidget);
    },
  );

  testWidgets('M06mrv: declining needs a reason for the Society Officer', (
    tester,
  ) async {
    final api = _FakeApi(
      _view(),
      queue: CorrectionQueue(waiting: [_waitingItem], decided: const []),
    );
    await _pump(tester, CorrectionReviewScreen(api: api, item: _waitingItem));
    await _tap(tester, find.byKey(const ValueKey('membershipReview.decline')));
    await _tap(
      tester,
      find.byKey(const ValueKey('membershipReview.declineSend')),
    );
    expect(find.text('Say why the correction is declined'), findsOneWidget);
    expect(api.decisions, isEmpty);
    await tester.enterText(
      find.byKey(const ValueKey('membershipReview.declineReason')),
      'The register shows 26',
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('membershipReview.declineSend')),
    );
    expect(api.decisions, ['reject:c9:The register shows 26']);
  });

  testWidgets('M06mrv: an already decided correction shows the API message', (
    tester,
  ) async {
    final api = _FakeApi(
      _view(),
      failures: const [
        MembershipException(
          'This correction was already reviewed',
          status: 409,
        ),
      ],
    );
    await _pump(tester, CorrectionReviewScreen(api: api, item: _waitingItem));
    await _tap(tester, find.byKey(const ValueKey('membershipReview.approve')));
    expect(find.text('This correction was already reviewed'), findsOneWidget);
  });

  test('reads the API answer, and a total is never sent', () {
    final view = MonthlyMembershipView.fromJson({
      'society': {'id': 'soc-1', 'name': 'Fictional Village Society'},
      'reportingMonth': '2026-11',
      'current': null,
      'monthsOpen': ['2026-11'],
      'submissions': [],
      'profile': {'total': 120, 'female': null, 'male': null, 'under18': null},
      'executiveCommittee': {'activeSeats': 9},
      'permissions': {
        'canSubmit': true,
        'canRequestCorrection': true,
        'canReview': false,
      },
    });
    expect(view.profile.total, 120);
    expect(view.profile.female, isNull);
    expect(_counts.toJson().containsKey('total'), isFalse);
    expect(percentOf(172, 418), 41);
    expect(percentOf(0, 0), 0);
  });

  test('the reporting month follows Sri Lanka time', () {
    expect(reportingMonthAt(DateTime.utc(2026, 11, 30, 18, 29)), '2026-11');
    expect(reportingMonthAt(DateTime.utc(2026, 11, 30, 18, 30)), '2026-12');
    expect(previousMonthOf('2027-01'), '2026-12');
  });

  const officer = AuthenticatedUser(
    id: 'officer',
    displayName: 'Fictional Officer',
    roles: [UserRole.societyOfficer],
    societyIds: ['soc-1'],
  );

  test('the demo answers like the API: this month once, then 409', () async {
    final api = DemoMonthlyMembershipApi(
      user: () => officer,
      clock: () => _now,
    );
    expect((await api.view('soc-1')).monthsOpen, ['2026-11']);
    await api.submit(
      'soc-1',
      month: '2026-11',
      counts: _counts,
      clientMutationId: 'a',
    );
    final again = await api.submit(
      'soc-1',
      month: '2026-11',
      counts: _counts,
      clientMutationId: 'a',
    );
    expect(again.month, '2026-11');
    await expectLater(
      api.submit(
        'soc-1',
        month: '2026-11',
        counts: _counts,
        clientMutationId: 'b',
      ),
      throwsA(
        isA<MembershipException>().having((e) => e.status, 'status', 409),
      ),
    );
    expect((await api.corrections()).waiting, hasLength(1));
    await api.approveCorrection('demo-correction');
    expect((await api.corrections()).waiting, isEmpty);
  });

  testWidgets(
    'from Members & Exco, a Society Officer submits the month (demo data)',
    (tester) async {
      tester.view.physicalSize = const Size(412, 2400) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final store = DemoStore(loadDelay: Duration.zero, clock: () => _now)
        ..switchDemoRole(UserRole.societyOfficer);
      await tester.pumpWidget(
        DemoScope(
          store: store,
          child: MaterialApp(
            theme: AppTheme.light(),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const SocietyRecordScreen(
              societyId: 'society-pahala-kosgama',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(Tab, 'Members & Exco'));
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('membership.monthly')));
      expect(
        find.text('How Many Members at the End of November?'),
        findsOneWidget,
      );
      // The demo society sent October, so the total is compared with it.
      await _enter(tester, ['10', '12', '3', '4']);
      expect(
        find.byKey(const ValueKey('membershipForm.previous')),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(find.text('November Membership Sent'), findsOneWidget);
      expect(find.text('Submitted'), findsOneWidget);
    },
  );

  test(
    'the demo lets only the assigned Society Officer submit or correct',
    () async {
      const spc = AuthenticatedUser(
        id: 'spc',
        displayName: 'Fictional SPC',
        roles: [UserRole.programmeCoordinator],
        societyIds: ['soc-1'],
      );
      final api = DemoMonthlyMembershipApi(user: () => spc, clock: () => _now);
      final view = await api.view('soc-1');
      expect(view.monthsOpen, isEmpty);
      expect(view.canSubmit, isFalse);
      expect(view.canRequestCorrection, isFalse);
      await expectLater(
        api.submit(
          'soc-1',
          month: '2026-11',
          counts: _counts,
          clientMutationId: 'x',
        ),
        throwsA(
          isA<MembershipException>().having((e) => e.status, 'status', 403),
        ),
      );
      await expectLater(
        api.requestCorrection(
          'demo-soc-1-2026-10',
          counts: _counts,
          reason: 'Not my society to correct',
          clientMutationId: 'y',
        ),
        throwsA(
          isA<MembershipException>().having((e) => e.status, 'status', 403),
        ),
      );
    },
  );

  testWidgets('changed figures after a failed send are a new request ID', (
    tester,
  ) async {
    final api = _FakeApi(
      _view(),
      failures: const [MembershipException('Offline', offline: true)],
    );
    await _pump(tester, _month(api));
    await _enter(tester, ['172', '196', '24', '26']);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(api.sentIds, hasLength(1));
    // The officer fixes a figure before trying again.
    await _enter(tester, ['172', '196', '24', '27']);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(api.sentIds, hasLength(2));
    expect(api.sentIds[0], isNot(api.sentIds[1]));
  });

  testWidgets('system Back after sending tells the screen below to refresh', (
    tester,
  ) async {
    final api = _FakeApi(_view());
    bool? result;
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await Navigator.of(context)
                .push<bool>(MaterialPageRoute(builder: (_) => _month(api)));
          },
          child: const Text('open'),
        ),
      ),
    );
    await _tap(tester, find.text('open'));
    await _enter(tester, ['172', '196', '24', '26']);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('November Membership Sent'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('the current month opens its details and correction history', (
    tester,
  ) async {
    final november = _submission(
      '2026-11',
      corrections: [
        MembershipCorrection(
          id: 'c3',
          status: MembershipCorrectionStatus.rejected,
          figures: const MembershipCounts(
            male18Plus: 170,
            female18Plus: 196,
            maleUnder18: 24,
            femaleUnder18: 26,
          ),
          reason: 'Corrected male and female split',
          requestedBy: 'Fictional Officer',
          requestedAt: _now,
          reviewedBy: 'Fictional SPC',
          reviewedAt: _now,
          reviewComment: 'Verified against register',
        ),
      ],
    );
    await _pump(tester, _month(_FakeApi(_view(submissions: [november]))));
    await _tap(
      tester,
      find.byKey(const ValueKey('membershipMonthly.currentDetails')),
    );
    expect(find.text('“Corrected male and female split”'), findsOneWidget);
    expect(find.textContaining('Verified against register'), findsOneWidget);
    // The correction lists its four counts.
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('membershipDetail.correction.c3')),
        matching: find.text('170'),
      ),
      findsOneWidget,
    );
  });
}
