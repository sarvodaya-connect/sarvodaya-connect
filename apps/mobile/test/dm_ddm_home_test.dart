import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/district_access/district_access_screens.dart';
import 'package:sarvodaya_connect_mobile/src/home/home_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/economy/economy_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/officer_nav_bar.dart';

import 'test_helpers.dart';

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home, {
  required UserRole role,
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

Finder _key(String key) => find.byKey(ValueKey(key));

/// Real letter widths for the fit checks; the test font draws every letter
/// as a wide square. Roboto ships with every Flutter install.
Future<void> _loadRoboto() async {
  final fonts =
      '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final file in [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
  ]) {
    final bytes = File('$fonts/$file').readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

void main() {
  setUpAll(_loadRoboto);

  group('DM Home', () {
    testWidgets('puts what needs the DM first, then the district', (
      tester,
    ) async {
      await _pump(
        tester,
        const RoleHomeScreen(),
        role: UserRole.districtManager,
      );
      final attention = _key('role.attention');
      expect(attention, findsOneWidget);
      expect(
        tester.getTopLeft(attention).dy,
        lessThan(tester.getTopLeft(find.text('District Overview')).dy),
      );
      expect(_key('dm.work'), findsOneWidget);
    });

    for (final (key, needsUpdate) in [
      ('dm.attention.notUpdated', true),
      ('dm.attention.gradeRequests', false),
    ]) {
      testWidgets('$key opens the district list already filtered', (
        tester,
      ) async {
        await _pump(
          tester,
          const RoleHomeScreen(),
          role: UserRole.districtManager,
        );
        await _tap(tester, _key(key));
        final screen = tester.widget<DistrictSocietiesScreen>(
          find.byType(DistrictSocietiesScreen),
        );
        expect(screen.initialQuery!.needsUpdate, needsUpdate);
        expect(screen.initialQuery!.gradeRequest, !needsUpdate);
        // Its own page, with the way back.
        expect(find.byType(BackButton), findsOneWidget);
      });
    }

    for (final (key, screen) in [
      ('dm.programmes', NationalActivitiesScreen),
      ('dm.membership', RoleMembershipScreen),
      ('dm.audits', RoleAuditsScreen),
      ('dm.access', DistrictAccessScreen),
    ]) {
      testWidgets('$key opens its screen', (tester) async {
        await _pump(
          tester,
          const RoleHomeScreen(),
          role: UserRole.districtManager,
        );
        await _tap(tester, _key(key));
        expect(find.byType(screen), findsOneWidget);
      });
    }

    testWidgets('Societies opens the Societies tab, and the bar follows', (
      tester,
    ) async {
      final store = testStore()..switchDemoRole(UserRole.districtManager);
      await pumpApp(tester, store: store);
      final bar = tester.widget<OfficerNavBar>(find.byType(OfficerNavBar));
      expect(
        [for (final i in bar.items) i.label],
        ['Home', 'Societies', 'Access', 'Alerts', 'More'],
      );
      await _tap(tester, _key('dm.societies'));
      expect(store.selectedTab, 1);
      // The DM still creates societies there.
      expect(find.byType(FloatingActionButton), findsOneWidget);
      await tester.tap(navTab('Access'));
      await tester.pumpAndSettle();
      expect(find.byType(DistrictAccessScreen), findsOneWidget);
    });
  });

  group('DDM Home', () {
    testWidgets('an attention count filters their societies, and clears', (
      tester,
    ) async {
      await _pump(
        tester,
        const RoleHomeScreen(),
        role: UserRole.deputyDistrictManager,
      );
      final all = find.byType(GradeBadge).evaluate().length;
      await _tap(tester, _key('ddm.attention.notUpdated'));
      expect(_key('ddm.filter'), findsOneWidget);
      final filtered = find.byType(GradeBadge).evaluate().length;
      expect(filtered, lessThan(all));
      expect(find.text('90+ Days'), findsWidgets);
      // Clear the filter: every society again.
      await tester.tap(
        find.descendant(
          of: _key('ddm.filter'),
          matching: find.byTooltip('Clear All Filters'),
        ),
      );
      await tester.pumpAndSettle();
      expect(_key('ddm.filter'), findsNothing);
      expect(find.byType(GradeBadge).evaluate().length, all);
    });

    for (final (key, screen) in [
      ('ddm.programmes', NationalActivitiesScreen),
      ('ddm.membership', RoleMembershipScreen),
      ('ddm.audits', RoleAuditsScreen),
    ]) {
      testWidgets('$key opens its screen', (tester) async {
        await _pump(
          tester,
          const RoleHomeScreen(),
          role: UserRole.deputyDistrictManager,
        );
        await _tap(tester, _key(key));
        expect(find.byType(screen), findsOneWidget);
      });
    }

    testWidgets('the DDM bar has labelled tabs', (tester) async {
      final store = testStore()..switchDemoRole(UserRole.deputyDistrictManager);
      await pumpApp(tester, store: store);
      final bar = tester.widget<OfficerNavBar>(find.byType(OfficerNavBar));
      expect([for (final i in bar.items) i.label], ['Home', 'Alerts', 'More']);
    });
  });

  for (final role in [
    UserRole.districtManager,
    UserRole.deputyDistrictManager,
  ]) {
    for (final (name, size, scale) in const [
      ('a small phone with larger text', Size(320, 2600), 1.6),
      ('a large phone', Size(430, 2600), 1.0),
    ]) {
      testWidgets('${role.name} home lays out on $name', (tester) async {
        await _pump(
          tester,
          const RoleHomeScreen(),
          role: role,
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Your Work'), findsOneWidget);
        // Each attention label is on one line: no word broken in two.
        for (final label in ['Grade Requests', 'Not Updated 90d']) {
          final text = find.descendant(
            of: find.byKey(const ValueKey('role.attention')),
            matching: find.text(label),
          );
          if (text.evaluate().isEmpty) continue;
          final paragraph = tester.renderObject<RenderParagraph>(text);
          final lines = paragraph
              .getBoxesForSelection(
                TextSelection(baseOffset: 0, extentOffset: label.length),
              )
              .map((box) => box.top)
              .toSet();
          expect(lines.length, 1, reason: '$label wraps on $name');
        }
      });
    }
  }

  group('society details', () {
    testWidgets('the DDM gets the styled card and keeps Edit', (tester) async {
      await _pump(
        tester,
        const SocietyRecordScreen(
          societyId: 'society-pahala-kosgama',
          initialTab: RecordTab.membersExco,
        ),
        role: UserRole.deputyDistrictManager,
      );
      expect(find.text('Member Demographic'), findsOneWidget);
      expect(_key('membership.edit'), findsOneWidget);
    });

    testWidgets('the DM gets the styled card, view only', (tester) async {
      await _pump(
        tester,
        const SocietyRecordScreen(
          societyId: 'society-pahala-kosgama',
          initialTab: RecordTab.membersExco,
        ),
        role: UserRole.districtManager,
      );
      expect(find.text('Member Demographic'), findsOneWidget);
      expect(_key('membership.edit'), findsNothing);
    });

    testWidgets('business cards show industry icons to the DM', (tester) async {
      await _pump(
        tester,
        const SocietyRecordScreen(
          societyId: 'society-pahala-kosgama',
          initialTab: RecordTab.economy,
        ),
        role: UserRole.districtManager,
      );
      expect(find.byType(IndustryBadge), findsWidgets);
    });
  });
}
