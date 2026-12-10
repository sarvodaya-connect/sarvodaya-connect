import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/classification/methodology.dart';
import 'package:sarvodaya_connect_mobile/src/home/home_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/officer_nav_bar.dart';

import 'test_helpers.dart';

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home, {
  UserRole role = UserRole.programmeCoordinator,
  Size size = const Size(390, 2400),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
    ..switchDemoRole(role);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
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

const _item = ActivityQueueItem(
  id: 'a1',
  name: 'Cleaning Wells',
  status: ActivityStatus.waitingForSpc,
  year: 2027,
  month: 1,
  societyId: 's1',
  societyName: 'Pahala Kosgama SSS',
  totalParticipants: 10,
  catalogueRef: '1.1',
);

void main() {
  group('the methodology table (page 2)', () {
    test('has one icon and colour for each dimension and sector', () {
      expect(dimensionStyles.keys, ['SOCIAL', 'ECONOMIC', 'GOVERNANCE']);
      expect(sectorStyles.keys, sectorCodes);
      // Every category can be told apart by icon and by colour.
      final all = [...dimensionStyles.values, ...sectorStyles.values];
      expect({for (final s in sectorStyles.values) s.icon}.length, 10);
      expect({for (final s in all) s.colour}.length, all.length);
    });

    test('older stored sector names find the same style as their code', () {
      for (final (index, name) in sarvodayaSectors.indexed) {
        expect(sectorCodeOf(name), sectorCodes[index]);
      }
      expect(sectorCodeOf('ENVIRONMENT'), 'ENVIRONMENT');
      expect(sectorCodeOf('Something else'), isNull);
    });

    test('a catalogue activity keeps its primary and secondary entries', () {
      final c = ShownClassification.ofQueueItem(_item);
      expect(c.dimension, 'SOCIAL');
      expect(c.primarySector, 'HOUSING_AND_INFRASTRUCTURE');
      expect(c.secondarySectors, ['HEALTH_AND_NUTRITION']);
      expect(c.primarySdg, 6);
      expect(c.secondarySdgs, [3, 11]);
    });

    testWidgets('an unknown older sector stays, with the generic icon', (
      tester,
    ) async {
      const item = ActivityQueueItem(
        id: 'a2',
        name: 'Fish drying',
        status: ActivityStatus.approved,
        year: 2026,
        month: 3,
        societyId: 's1',
        societyName: 'Pahala Kosgama SSS',
        totalParticipants: 4,
        categories: ['Fisheries', 'Community education'],
      );
      final c = ShownClassification.ofQueueItem(item);
      expect(c.sectors, ['Fisheries', 'COMMUNITY_EDUCATION']);
      expect(sectorStyle('Fisheries').icon, Icons.category_outlined);
      await _pump(tester, Scaffold(body: ClassificationSummary(c)));
      // Shown exactly as recorded, next to the known sector.
      expect(find.text('Fisheries'), findsOneWidget);
      expect(find.text('Community Education'), findsOneWidget);
    });

    testWidgets('the summary shows primary large and secondary small', (
      tester,
    ) async {
      await _pump(
        tester,
        const Scaffold(
          body: ClassificationSummary(
            ShownClassification(
              dimension: 'SOCIAL',
              sectors: ['HOUSING_AND_INFRASTRUCTURE', 'HEALTH_AND_NUTRITION'],
              sdgs: [6, 3],
              primarySector: 'HOUSING_AND_INFRASTRUCTURE',
              primarySdg: 6,
            ),
          ),
        ),
      );
      for (final label in [
        'Dimension',
        'Primary Sector',
        'Secondary Sectors',
        'Primary SDG',
        'Secondary SDGs',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.byKey(const ValueKey('sdg.6.primary')), findsOneWidget);
      expect(find.byKey(const ValueKey('sdg.3')), findsOneWidget);
      final primary = tester.getSize(
        find.byKey(const ValueKey('sector.HOUSING_AND_INFRASTRUCTURE')),
      );
      final secondary = tester.getSize(
        find.byKey(const ValueKey('sector.HEALTH_AND_NUTRITION')),
      );
      expect(primary.height, greaterThan(secondary.height));
      expect(tester.takeException(), isNull);
    });
  });

  group('SPC Home', () {
    testWidgets('puts what needs the SPC first, with a way straight there', (
      tester,
    ) async {
      await _pump(tester, const RoleHomeScreen());
      final attention = find.byKey(const ValueKey('spc.attention'));
      final work = find.byKey(const ValueKey('spc.work'));
      expect(attention, findsOneWidget);
      expect(
        tester.getTopLeft(attention).dy,
        lessThan(tester.getTopLeft(work).dy),
      );
      await _tap(tester, find.byKey(const ValueKey('spc.attention.review')));
      expect(find.byType(ActivitiesToApproveScreen), findsOneWidget);
    });

    for (final (key, screen) in [
      ('spc.reviewActivities', ActivitiesToApproveScreen),
      ('spc.corrections', MembershipCorrectionsScreen),
      ('spc.programmes', NationalActivitiesScreen),
    ]) {
      testWidgets('Your Work: $key opens its screen', (tester) async {
        await _pump(tester, const RoleHomeScreen());
        await _tap(tester, find.byKey(ValueKey(key)));
        expect(find.byType(screen), findsOneWidget);
      });
    }

    for (final (name, size, scale) in const [
      ('a small phone with larger text', Size(320, 2400), 1.6),
      ('a large phone', Size(430, 2400), 1.0),
    ]) {
      testWidgets('lays out on $name', (tester) async {
        await _pump(
          tester,
          const RoleHomeScreen(),
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Review Activities'), findsOneWidget);
      });
    }

    testWidgets('the SPC bar has labelled, coloured tabs', (tester) async {
      final store = testStore()..switchDemoRole(UserRole.programmeCoordinator);
      await pumpApp(tester, store: store);
      final bar = tester.widget<OfficerNavBar>(find.byType(OfficerNavBar));
      expect([for (final i in bar.items) i.label], ['Home', 'Alerts', 'More']);
      await tester.tap(navTab('Alerts'));
      await tester.pumpAndSettle();
      expect(store.selectedTab, 1);
    });
  });

  group('SPC review', () {
    testWidgets('the queue card shows the classification and opens review', (
      tester,
    ) async {
      await _pump(tester, const ActivitiesToApproveScreen());
      expect(find.byKey(const ValueKey('queue.count')), findsOneWidget);
      final review = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('queue.review.'),
      );
      expect(review, findsWidgets);
      expect(find.byKey(const ValueKey('classification.strip')), findsWidgets);
      await _tap(tester, review.first);
      expect(find.byType(ActivityReviewScreen), findsOneWidget);
      // The activity's classification, with the methodology's icons.
      expect(find.byType(MethodologyIcon), findsWidgets);
    });
  });

  group('the same icons for every higher role', () {
    for (final role in [
      UserRole.programmeCoordinator,
      UserRole.districtManager,
      UserRole.hqAdmin,
    ]) {
      testWidgets('${role.name}: Programmes shows each sector icon', (
        tester,
      ) async {
        await _pump(
          tester,
          NationalActivitiesScreen(scoped: role != UserRole.hqAdmin),
          role: role,
        );
        for (final code in sectorCodes) {
          final icon = find.byKey(ValueKey('programmes.sector.$code'));
          expect(icon, findsOneWidget, reason: code);
          final shown = tester.widget<MethodologyIcon>(icon);
          expect(shown.style.icon, sectorStyle(code).icon);
          expect(shown.style.colour, sectorStyle(code).colour);
        }
      });
    }

    for (final (role, shown) in [
      (UserRole.societyOfficer, false),
      (UserRole.programmeCoordinator, true),
      (UserRole.districtManager, true),
    ]) {
      testWidgets('${role.name}: work plan rows ${shown ? 'show' : 'keep'} '
          '${shown ? 'the icons' : 'the officer layout'}', (tester) async {
        await _pump(
          tester,
          const SocietyRecordScreen(
            societyId: 'society-pahala-kosgama',
            initialTab: RecordTab.workPlan,
          ),
          role: role,
        );
        expect(
          find.byKey(const ValueKey('classification.strip')),
          shown ? findsWidgets : findsNothing,
        );
      });
    }
  });
}
