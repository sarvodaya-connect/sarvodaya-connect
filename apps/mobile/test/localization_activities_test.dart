import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/activity_l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n_format.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/demo_society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Issue #108 phase 5 on the phone: the work plan, adding an activity and the
/// SPC's approval in Sinhala and Tamil. Everyone, every society and every
/// activity here is fictional. The Sinhala and Tamil are unreviewed drafts.

const _pahala = 'society-pahala-kosgama';

/// Sending fails the way the request layer reports a server error: with the
/// app's own English sentence, marked as a client failure.
class _ServerFailure extends DemoSocietyRecordApi {
  _ServerFailure({required super.user, required super.clock})
    : super(delay: Duration.zero);

  @override
  Future<ActivityDetail> createActivity(
    String societyId,
    ActivityInput input,
  ) async => throw const SocietyRecordException(
    'Something went wrong on the server. Try again.',
    failure: ClientFailure.server,
  );
}

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home, {
  required String code,
  required UserRole role,
  Size size = const Size(412, 2600),
  double textScale = 1,
  SocietyRecordApi Function(AuthenticatedUser? Function() user)? records,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  if (textScale != 1) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }
  DemoStore? holder;
  final store = DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    societyRecordApi: records?.call(() => holder?.user),
  )..switchDemoRole(role);
  holder = store;
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        locale: Locale(code),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Every piece of text on screen, from plain and rich text alike.
List<String> _texts(WidgetTester tester) => [
  for (final widget in tester.widgetList<RichText>(find.byType(RichText)))
    widget.text.toPlainText(),
];

void _noEnglish(WidgetTester tester, List<String> english) {
  final shown = _texts(tester);
  for (final phrase in english) {
    expect(
      shown.where((text) => text.contains(phrase)),
      isEmpty,
      reason: '"$phrase" is still in English',
    );
  }
}

