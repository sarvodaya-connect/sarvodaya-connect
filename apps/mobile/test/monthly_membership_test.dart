import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_api.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/generated/app_localizations.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

/// Issue #273 (V6 M06mm, M06mr): monthly membership on the phone. Every
/// society, person and number here is fictional.

/// 5 December 2026, 9:30 a.m. in Sri Lanka.
final _now = DateTime.utc(2026, 12, 5, 4);

const _counts = MembershipCounts(
  male18Plus: 40,
  female18Plus: 52,
  maleUnder18: 18,
  femaleUnder18: 20,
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
  List<String> open = const ['2026-12', '2026-11'],
  bool canSubmit = true,
  bool canCorrect = true,
  ProfileMembership profile = const ProfileMembership(),
}) => MonthlyMembershipView(
  societyId: 'soc-1',
  societyName: 'Fictional Village Society',
  reportingMonth: '2026-12',
  current: submissions.where((s) => s.month == '2026-12').firstOrNull,
  monthsOpen: open,
  submissions: submissions,
  profile: profile,
  excoSeats: 9,
  canSubmit: canSubmit,
  canRequestCorrection: canCorrect,
);

/// Answers from fixed data and records what was sent.
class _FakeApi implements MonthlyMembershipApi {
  _FakeApi(this.current, {this.failures = const []});

  MonthlyMembershipView current;

  /// Thrown, in order, by the next sends.
  final List<MembershipException> failures;
  int _failed = 0;
  final sentIds = <String>[];
  MembershipCounts? sentCounts;
  String? sentReason;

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
    current = _view(
      submissions: [row, ...current.submissions],
      open: current.monthsOpen.where((m) => m != month).toList(),
    );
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
      '2026-12',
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
    current = _view(submissions: [row], open: const ['2026-11']);
    return row;
  }
}

Future<void> _pump(WidgetTester tester, MonthlyMembershipApi api) async {
  tester.view.physicalSize = const Size(390, 844) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: MonthlyMembershipScreen(api: api, societyId: 'soc-1'),
    ),
  );
  await tester.pumpAndSettle();
}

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

