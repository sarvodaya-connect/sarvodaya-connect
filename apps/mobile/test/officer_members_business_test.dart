import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/economy/economy_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/membership_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/record_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

const _pahala = 'society-pahala-kosgama';

/// The society record on its own, as [role], on a [width]-wide phone.
Future<void> _record(
  WidgetTester tester, {
  UserRole role = UserRole.societyOfficer,
  int tab = RecordTab.membersExco,
  double width = 390,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 2600) * 3;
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
        home: SocietyRecordScreen(societyId: _pahala, initialTab: tab),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder get _card => find.ancestor(
  of: find.text('Member Demographic'),
  matching: find.byType(RecordCard),
);

void main() {
  group('Member Demographic (Society Officer)', () {
    testWidgets('Monthly Membership is inside the card, with its reminder', (
      tester,
    ) async {
      await _record(tester);
      expect(_card, findsOneWidget);
      final monthly = find.descendant(
        of: _card,
        matching: find.byKey(const ValueKey('membership.monthly')),
      );
      expect(monthly, findsOneWidget);
      expect(
        find.descendant(
          of: _card,
          matching: find.text('Update Membership Each Month'),
        ),
        findsOneWidget,
      );
      // Only one way in: no second Monthly Membership link below the card.
      expect(find.byKey(const ValueKey('membership.monthly')), findsOneWidget);
      await tester.tap(monthly);
      await tester.pumpAndSettle();
      expect(find.byType(MonthlyMembershipScreen), findsOneWidget);
    });

    testWidgets('no Edit and no "counted in the total" line; Families stays', (
      tester,
    ) async {
      await _record(tester);
      expect(find.byKey(const ValueKey('membership.edit')), findsNothing);
      expect(find.textContaining('counted in the total'), findsNothing);
      expect(find.textContaining('Families'), findsWidgets);
      // The total, beside its group illustration.
      expect(
        find.descendant(of: _card, matching: find.byIcon(Icons.groups_rounded)),
        findsOneWidget,
      );
    });

    testWidgets('Overview shows the same card with Monthly Membership', (
      tester,
    ) async {
      await _record(tester, tab: RecordTab.overview);
      expect(
        find.descendant(
          of: _card,
          matching: find.byKey(const ValueKey('membership.monthly')),
        ),
        findsOneWidget,
      );
    });

    for (final (name, width, scale) in const [
      ('normal text', 390.0, 1.0),
      ('larger text on a small phone', 320.0, 1.6),
    ]) {
      testWidgets('the three tiles are the same size with $name', (
        tester,
      ) async {
        await _record(tester, width: width, textScale: scale);
        expect(tester.takeException(), isNull);
        final tiles = [
          for (final key in ['female', 'male', 'young'])
            tester.getSize(find.byKey(ValueKey('membership.figure.$key'))),
        ];
        for (final size in tiles.skip(1)) {
          expect(size.width, moreOrLessEquals(tiles.first.width, epsilon: 1));
          expect(size.height, tiles.first.height);
        }
        // Each label is shown whole.
        for (final label in [
          'Female Members',
          'Male Members',
          'Members 0–17',
        ]) {
          expect(find.text(label), findsOneWidget);
        }
      });
    }
  });

  testWidgets('other roles keep their Members card and Edit', (tester) async {
    await _record(tester, role: UserRole.programmeCoordinator);
    expect(find.text('Member Demographic'), findsNothing);
    expect(find.byKey(const ValueKey('membership.edit')), findsOneWidget);
    expect(find.byKey(const ValueKey('membership.monthly')), findsOneWidget);
  });

  testWidgets('business cards show their industry icon to the officer', (
    tester,
  ) async {
    await _record(tester, tab: RecordTab.economy);
    expect(find.byType(IndustryBadge), findsWidgets);
    // Kosgama Dairy Collective: the livestock and dairy icon.
    expect(
      find.byKey(const ValueKey('industry.LIVESTOCK_DAIRY')),
      findsWidgets,
    );
  });

  testWidgets('other roles see business cards as before', (tester) async {
    await _record(
      tester,
      role: UserRole.districtManager,
      tab: RecordTab.economy,
    );
    expect(find.byType(IndustryBadge), findsNothing);
  });

  testWidgets('no "Your access" strip on the record for someone who edits', (
    tester,
  ) async {
    await _record(tester, tab: RecordTab.overview);
    expect(find.textContaining('Your access'), findsNothing);
    expect(find.byType(MembershipCard), findsOneWidget);
  });
}
