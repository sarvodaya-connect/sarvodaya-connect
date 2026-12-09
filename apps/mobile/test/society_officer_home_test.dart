import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/society_officer_home_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/record_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Pumps the Prototype v4 M05 home for the demo Society Officer.
Future<DemoStore> _openHome(
  WidgetTester tester, {
  Size size = const Size(402, 874),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
    ..switchDemoRole(UserRole.societyOfficer);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const SocietyOfficerHomeScreen(
          societyId: 'society-pahala-kosgama',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  group('M05 Society Officer home', () {
    testWidgets('shows the society at a glance and the waiting grade request', (
      tester,
    ) async {
      await _openHome(tester);

      expect(
        find.textContaining('Society Officer · Pahala Kosgama SSS'),
        findsOneWidget,
      );
      // Mobile-wide cleanup: no "Your access" banner.
      expect(find.textContaining('Your access'), findsNothing);
      expect(find.text('Pahala Kosgama SSS'), findsOneWidget);
      expect(find.text('පහළ කොස්ගම සර්වෝදය සමිතිය'), findsOneWidget);
      // The card says where it leads instead of the S number and district.
      expect(find.text('Society Overview'), findsOneWidget);
      expect(find.text('S-104233 · Kurunegala'), findsNothing);
      expect(
        find.byWidgetPredicate((w) => w is GradeBadge && w.grade == 'B'),
        findsOneWidget,
      );
      expect(find.text('Members'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('25/25'), findsOneWidget);
      expect(
        find.textContaining('Grade change B → A requested by S. Karunaratne.'),
        findsOneWidget,
      );
      expect(find.textContaining('All changes synced · today'), findsOneWidget);
      // Who looks after the society, with the SPC's contact for its officer.
      expect(
        find.textContaining('S. Karunaratne', findRichText: true),
        findsWidgets,
      );
      expect(
        find.textContaining('+94 70 000 0102', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('R. Fernando', findRichText: true),
        findsOneWidget,
      );
      // SPC, SPC Contact and DM only: no DDM row.
      expect(find.text('DDM'), findsNothing);
      expect(find.text('P. Dissanayake'), findsNothing);
      expect(find.byTooltip('Call S. Karunaratne'), findsOneWidget);
    });

    testWidgets('shows the six actions in order under Manage Your Society', (
      tester,
    ) async {
      await _openHome(tester);
      final section = find.byKey(const ValueKey('officer.manage'));
      expect(
        find.descendant(
          of: section,
          matching: find.text('Manage Your Society'),
        ),
        findsOneWidget,
      );
      final labels = [
        'Add Activity',
        'Update Members',
        'Add Audit Report',
        'Report Disaster',
        'Add Society Business',
        'Add Member Business',
      ];
      // Reading order: row by row, left to right.
      final positions = [
        for (final label in labels)
          // The tile, not its label: labels sit centred in their tiles.
          tester.getTopLeft(
            find
                .ancestor(
                  of: find.descendant(of: section, matching: find.text(label)),
                  matching: find.byType(InkWell),
                )
                .first,
          ),
      ];
      for (var i = 1; i < positions.length; i++) {
        final (a, b) = (positions[i - 1], positions[i]);
        expect(
          b.dy > a.dy + 1 || (b.dy - a.dy).abs() <= 1 && b.dx > a.dx,
          isTrue,
          reason: '${labels[i]} comes after ${labels[i - 1]}',
        );
      }
      expect(find.text('Update Your Society'), findsNothing);
    });

    testWidgets('tapping the society card opens Society Overview', (
      tester,
    ) async {
      final store = await _openHome(tester);
      await tester.tap(find.text('Society Overview'));
      await tester.pumpAndSettle();
      expect(store.selectedTab, OfficerTabs.overview);
      expect(store.officerRecordTab, RecordTab.overview);
    });

    for (final (label, size, scale) in [
      ('a small phone', const Size(320, 568), 1.0),
      ('large text', const Size(375, 667), 1.3),
      ('a large phone', const Size(440, 956), 1.0),
    ]) {
      testWidgets('lays out without overflow on $label', (tester) async {
        await _openHome(tester, size: size, textScale: scale);
        expect(tester.takeException(), isNull);
        // V5 M40: the live incident comes first while one is open.
        expect(find.textContaining('Active Incident'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -1600));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Summary and Audit Report'), findsOneWidget);
      });
    }
  });
}