void main() {
  testWidgets(
    'M06mm: shows the reporting month, Exco apart, and submits after a check',
    (tester) async {
      final api = _FakeApi(_view());
      await _pump(tester, api);
      expect(find.text('December 2026'), findsOneWidget);
      expect(find.text('Not submitted yet'), findsOneWidget);
      expect(find.text('9 active seats'), findsOneWidget);
      expect(
        find.text(
          'Exco seats are counted separately and are not part of the members.',
        ),
        findsOneWidget,
      );
      // The month before can still be caught up on.
      expect(find.text('Submit November 2026'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      // Not whole numbers: refused before anything is sent.
      await _enter(tester, ['40', '-1', '2.5', '']);
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      expect(
        find.text('Enter a whole number from 0 to 100,000'),
        findsNWidgets(3),
      );
      expect(
        find.byKey(const ValueKey('membershipForm.total')),
        findsOneWidget,
      );
      expect(api.sentIds, isEmpty);

      // The total is worked out as the officer types.
      await _enter(tester, ['40', '52', '18', '20']);
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('membershipForm.total')))
            .data,
        '130',
      );
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      expect(find.text('Check the figures'), findsOneWidget);
      expect(find.text('Reporting month: December 2026'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'Female 18\+: 52')), findsOneWidget);
      semantics.dispose();
      expect(api.sentIds, isEmpty);

      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(find.text('Membership submitted'), findsOneWidget);
      expect(find.text('December 2026 · 130 members'), findsOneWidget);
      expect(api.sentCounts!.sameAs(_counts), isTrue);

      // Back on M06mm: the submitted state, with the figures and the total.
      await _tap(tester, find.text('Close').last);
      expect(find.text('Submitted'), findsOneWidget);
      expect(find.text('Not submitted yet'), findsNothing);
      expect(
        find.byKey(const ValueKey('membershipMonthly.submit')),
        findsNothing,
      );
      expect(find.text('Ask for a correction'), findsOneWidget);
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
    await _pump(tester, api);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _enter(tester, ['40', '52', '18', '20']);
    await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('You are offline. Try again.'), findsOneWidget);
    expect(find.text('Membership submitted'), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('Membership submitted'), findsOneWidget);
    expect(api.sentIds, hasLength(2));
    expect(api.sentIds.toSet(), hasLength(1));
  });

  testWidgets(
    'editing figures after a failed send uses a new request ID on retry',
    (tester) async {
      final api = _FakeApi(
        _view(),
        failures: const [
          MembershipException('Connection lost. Try again.', offline: true),
        ],
      );
      await _pump(tester, api);
      await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
      await _enter(tester, ['40', '52', '18', '20']);
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(api.sentIds, hasLength(1));

      await _tap(tester, find.byKey(const ValueKey('membershipForm.back')));
      await tester.enterText(
        find.byKey(const ValueKey('membershipForm.male18Plus')),
        '41',
      );
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(find.text('Membership submitted'), findsOneWidget);
      expect(api.sentIds, hasLength(2));
      expect(api.sentIds[0], isNot(api.sentIds[1]));
    },
  );

  testWidgets('system Back after a successful submission refreshes overview', (
    tester,
  ) async {
    final api = _FakeApi(_view());
    await _pump(tester, api);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _enter(tester, ['40', '52', '18', '20']);
    await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(find.text('Membership submitted'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Not submitted yet'), findsNothing);
  });

  testWidgets('an already submitted month says to ask for a correction', (
    tester,
  ) async {
    final api = _FakeApi(
      _view(),
      failures: const [
        MembershipException(
          'Membership for December 2026 was already submitted. Ask for a correction instead.',
          status: 409,
        ),
      ],
    );
    await _pump(tester, api);
    await _tap(tester, find.byKey(const ValueKey('membershipMonthly.submit')));
    await _enter(tester, ['1', '1', '1', '1']);
    await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
    await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
    expect(
      find.textContaining('Ask for a correction instead.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'M06mr: a correction needs changed figures and a reason, then waits',
    (tester) async {
      final api = _FakeApi(
        _view(submissions: [_submission('2026-12')], open: const ['2026-11']),
      );
      await _pump(tester, api);
      await _tap(tester, find.text('Ask for a correction'));
      // Starts from the current figures; unchanged is refused.
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      expect(
        find.text('These are the current figures. Change at least one.'),
        findsOneWidget,
      );
      expect(find.text('Say why, in a few words'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('membershipForm.male18Plus')),
        '39',
      );
      await tester.enterText(
        find.byKey(const ValueKey('membershipForm.reason')),
        'Two members were counted twice',
      );
      await tester.pump();
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      expect(find.text('“Two members were counted twice”'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(find.text('Correction sent to your SPC'), findsOneWidget);
      expect(find.text('December 2026 · 129 members'), findsOneWidget);
      expect(api.sentReason, 'Two members were counted twice');

      await _tap(tester, find.text('Close').last);
      expect(find.text('Correction waiting for the SPC'), findsOneWidget);
      expect(find.text('Ask for a correction'), findsNothing);
    },
  );

  testWidgets(
    'history keeps the original and every correction with its decision',
    (tester) async {
      const fixed = MembershipCounts(
        male18Plus: 39,
        female18Plus: 50,
        maleUnder18: 18,
        femaleUnder18: 20,
      );
      final november = _submission(
        '2026-11',
        current: fixed,
        corrections: [
          MembershipCorrection(
            id: 'c2',
            status: MembershipCorrectionStatus.approved,
            figures: fixed,
            reason: 'Recounted with the register',
            requestedBy: 'Fictional Officer',
            requestedAt: _now.subtract(const Duration(days: 1)),
            reviewedBy: 'Fictional SPC',
            reviewedAt: _now,
          ),
          MembershipCorrection(
            id: 'c1',
            status: MembershipCorrectionStatus.rejected,
            figures: _counts,
            reason: 'Typed wrongly',
            requestedBy: 'Fictional Officer',
            requestedAt: _now.subtract(const Duration(days: 3)),
            reviewedBy: 'Fictional SPC',
            reviewedAt: _now.subtract(const Duration(days: 2)),
            reviewComment: 'These do not match the register',
          ),
        ],
      );
      await _pump(tester, _FakeApi(_view(submissions: [november])));
      expect(find.text('127 members · Corrected'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.history.2026-11')),
      );
      expect(find.text('Counted now'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('membershipDetail.original')),
        findsOneWidget,
      );
      expect(find.text('Approved'), findsOneWidget);
      final approvedCard = find.byKey(
        const ValueKey('membershipDetail.correction.c2'),
      );
      expect(
        find.descendant(of: approvedCard, matching: find.text('39')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: approvedCard, matching: find.text('50')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(find.text('Not approved'), 200);
      expect(find.text('Not approved'), findsOneWidget);
      final rejectedCard = find.byKey(
        const ValueKey('membershipDetail.correction.c1'),
      );
      expect(
        find.descendant(of: rejectedCard, matching: find.text('40')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: rejectedCard, matching: find.text('52')),
        findsOneWidget,
      );
      expect(
        find.textContaining('These do not match the register'),
        findsOneWidget,
      );
    },
  );

  testWidgets('reporting month exposes its correction history detail screen', (
    tester,
  ) async {
    const fixed = MembershipCounts(
      male18Plus: 39,
      female18Plus: 53,
      maleUnder18: 18,
      femaleUnder18: 20,
    );
    final december = _submission(
      '2026-12',
      current: fixed,
      corrections: [
        MembershipCorrection(
          id: 'c-dec-1',
          status: MembershipCorrectionStatus.approved,
          figures: fixed,
          reason: 'Corrected male/female split',
          requestedBy: 'Fictional Officer',
          requestedAt: _now.subtract(const Duration(hours: 6)),
          reviewedBy: 'Fictional SPC',
          reviewedAt: _now,
          reviewComment: 'Verified against register',
        ),
      ],
    );
    await _pump(
      tester,
      _FakeApi(_view(submissions: [december], open: const ['2026-11'])),
    );
    // Earlier months still excludes the reporting month.
    expect(find.text('No months submitted yet.'), findsOneWidget);
    await _tap(
      tester,
      find.byKey(const ValueKey('membershipMonthly.currentDetails')),
    );
    expect(
      find.byKey(const ValueKey('membershipDetail.original')),
      findsOneWidget,
    );
    expect(find.text('Corrected male/female split'), findsNothing);
    expect(find.text('“Corrected male/female split”'), findsOneWidget);
    expect(find.textContaining('Verified against register'), findsOneWidget);
  });

  testWidgets('older records show their figures with no invented split', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeApi(
        _view(
          profile: const ProfileMembership(total: 120, female: 70, male: 50),
        ),
      ),
    );
    expect(find.text('Before monthly reporting'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(
      find.text(
        'Recorded without an age-by-gender split. No figures are guessed.',
      ),
      findsOneWidget,
    );
    expect(find.text('Male 18+'), findsNothing);
  });

  testWidgets('someone who only views sees figures but no actions', (
    tester,
  ) async {
    await _pump(
      tester,
      _FakeApi(
        _view(
          submissions: [_submission('2026-12')],
          open: const [],
          canSubmit: false,
          canCorrect: false,
        ),
      ),
    );
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Ask for a correction'), findsNothing);
    expect(find.textContaining('Submit '), findsNothing);
  });

  test('reads the API answer, and a total is never sent', () {
    final view = MonthlyMembershipView.fromJson({
      'society': {'id': 'soc-1', 'name': 'Fictional Village Society'},
      'reportingMonth': '2026-12',
      'current': null,
      'monthsOpen': ['2026-12'],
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
    expect(view.excoSeats, 9);
    expect(_counts.toJson().containsKey('total'), isFalse);
  });

  test('the reporting month follows Sri Lanka time', () {
    expect(reportingMonthAt(DateTime.utc(2026, 11, 30, 18, 29)), '2026-11');
    expect(reportingMonthAt(DateTime.utc(2026, 11, 30, 18, 30)), '2026-12');
    expect(previousMonthOf('2027-01'), '2026-12');
  });

  testWidgets('the demo answers like the API: once per month, then 409', (
    tester,
  ) async {
    const officer = AuthenticatedUser(
      id: 'officer-1',
      displayName: 'Fictional Officer',
      roles: [UserRole.societyOfficer],
      societyIds: ['soc-1'],
    );
    final api = DemoMonthlyMembershipApi(user: () => officer, clock: () => _now);
    final before = await api.view('soc-1');
    expect(before.monthsOpen, ['2026-12']);
    expect(before.canSubmit, isTrue);
    expect(before.canRequestCorrection, isTrue);
    await api.submit(
      'soc-1',
      month: '2026-12',
      counts: _counts,
      clientMutationId: 'a',
    );
    final again = await api.submit(
      'soc-1',
      month: '2026-12',
      counts: _counts,
      clientMutationId: 'a',
    );
    expect(again.month, '2026-12');
    await expectLater(
      api.submit(
        'soc-1',
        month: '2026-12',
        counts: _counts,
        clientMutationId: 'b',
      ),
      throwsA(
        isA<MembershipException>().having((e) => e.status, 'status', 409),
      ),
    );
  });

  test('the demo restricts submit and correction actions to the assigned officer', () async {
    const spc = AuthenticatedUser(
      id: 'spc-1',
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
        month: '2026-12',
        counts: _counts,
        clientMutationId: 'x',
      ),
      throwsA(
        isA<MembershipException>().having((e) => e.status, 'status', 403),
      ),
    );
    await expectLater(
      api.requestCorrection(
        view.submissions.first.id,
        counts: _counts,
        reason: 'Wrong count',
        clientMutationId: 'y',
      ),
      throwsA(
        isA<MembershipException>().having((e) => e.status, 'status', 403),
      ),
    );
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
      expect(find.text('December 2026'), findsOneWidget);
      // The demo society already submitted November.
      expect(
        find.byKey(const ValueKey('membershipMonthly.history.2026-11')),
        findsOneWidget,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('membershipMonthly.submit')),
      );
      await _enter(tester, ['10', '12', '3', '4']);
      await _tap(tester, find.byKey(const ValueKey('membershipForm.check')));
      await _tap(tester, find.byKey(const ValueKey('membershipForm.send')));
      expect(find.text('December 2026 · 29 members'), findsOneWidget);
      await _tap(tester, find.text('Close').last);
      expect(find.text('Submitted'), findsOneWidget);
    },
  );
}
