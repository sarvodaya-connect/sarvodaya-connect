import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/home/home_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n_format.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_screens.dart';
import 'package:sarvodaya_connect_mobile/src/screens/society_officer_home_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/masthead.dart';

/// The five roles and the home each one opens.
const _homes = <(String, UserRole, Widget)>[
  (
    'Society Officer',
    UserRole.societyOfficer,
    SocietyOfficerHomeScreen(societyId: 'society-pahala-kosgama'),
  ),
  ('SPC', UserRole.programmeCoordinator, RoleHomeScreen()),
  ('DDM', UserRole.deputyDistrictManager, RoleHomeScreen()),
  ('DM', UserRole.districtManager, RoleHomeScreen()),
  ('HQ', UserRole.hqAdmin, NationalDashboardScreen()),
];

DateTime _at(int hour, int minute) => DateTime(2026, 10, 26, hour, minute);

Future<DemoStore> _pump(
  WidgetTester tester,
  Widget home,
  UserRole role,
  DateTime Function() clock, {
  Size size = const Size(390, 844),
  double scale = 1,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final store = DemoStore(loadDelay: Duration.zero, clock: clock)
    ..switchDemoRole(role);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

Finder _greeting(String start) => find.descendant(
  of: find.byType(HomeMasthead),
  matching: find.textContaining(start),
);

void main() {
  final l = lookupAppLocalizations(const Locale('en'));

  test('the greeting follows the existing rule at each boundary', () {
    expect(l.greeting(_at(11, 59), 'Nimal'), 'Good Morning, Nimal');
    expect(l.greeting(_at(12, 0), 'Nimal'), 'Good Afternoon, Nimal');
    expect(l.greeting(_at(16, 59), 'Nimal'), 'Good Afternoon, Nimal');
    expect(l.greeting(_at(17, 0), 'Nimal'), 'Good Evening, Nimal');
    expect(l.greeting(_at(0, 0)), 'Good Morning');
  });

  test('the next change is 12:00, 17:00 or midnight on the phone clock', () {
    expect(nextGreetingChange(_at(11, 59)), _at(12, 0));
    expect(nextGreetingChange(_at(12, 0)), _at(17, 0));
    expect(nextGreetingChange(_at(16, 59)), _at(17, 0));
    expect(nextGreetingChange(_at(17, 0)), DateTime(2026, 10, 27));
    // The last day of a month rolls into the next one.
    expect(
      nextGreetingChange(DateTime(2026, 10, 31, 23, 59)),
      DateTime(2026, 11),
    );
  });

  testWidgets('the artwork is shipped with the app', (tester) async {
    final data = await rootBundle.load(homeArtworkAsset);
    expect(data.lengthInBytes, greaterThan(50000));
  });

  for (final (label, role, home) in _homes) {
    testWidgets('$label home: artwork, with the greeting as real text', (
      tester,
    ) async {
      final store = await _pump(tester, home, role, () => _at(11, 59));
      final masthead = find.byType(HomeMasthead);
      expect(masthead, findsOneWidget);
      expect(
        find.descendant(
          of: masthead,
          matching: find.image(const AssetImage(homeArtworkAsset)),
        ),
        findsOneWidget,
      );
      // The account's own name stays in the greeting.
      final text = tester.widget<Text>(_greeting('Good Morning, ')).data!;
      expect(
        store.user!.displayName,
        contains(text.substring('Good Morning, '.length)),
      );
      // Screen readers get the greeting as a heading; the drawing is silent.
      final handle = tester.ensureSemantics();
      expect(
        tester.getSemantics(_greeting('Good Morning, ')),
        matchesSemantics(label: text, isHeader: true),
      );
      expect(
        find.descendant(
          of: masthead,
          matching: find.bySemanticsLabel(
            RegExp('pavilion', caseSensitive: false),
          ),
        ),
        findsNothing,
      );
      handle.dispose();
    });

    testWidgets('$label home: the greeting changes while the home stays open', (
      tester,
    ) async {
      var now = _at(11, 59);
      await _pump(tester, home, role, () => now);
      expect(_greeting('Good Morning'), findsOneWidget);

      // One minute later it is 12:00 and nothing else rebuilt the screen.
      now = _at(12, 0).add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 61));
      expect(_greeting('Good Afternoon'), findsOneWidget);
      expect(_greeting('Good Morning'), findsNothing);

      now = _at(16, 59);
      await tester.pump(const Duration(hours: 4, minutes: 58));
      expect(_greeting('Good Afternoon'), findsOneWidget);

      now = _at(17, 0).add(const Duration(seconds: 1));
      await tester.pump(const Duration(minutes: 2));
      expect(_greeting('Good Evening'), findsOneWidget);
    });

    testWidgets('$label home: the greeting is refreshed when the app resumes', (
      tester,
    ) async {
      var now = _at(16, 59);
      await _pump(tester, home, role, () => now);
      expect(_greeting('Good Afternoon'), findsOneWidget);

      // The phone slept through 17:00; no timer ran in the background.
      for (final state in const [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = _at(17, 0);
      for (final state in const [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pump();
      expect(_greeting('Good Evening'), findsOneWidget);
      expect(_greeting('Good Afternoon'), findsNothing);
    });

    for (final (name, size, scale) in const [
      ('a small phone', Size(320, 568), 1.0),
      ('a small phone with larger text', Size(320, 568), 1.6),
      ('a large phone', Size(430, 932), 1.0),
      ('a large phone with larger text', Size(430, 932), 1.6),
    ]) {
      testWidgets('$label home header fits $name', (tester) async {
        await _pump(
          tester,
          home,
          role,
          () => _at(17, 0),
          size: size,
          scale: scale,
        );
        expect(tester.takeException(), isNull);
        final masthead = tester.getRect(find.byType(HomeMasthead));
        final greeting = tester.getRect(_greeting('Good Evening'));
        final art = tester.getRect(
          find.image(const AssetImage(homeArtworkAsset)),
        );
        // The drawing covers the whole header, so no edge of it shows.
        expect(art.width, moreOrLessEquals(masthead.width, epsilon: 0.5));
        expect(art.height, moreOrLessEquals(masthead.height, epsilon: 0.5));
        // The whole greeting is inside the header and on the screen.
        expect(greeting.left, greaterThanOrEqualTo(18));
        expect(greeting.right, lessThanOrEqualTo(size.width - 12));
        expect(greeting.bottom, lessThan(masthead.bottom));
        // The header is capped at 60% of the screen and scrolls inside
        // that, so the greeting starts on screen with the cards below it.
        expect(greeting.top, lessThan(size.height * 0.6));
      });
    }
  }
}
