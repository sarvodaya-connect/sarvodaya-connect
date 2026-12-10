import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_screens.dart';
import 'package:sarvodaya_connect_mobile/src/sarvoai/sarvoai_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/masthead.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/state_views.dart';

import 'test_helpers.dart';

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

Future<DemoStore> _pump(
  WidgetTester tester, {
  Widget home = const NationalDashboardScreen(),
  Size size = const Size(390, 2600),
  double textScale = 1,
  Duration delay = Duration.zero,
  bool settle = true,
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final store = DemoStore(loadDelay: delay, clock: () => demoNow)
    ..switchDemoRole(UserRole.hqAdmin);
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
  if (settle) await tester.pumpAndSettle();
  return store;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(_loadRoboto);

  testWidgets('HQ Home: attention first, then the reports', (tester) async {
    await _pump(tester);
    final attention = _key('role.attention');
    expect(attention, findsOneWidget);
    expect(
      tester.getTopLeft(attention).dy,
      lessThan(tester.getTopLeft(_key('hq.reports')).dy),
    );
    // The old chip row is replaced by the tiles.
    expect(find.byType(ActionChip), findsNothing);
  });

  testWidgets('Not Updated 90d opens the directory already filtered', (
    tester,
  ) async {
    await _pump(tester);
    await _tap(tester, _key('hq.attention.notUpdated'));
    final screen = tester.widget<NationalSocietiesScreen>(
      find.byType(NationalSocietiesScreen),
    );
    expect(screen.initial.notUpdated, isTrue);
    final chip = tester.widget<FilterChip>(_key('dir.notUpdated'));
    expect(chip.selected, isTrue);
    // HQ can clear it there, as before.
    await _tap(tester, _key('dir.notUpdated'));
    expect(tester.widget<FilterChip>(_key('dir.notUpdated')).selected, false);
  });

  testWidgets('Grade Requests is a count with nowhere to go on the phone', (
    tester,
  ) async {
    await _pump(tester);
    final tile = _key('hq.attention.gradeRequests');
    expect(tile, findsOneWidget);
    expect(tester.widget<InkWell>(tile).onTap, isNull);
  });

  for (final (key, screen) in [
    ('hq.districts', DistrictsScreen),
    ('hq.map', SocietyMapScreen),
    ('hq.membership', NationalMembershipScreen),
    ('hq.audit', AuditAgmScreen),
    ('hq.profit', ProfitExpensesScreen),
    ('hq.activities', NationalActivitiesScreen),
  ]) {
    testWidgets('$key opens its report', (tester) async {
      await _pump(tester);
      await _tap(tester, _key(key));
      expect(find.byType(screen), findsOneWidget);
    });
  }

  testWidgets('search and Ask SarvoAI are still in the header', (tester) async {
    await _pump(tester);
    await _tap(tester, find.byTooltip('Search Societies'));
    final directory = tester.widget<NationalSocietiesScreen>(
      find.byType(NationalSocietiesScreen),
    );
    expect(directory.autofocusSearch, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(
      tester,
      find.textContaining('Ask Sarvo', findRichText: true).first,
    );
    expect(find.byType(SarvoAiScreen), findsOneWidget);
  });

  testWidgets('the header scrolls away with the page', (tester) async {
    await _pump(tester, size: const Size(390, 844));
    final header = find.byType(HomeMasthead);
    expect(tester.getTopLeft(header).dy, 0);
    await tester.dragFrom(const Offset(195, 600), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(
      header.evaluate().isEmpty || tester.getBottomLeft(header).dy <= 0,
      isTrue,
    );
  });

  testWidgets('the header stays while the figures load', (tester) async {
    await _pump(tester, delay: const Duration(seconds: 1), settle: false);
    await tester.pump();
    expect(find.byType(HomeMasthead), findsOneWidget);
    expect(find.byType(LoadingSkeleton), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 2));
    expect(_key('hq.reports'), findsOneWidget);
  });

  testWidgets('the bar opens Districts and Societies, where HQ creates', (
    tester,
  ) async {
    final store = testStore()..switchDemoRole(UserRole.hqAdmin);
    await pumpApp(tester, store: store);
    await tester.tap(navTab('Districts'));
    await tester.pumpAndSettle();
    expect(find.byType(DistrictsScreen), findsOneWidget);
    await tester.tap(navTab('Societies'));
    await tester.pumpAndSettle();
    expect(find.byType(NationalSocietiesScreen), findsOneWidget);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  for (final (name, size, scale) in const [
    ('a small phone with larger text', Size(320, 2800), 1.6),
    ('a large phone', Size(430, 2600), 1.0),
  ]) {
    testWidgets('HQ Home lays out on $name', (tester) async {
      await _pump(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      for (final label in ['Grade Requests', 'Not Updated 90d']) {
        final text = find.descendant(
          of: _key('role.attention'),
          matching: find.text(label),
        );
        final paragraph = tester.renderObject<RenderParagraph>(text);
        final lines = paragraph
            .getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: label.length),
            )
            .map((box) => box.top)
            .toSet();
        expect(lines.length, 1, reason: '$label wraps on $name');
      }
      // Each national figure stays on one line (it shrinks, never breaks).
      for (final figure in tester.widgetList<FittedBox>(
        find.descendant(
          of: find.byType(NationalDashboardScreen),
          matching: find.byType(FittedBox),
        ),
      )) {
        final child = figure.child;
        if (child is Text) expect(child.maxLines ?? 1, 1);
      }
      expect(
        find.descendant(
          of: find.byType(NationalDashboardScreen),
          matching: find.textContaining('LKR'),
        ),
        findsWidgets,
      );
    });
  }
}
