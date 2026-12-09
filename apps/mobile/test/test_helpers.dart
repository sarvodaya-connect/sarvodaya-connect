import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/officer_nav_bar.dart';
import 'package:sarvodaya_connect_mobile/src/app.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';

/// Fixed demo clock so dates in tests do not depend on the day they run.
final demoNow = DateTime(2026, 10, 13, 10, 15);

DemoStore testStore() => DemoStore(
  loadDelay: Duration.zero,
  clock: () => demoNow,
  showSplash: false,
  languageChosen: true,
);

/// Pumps the app on a tall phone-width screen so long screens need less scrolling.
Future<DemoStore> pumpApp(WidgetTester tester, {DemoStore? store}) async {
  tester.view.physicalSize = const Size(412 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final demoStore = store ?? testStore();
  await tester.pumpWidget(SarvodayaConnectApp(store: demoStore));
  await tester.pumpAndSettle();
  return demoStore;
}

Future<void> signInWithDemoAccount(WidgetTester tester) async {
  await tester.tap(find.text('Use Demo Account'));
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  // Clear confirmation snackbars so they cannot cover the button being tapped.
  tester
      .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger).first)
      .clearSnackBars();
  await tester.pumpAndSettle();
  if (finder.evaluate().isEmpty) {
    // Lists build rows lazily; scroll until the target has been built.
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The bottom bar: the Society Officer's own bar or the V5 bar of the
/// other roles.
final bottomBar = find.byWidgetPredicate(
  (widget) => widget is NavigationBar || widget is OfficerNavBar,
);

/// A bottom-bar tab, found by its tooltip, which is also its screen-reader
/// name (the V5 bar shows icons only).
Finder navTab(String label) =>
    find.descendant(of: bottomBar, matching: find.byTooltip(label));

/// Opens a screen over the signed-in app. V5 PR 10 removed the V3 Society
/// Officer tabs (Submit, Requests) that used to lead to some older screens.
Future<void> openScreen(WidgetTester tester, Widget screen) async {
  Navigator.of(tester.element(bottomBar))
      .push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
}

/// Issue #163: the Overview's Members card, the same card and figures as
/// Members & Exco. [female] and [male] are the shown values ("25" or
/// "Not entered" in the chosen language).
void expectOverviewMembers(
  WidgetTester tester,
  String total, {
  required String female,
  required String male,
}) {
  final card = find.byKey(const ValueKey('overview.members'));
  expect(card, findsOneWidget);
  expect(
    tester
        .widget<Text>(
          find.descendant(
            of: card,
            matching: find.byKey(const ValueKey('membership.total')),
          ),
        )
        .data,
    total,
  );
  for (final value in {female, male}) {
    expect(find.descendant(of: card, matching: find.text(value)), findsWidgets);
  }
}
