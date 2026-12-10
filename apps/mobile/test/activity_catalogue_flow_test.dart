import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/activity_l10n.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Issue #275 on the phone: the activity list, Other and the SPC's add-only
/// review. Demonstration data only; every society and person is fictional.

const _pahala = 'society-pahala-kosgama';

Future<void> _pump(WidgetTester tester, DemoStore store, Widget home) async {
  tester.view.physicalSize = const Size(412, 2400) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(theme: AppTheme.light(), home: home),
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

DemoStore _store(UserRole role) =>
    DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
      ..switchDemoRole(role);

const _wizard = ActivityWizardScreen(
  societyId: _pahala,
  societyName: 'Fictional Society',
  year: 2027,
);

/// Steps 2–4 with the least that is required, then Send.
Future<void> _finish(WidgetTester tester) async {
  await _tap(tester, find.text('Next: Participants'));
  await _tap(tester, find.text('Next: Resources'));
  await tester.enterText(find.byType(TextField).first, '5000');
  await _tap(tester, find.text('Next: Check'));
}

void main() {
  testWidgets('a catalogue activity: typed to find, its classification shown, '
      'description optional', (tester) async {
    final store = _store(UserRole.societyOfficer);
    await _pump(tester, store, _wizard);
    expect(find.text('Sector'), findsNothing);
    expect(find.text('Dimension'), findsNothing);

    await _tap(tester, find.byIcon(Icons.search));
    expect(find.text('Choose the Activity'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'tree');
    await tester.pumpAndSettle();
    expect(find.text('Other: Not in the List'), findsOneWidget);
    await _tap(
      tester,
      find.text('Organising Tree-Planting And Reforestation Campaigns'),
    );

    expect(
      find.text('10.1 · Organising Tree-Planting And Reforestation Campaigns'),
      findsOneWidget,
    );
    expect(find.text('Applied Automatically'), findsOneWidget);
    expect(
      find.text('Programme Area 10 · Environmental Conservation'),
      findsOneWidget,
    );
    expect(find.text('Social · Environment · SDG 13, SDG 15'), findsOneWidget);
    expect(find.textContaining('Description (Optional)'), findsOneWidget);

    await _finish(tester);
    expect(find.text('10.1'), findsOneWidget);
    expect(find.text('Environment'), findsWidgets);
    await _tap(tester, find.text('Send to SPC'));
    expect(find.text('Sent to Your SPC'), findsOneWidget);

    final plan = await store.societyRecords.fetchWorkPlan(_pahala, year: 2027);
    final saved = plan.activities.firstWhere((a) => a.catalogueRef == '10.1');
    expect(saved.name, 'Organising Tree-Planting And Reforestation Campaigns');
    expect(saved.description, isEmpty);
    expect(saved.appliedCategories, ['ENVIRONMENT']);
    expect(saved.appliedSdgs, [15, 13]);
    expect(saved.sector, isNull);
  });

  testWidgets('Other needs a title and a description of at least 10 '
      'characters', (tester) async {
    final store = _store(UserRole.societyOfficer);
    await _pump(tester, store, _wizard);
    await _tap(tester, find.text('Next: Participants'));
    expect(
      find.text('Choose an activity from the list, or choose Other.'),
      findsOneWidget,
    );

    await _tap(tester, find.byIcon(Icons.search));
    await tester.enterText(find.byType(TextField), 'pond survey');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'No activity in the list matches “pond survey”. '
        'Choose Other to describe it.',
      ),
      findsOneWidget,
    );
    await _tap(tester, find.text('Other: Not in the List'));
    expect(find.textContaining('Activity Title'), findsOneWidget);
    await _tap(tester, find.text('Next: Participants'));
    expect(
      find.text('Enter the activity title (at least 3 characters).'),
      findsOneWidget,
    );
    expect(
      find.text('Describe the activity in at least 10 characters.'),
      findsOneWidget,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Fictional pond survey');
    await tester.enterText(fields.at(1), 'Too short');
    await _tap(tester, find.text('Next: Participants'));
    expect(
      find.text('Describe the activity in at least 10 characters.'),
      findsOneWidget,
    );
    await tester.enterText(
      fields.at(1),
      'Fictional survey of the village pond.',
    );
    await _finish(tester);
    expect(find.text('Other: Not in the Activity List'), findsOneWidget);
    await _tap(tester, find.text('Send to SPC'));
    final plan = await store.societyRecords.fetchWorkPlan(_pahala, year: 2027);
    final saved = plan.activities.firstWhere((a) => a.isOther);
    expect(saved.name, 'Fictional pond survey');
    expect(saved.appliedCategories, isEmpty);
  });

  Future<(DemoStore, String)> sent(ActivityInput input) async {
    final store = _store(UserRole.societyOfficer);
    final detail = await store.societyRecords.createActivity(_pahala, input);
    store.switchDemoRole(UserRole.programmeCoordinator);
    return (store, detail.activity.id);
  }

  testWidgets('the SPC keeps the applied classification and adds to it', (
    tester,
  ) async {
    final (store, id) = await sent(
      const ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: '10.1',
        name: '',
        description: '',
        allocatedCost: 0,
      ),
    );
    await _pump(tester, store, ActivityReviewScreen(activityId: id));
    expect(
      find.textContaining('Applied automatically from activity 10.1'),
      findsOneWidget,
    );
    final fixed = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Environment · Fixed'),
    );
    expect(fixed.selected, isTrue);
    expect(fixed.onSelected, isNull);
    expect(find.bySemanticsLabel(RegExp(r'^SDG 15.*Fixed$')), findsOneWidget);
    // Issue #171: a screen reader can tap a goal it may change, not a fixed one.
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^SDG 4\b'))),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp(r'^SDG 15.*Fixed$'))),
      isSemantics(isButton: true, hasTapAction: false),
    );

    await _tap(tester, find.widgetWithText(FilterChip, 'Community Education'));
    expect(
      find.widgetWithText(FilterChip, 'Community Education · Added by You'),
      findsOneWidget,
    );
    await _tap(tester, find.bySemanticsLabel(RegExp(r'^SDG 4\b')));
    await _tap(tester, find.text('Approve'));

    // Issue #171: the approved screen shows the classification that was saved.
    expect(find.text('Activity approved'), findsOneWidget);
    expect(find.text('Social'), findsOneWidget);
    expect(find.text('Community education, Environment'), findsOneWidget);
    expect(find.textContaining('SDG 13 ·'), findsOneWidget);

    final detail = await store.societyRecords.fetchActivity(id);
    expect(detail.activity.status, ActivityStatus.approved);
    expect(detail.activity.categories, ['COMMUNITY_EDUCATION', 'ENVIRONMENT']);
    expect(detail.activity.sdgs, [4, 13, 15]);
    expect(detail.activity.dimension, ActivityDimension.social);
  });

  testWidgets('Other: the SPC chooses one dimension, sectors and SDGs', (
    tester,
  ) async {
    final (store, id) = await sent(
      const ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: otherActivityRef,
        name: 'Fictional pond survey',
        description: 'Fictional survey of the village pond.',
        allocatedCost: 0,
      ),
    );
    await _pump(tester, store, ActivityReviewScreen(activityId: id));
    expect(find.textContaining('so nothing was applied'), findsOneWidget);
    await _tap(tester, find.text('Approve'));
    expect(find.text('Choose one dimension.'), findsWidgets);
    await _tap(tester, find.widgetWithText(ChoiceChip, 'Social'));
    await _tap(tester, find.text('Approve'));
    expect(find.text('Choose at least one sector.'), findsWidgets);
    await _tap(tester, find.widgetWithText(FilterChip, 'Environment'));
    await _tap(tester, find.text('Approve'));
    expect(find.text('Choose at least one UN SDG to approve.'), findsWidgets);
    await _tap(tester, find.bySemanticsLabel(RegExp(r'^SDG 6\b')));
    await _tap(tester, find.text('Approve'));

    final detail = await store.societyRecords.fetchActivity(id);
    expect(detail.activity.status, ActivityStatus.approved);
    expect(detail.activity.dimension, ActivityDimension.social);
    expect(detail.activity.categories, ['ENVIRONMENT']);
    expect(detail.activity.sdgs, [6]);
  });

  test('sends the reviewed version even when there are no additions', () {
    const version = '2026-12-05T13:10:00.000Z';
    expect(const ActivityApproval(reviewedVersion: version).toJson(), {
      'reviewedVersion': version,
    });
  });

  test(
    'the demo refuses an approval of a version the officer changed',
    () async {
      const input = ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: '2.1',
        name: '',
        description: '',
        allocatedCost: 0,
      );
      final (store, id) = await sent(input);
      final read = await store.societyRecords.fetchActivity(id);
      // The officer switches it to another activity while the SPC reviews.
      store.switchDemoRole(UserRole.societyOfficer);
      await store.societyRecords.updateActivity(
        _pahala,
        id,
        const ActivityInput(
          year: 2027,
          month: 4,
          catalogueRef: '2.2',
          name: '',
          description: '',
          allocatedCost: 0,
        ),
      );
      store.switchDemoRole(UserRole.programmeCoordinator);
      await expectLater(
        store.societyRecords.approveActivity(
          id,
          ActivityApproval(reviewedVersion: read.version),
        ),
        throwsA(
          isA<SocietyRecordException>().having((e) => e.status, 'status', 409),
        ),
      );
      final current = await store.societyRecords.fetchActivity(id);
      expect(current.version, isNot(read.version));
      final approved = await store.societyRecords.approveActivity(
        id,
        ActivityApproval(reviewedVersion: current.version),
      );
      expect(approved.activity.catalogueRef, '2.2');
    },
  );

  testWidgets('an unknown older sector is shown as recorded', (tester) async {
    late String? shown;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            shown = context.l10n.activitySectors(
              const WorkPlanActivity(
                month: 4,
                name: 'Fictional fish market day',
                allocatedCost: 0,
                sector: 'Fisheries',
              ),
            );
            return const SizedBox();
          },
        ),
      ),
    );
    expect(shown, 'Fisheries');
  });

  test('sends a catalogue reference, Other, or the earlier fields', () {
    expect(
      const ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: '10.1',
        name: 'Ignored',
        description: ' ',
        allocatedCost: 0,
      ).toJson(),
      {'year': 2027, 'month': 4, 'catalogueRef': '10.1', 'allocatedCost': 0.0},
    );
    expect(
      const ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: otherActivityRef,
        name: ' Pond survey ',
        description: 'Fictional pond survey.',
        allocatedCost: 0,
      ).toJson(),
      containsPair('name', 'Pond survey'),
    );
    expect(
      const ActivityInput(
        year: 2027,
        month: 4,
        name: 'Camp',
        description: 'Fictional youth camp.',
        sector: 'Culture',
        dimension: ActivityDimension.social,
        allocatedCost: 0,
      ).toJson(),
      allOf(containsPair('sector', 'Culture'), isNot(contains('catalogueRef'))),
    );
    expect(const ActivityApproval(categories: ['CULTURE']).toJson(), {
      'categories': ['CULTURE'],
    });
  });
}