void main() {
  test('English keeps the wording the screens showed before', () {
    final l = lookupAppLocalizations(const Locale('en'));
    expect(l.monthName(9), 'September');
    expect(l.monthShort(9), 'Sep');
    expect(l.monthYear(9, 2027), 'September 2027');
    expect(l.sectorOption('Community education'), '1 · Community education');
    expect(l.dimension(ActivityDimension.social), 'Social');
    expect(l.sdg(4), 'Quality Education');
    expect(l.sdgLabel(4, selected: true), 'SDG 4: Quality Education, selected');
    expect(l.lkr(18000), 'LKR 18,000');
    expect(l.countText(1200), '1200');
    expect(l.wpActivities(1), '1 activity');
    expect(l.actQueueSubtitle(3, '1'), '1 waiting · your 3 societies');
  });

  for (final code in ['si', 'ta']) {
    group('in $code', () {
      final l = lookupAppLocalizations(Locale(code));

      test('stored values keep their meaning', () {
        // A sector the app does not know stays as stored.
        expect(l.sector('Fisheries'), 'Fisheries');
        expect(l.sector('Community education'), l.progSector1);
      });

      testWidgets('the Society Officer\'s work plan and calendar (M09, M09c)', (
        tester,
      ) async {
        await _pump(
          tester,
          const SocietyRecordScreen(
            societyId: _pahala,
            initialTab: RecordTab.workPlan,
          ),
          code: code,
          role: UserRole.societyOfficer,
        );
        expect(find.text(l.wpNotPayments), findsOneWidget);
        expect(find.widgetWithText(FilledButton, l.wpAdd), findsOneWidget);
        // Activity names stay as the Society Officer wrote them.
        expect(find.text('Youth leadership camp'), findsOneWidget);
        expect(find.textContaining(l.actStatusApproved), findsWidgets);
        _noEnglish(tester, [
          'Annual Work Plan',
          'Activities Planned',
          'approved',
          'Not payments',
          'Waiting for SPC',
          'Approved',
          'September',
        ]);

        await _tap(tester, find.text(l.wpCalendar));
        expect(find.text(l.wpNothingPlanned), findsWidgets);
        _noEnglish(tester, ['Nothing planned', 'Allocated in the plan']);
      });

      testWidgets('adding an activity in four steps (M09a–M09d, M09s)', (
        tester,
      ) async {
        await _pump(
          tester,
          const SocietyRecordScreen(
            societyId: _pahala,
            initialTab: RecordTab.workPlan,
          ),
          code: code,
          role: UserRole.societyOfficer,
        );
        await _tap(tester, find.widgetWithText(FilledButton, l.wpAdd));
        expect(find.text(l.actStepOf('1')), findsOneWidget);
        expect(find.textContaining(l.actFieldActivity), findsOneWidget);
        // Month names come from the language once its date data is loaded.
        expect(
          find.textContaining(
            lookupAppLocalizations(Locale(code)).monthName(1),
          ),
          findsWidgets,
        );
        _noEnglish(tester, [
          'STEP 1',
          // "Activity name" changed for #275 and awaits the #108 pass.
          'Details and sector',
          'One of the 10',
          'January',
          'Social',
          'Cancel',
        ]);

        // The app's own validation is translated.
        await _tap(tester, find.text(l.actNextPeople));
        expect(find.text(l.actChooseActivity), findsOneWidget);
        await _tap(tester, find.byIcon(Icons.search));
        await tester.enterText(find.byType(TextField), 'coir rope');
        await tester.pumpAndSettle();
        await _tap(tester, find.text(l.actPickOther));

        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Coir rope training');
        await tester.enterText(
          fields.at(1),
          'Two days of coir rope training for women members.',
        );
        await _tap(tester, find.text(l.actNextPeople));
        expect(find.text(l.actStepPeople), findsOneWidget);
        await _tap(
          tester,
          find.byTooltip(l.actMore(l.actFemale).toLowerCase()),
        );
        _noEnglish(tester, [
          'Female participants',
          'Members and volunteers',
          'Total participants',
          'Your SPC chooses',
        ]);
        await _tap(tester, find.text(l.actNextResources));

        await tester.enterText(find.byType(TextField).first, '18000');
        await _tap(tester, find.text(l.actNextCheck));
        expect(find.text(l.actStepCheck), findsWidgets);
        expect(find.text(l.actCostPlanning(l.lkr(18000))), findsOneWidget);
        // "This goes to …" changed for #275 and awaits the #108 pass.
        _noEnglish(tester, ['(planning)', 'Change']);

        await _tap(tester, find.text(l.actSendToSpc));
        expect(find.text(l.actSentTitle), findsOneWidget);
        expect(find.textContaining('Coir rope training'), findsOneWidget);
        _noEnglish(tester, ['Sent to Your SPC', 'Back to work plan']);
      });

      testWidgets('the SPC reviews and approves (M50, M51, M52)', (
        tester,
      ) async {
        await _pump(
          tester,
          const ActivitiesToApproveScreen(),
          code: code,
          role: UserRole.programmeCoordinator,
        );
        expect(find.text(l.actQueueTitle), findsOneWidget);
        expect(find.text(l.actApprovedRecently), findsOneWidget);
        expect(find.text(l.progSdg6), findsWidgets);
        _noEnglish(tester, [
          'Activities to Approve',
          'Waiting for You',
          'Approved Recently',
          'Clean Water and Sanitation',
          'Society Officers create',
        ]);

        await _tap(tester, find.text('Youth leadership camp'));
        expect(find.text(l.actReviewTitle), findsOneWidget);
        expect(find.bySemanticsLabel(l.sdgLabel(1)), findsOneWidget);

        await _tap(tester, find.widgetWithText(FilledButton, l.actApprove));
        // In the note and, since #275, by the buttons as well.
        expect(find.text(l.actChooseOne), findsWidgets);

        await _tap(tester, find.bySemanticsLabel(l.sdgLabel(4)));
        expect(
          find.bySemanticsLabel(l.sdgLabel(4, selected: true)),
          findsOneWidget,
        );
        expect(find.text(l.actTapGoals(l.countText(1))), findsOneWidget);
        _noEnglish(tester, [
          'Review Activity',
          'Participants and Beneficiaries',
          'Allocated cost',
          'Tap every goal',
          'Quality Education',
          'Send back',
        ]);

        await _tap(tester, find.widgetWithText(FilledButton, l.actApprove));
        expect(find.text(l.actApprovedTitle), findsOneWidget);
        expect(find.text('SDG 4 · ${l.progSdg4}'), findsOneWidget);
        _noEnglish(tester, ['Activity approved', 'It now counts', 'Done']);
      });

      testWidgets('the SPC sends an activity back (M51b)', (tester) async {
        await _pump(
          tester,
          const ActivitiesToApproveScreen(),
          code: code,
          role: UserRole.programmeCoordinator,
        );
        await _tap(tester, find.text('Youth leadership camp'));
        await _tap(tester, find.widgetWithText(OutlinedButton, l.actSendBack));
        expect(
          find.text(l.actSendBackTitle('Nimali Wijesinghe')),
          findsOneWidget,
        );
        expect(find.text(l.actWhatChange), findsOneWidget);
        _noEnglish(tester, ['Send Back to', 'What should change', 'Cancel']);
        await _tap(tester, find.widgetWithText(FilledButton, l.actSendBack));
        expect(find.text(l.actNothingWaiting), findsOneWidget);
      });

      testWidgets('a server failure while sending is said in $code', (
        tester,
      ) async {
        await _pump(
          tester,
          const ActivityWizardScreen(
            societyId: _pahala,
            societyName: 'Pahala Kosgama SSS',
            year: 2027,
          ),
          code: code,
          role: UserRole.societyOfficer,
          records: (user) => _ServerFailure(user: user, clock: () => demoNow),
        );
        await _tap(tester, find.byIcon(Icons.search));
        await tester.enterText(find.byType(TextField), 'coir rope');
        await tester.pumpAndSettle();
        await _tap(tester, find.text(l.actPickOther));
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Coir rope training');
        await tester.enterText(
          fields.at(1),
          'Two days of coir rope training for women members.',
        );
        await _tap(tester, find.text(l.actNextPeople));
        await _tap(tester, find.text(l.actNextResources));
        await tester.enterText(find.byType(TextField).first, '18000');
        await _tap(tester, find.text(l.actNextCheck));
        await _tap(tester, find.text(l.actSendToSpc));

        expect(find.text(l.actNotSent), findsOneWidget);
        expect(
          find.text(l.actFailureKept(l.failure(ClientFailure.server))),
          findsOneWidget,
        );
        _noEnglish(tester, ['Something went wrong', 'Nothing you entered']);
      });

      testWidgets('only SPCs approve, said in $code', (tester) async {
        await _pump(
          tester,
          const ActivitiesToApproveScreen(),
          code: code,
          role: UserRole.societyOfficer,
        );
        expect(find.text(l.actOnlySpcTitle), findsOneWidget);
      });

      testWidgets('long labels fit a 320 px phone with large text', (
        tester,
      ) async {
        await _pump(
          tester,
          const SocietyRecordScreen(
            societyId: _pahala,
            initialTab: RecordTab.workPlan,
          ),
          code: code,
          role: UserRole.societyOfficer,
          size: const Size(320, 568),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        await _tap(tester, find.widgetWithText(FilledButton, l.wpAdd));
        expect(tester.takeException(), isNull);

        final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
          ..switchDemoRole(UserRole.programmeCoordinator);
        final queue = await store.societyRecords.fetchActivityQueue();
        // A fresh app, so the wizard pushed above is not left on top.
        await tester.pumpWidget(const SizedBox.shrink());
        await _pump(
          tester,
          ActivityReviewScreen(activityId: queue.waiting.first.id),
          code: code,
          role: UserRole.programmeCoordinator,
          size: const Size(320, 568),
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(ActivityReviewScreen), findsOneWidget);
        expect(find.byType(ActivityWizardScreen), findsNothing);
        await tester.drag(find.byType(ListView).first, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  }
}
