import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/economy/business_screens.dart';
import 'package:sarvodaya_connect_mobile/src/economy/member_business_screens.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/incident_screens.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/app_language.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/society_officer_home_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/document_upload_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/masthead.dart';
import 'package:sarvodaya_connect_mobile/src/widgets/officer_nav_bar.dart';

import 'test_helpers.dart';

/// The signed-in demo Society Officer, on a phone of [size].
Future<DemoStore> _officer(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  final store = testStore()..switchDemoRole(UserRole.societyOfficer);
  await pumpApp(tester, store: store);
  // pumpApp uses a tall screen; this test needs real phone sizes.
  tester.view.physicalSize = size * 3;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpAndSettle();
  return store;
}

int? _highlighted(WidgetTester tester) =>
    tester.widget<OfficerNavBar>(find.byType(OfficerNavBar)).selectedIndex;

/// The society record's own top tab.
int _recordTab(WidgetTester tester) =>
    DefaultTabController.of(tester.element(find.byType(TabBar))).index;

Future<void> _tapRecordTab(WidgetTester tester, String label) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(label),
  );
  await tester.ensureVisible(tab);
  await tester.pumpAndSettle();
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

/// Real letter widths for the size checks; the test font draws every letter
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

  testWidgets('the illustrated header scrolls off with the page', (
    tester,
  ) async {
    await _officer(tester);
    final header = find.byType(HomeMasthead);
    expect(tester.getTopLeft(header).dy, 0);
    expect(find.textContaining('Good '), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -500));
    await tester.pumpAndSettle();
    // Gone, or scrolled above the top of the screen.
    expect(
      header.evaluate().isEmpty || tester.getBottomLeft(header).dy <= 0,
      isTrue,
    );
  });

  testWidgets('the society card opens Society Overview with no tab lit', (
    tester,
  ) async {
    final store = await _officer(tester);
    expect(_highlighted(tester), OfficerTabs.home);
    await tester.tap(find.text('Society Overview'));
    await tester.pumpAndSettle();
    expect(store.selectedTab, OfficerTabs.overview);
    expect(_highlighted(tester), isNull);
    expect(_recordTab(tester), RecordTab.overview);
    // The bar stays, without a Society Overview tab.
    expect(navTab('Society'), findsNothing);
  });

  testWidgets('Overview top tabs move the bottom highlight, and back again', (
    tester,
  ) async {
    await _officer(tester);
    await tester.tap(find.text('Society Overview'));
    await tester.pumpAndSettle();

    for (final (top, bottom) in [
      ('Members & Exco', OfficerTabs.members),
      ('Work Plan', OfficerTabs.workPlan),
      ('Village Economic Profile', OfficerTabs.economy),
    ]) {
      await _tapRecordTab(tester, top);
      expect(_highlighted(tester), bottom, reason: top);
    }
    await _tapRecordTab(tester, 'Documents');
    expect(_highlighted(tester), isNull);

    // The system back button retraces the same steps.
    await _back(tester);
    expect(_highlighted(tester), OfficerTabs.economy);
    expect(_recordTab(tester), RecordTab.economy);
    await _back(tester);
    expect(_highlighted(tester), OfficerTabs.workPlan);
    expect(_recordTab(tester), RecordTab.workPlan);
  });

  testWidgets('bottom tabs open the matching record tab', (tester) async {
    await _officer(tester);
    for (final (label, index, record) in [
      ('Members', OfficerTabs.members, RecordTab.membersExco),
      ('Work Plan', OfficerTabs.workPlan, RecordTab.workPlan),
      ('Economic Profile', OfficerTabs.economy, RecordTab.economy),
    ]) {
      await tester.tap(navTab(label));
      await tester.pumpAndSettle();
      expect(_highlighted(tester), index, reason: label);
      expect(_recordTab(tester), record, reason: label);
    }
    await tester.tap(navTab('Disaster'));
    await tester.pumpAndSettle();
    expect(find.byType(IncidentsScreen), findsOneWidget);
    await tester.tap(navTab('Home'));
    await tester.pumpAndSettle();
    expect(_highlighted(tester), OfficerTabs.home);
  });

  testWidgets('a shortcut inside the record keeps the bar in step', (
    tester,
  ) async {
    final store = await _officer(tester);
    // As the Overview's "Village Economic Profile" link does.
    OfficerTabs.openRecord(store, RecordTab.economy);
    await tester.pumpAndSettle();
    expect(_highlighted(tester), OfficerTabs.economy);
    expect(_recordTab(tester), RecordTab.economy);
  });

  for (final (label, screen) in [
    ('Add Activity', ActivityWizardScreen),
    ('Update Members', MonthlyMembershipScreen),
    ('Add Audit Report', DocumentUploadScreen),
    ('Report Disaster', ReportIncidentScreen),
    ('Add Society Business', BusinessFormScreen),
    ('Add Member Business', MemberBusinessFormScreen),
  ]) {
    testWidgets('$label opens its existing workflow', (tester) async {
      await _officer(tester);
      await tapVisible(tester, find.text(label));
      expect(find.byType(screen), findsOneWidget);
    });
  }

  for (final (name, size, scale) in const [
    ('a small phone', Size(320, 568), 1.0),
    ('a small phone with larger text', Size(320, 568), 1.6),
    ('a large phone', Size(430, 932), 1.0),
  ]) {
    testWidgets('all six labels and four actions fit on $name', (tester) async {
      await _officer(tester, size: size, textScale: scale);
      expect(tester.takeException(), isNull);
      final bar = tester.getRect(find.byType(OfficerNavBar));
      for (final label in [
        'Home',
        'Members',
        'Economic Profile',
        'Work Plan',
        'Disaster',
        'Settings',
      ]) {
        // The whole label is shown, on one or two lines, inside its tab.
        final tab = navTab(label);
        final lines = find.descendant(of: tab, matching: find.byType(Text));
        expect(
          tester.widgetList<Text>(lines).map((t) => t.data).join(' '),
          label,
        );
        final box = tester.getRect(tab);
        for (final line in lines.evaluate()) {
          final rect = tester.getRect(find.byWidget(line.widget));
          expect(rect.left, greaterThanOrEqualTo(box.left - 0.5));
          expect(rect.right, lessThanOrEqualTo(box.right + 0.5));
          // A word may shrink to fit, but is never shown smaller than
          // 9 pt (the bar's labels are up to 10.5 pt, larger with larger
          // text, and all six share one size).
          final fitted = tester.renderObject<RenderBox>(
            find.ancestor(
              of: find.byWidget(line.widget),
              matching: find.byType(FittedBox),
            ),
          );
          final text = tester.renderObject<RenderParagraph>(
            find.byWidget(line.widget),
          );
          final shown =
              text.textScaler.scale((line.widget as Text).style!.fontSize!) *
              (fitted.size.width / text.size.width);
          expect(
            shown,
            greaterThanOrEqualTo(9),
            reason: '$label is shown at $shown pt on $name',
          );
        }
        expect(bar.contains(box.center), isTrue, reason: label);
      }
      await tapVisible(tester, find.text('Report Disaster'));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('missing staff and unshared contact details say so', (
    tester,
  ) async {
    // The DM views a society with no DDM; the SPC contact is for its officer.
    final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
      ..switchDemoRole(UserRole.districtManager);
    await tester.pumpWidget(
      DemoScope(
        store: store,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const SocietyOfficerHomeScreen(societyId: 'society-wellawa'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Not Shared', findRichText: true),
      findsOneWidget,
    );
    // No DDM row any more; the DM row is there.
    expect(find.text('DDM'), findsNothing);
    expect(find.text('R. Fernando'), findsOneWidget);
    expect(find.byTooltip('Call S. Karunaratne'), findsNothing);
  });

  testWidgets('screen readers can open every bottom tab', (tester) async {
    final store = await _officer(tester);
    final semantics = tester.ensureSemantics();
    for (final (label, index) in [
      ('Members', OfficerTabs.members),
      ('Settings', OfficerTabs.settings),
      ('Home', OfficerTabs.home),
    ]) {
      expect(
        tester.getSemantics(navTab(label)),
        matchesSemantics(
          label: label,
          isButton: true,
          hasTapAction: true,
          hasSelectedState: true,
          isSelected: store.selectedTab == index,
        ),
      );
      tester.semantics.tap(find.semantics.byLabel(label));
      await tester.pumpAndSettle();
      expect(store.selectedTab, index, reason: label);
    }
    semantics.dispose();
  });

  testWidgets('a rebuild during a top-tab change keeps the choice', (
    tester,
  ) async {
    final store = await _officer(tester);
    await tester.tap(navTab('Members'));
    await tester.pumpAndSettle();
    final tab = find.descendant(
      of: find.byType(TabBar),
      matching: find.text('Work Plan'),
    );
    await tester.tap(tab);
    // Mid-animation, something else rebuilds the shell.
    await tester.pump(const Duration(milliseconds: 50));
    store.chooseLanguage(AppLanguage.english);
    await tester.pumpAndSettle();
    expect(_recordTab(tester), RecordTab.workPlan);
    expect(_highlighted(tester), OfficerTabs.workPlan);
  });

  testWidgets('closing a Home workflow reloads the society record', (
    tester,
  ) async {
    final store = await _officer(tester);
    final record = find.byType(SocietyRecordScreen, skipOffstage: false);
    final before = tester.state(record);
    final version = store.officerRecordVersion;
    await tapVisible(tester, find.text('Update Members'));
    expect(find.byType(MonthlyMembershipScreen), findsOneWidget);
    await _back(tester);
    expect(find.byType(MonthlyMembershipScreen), findsNothing);
    expect(store.officerRecordVersion, version + 1);
    expect(identical(tester.state(record), before), isFalse);
  });

  testWidgets('pull to refresh reloads the Home incident card', (tester) async {
    await _officer(tester);
    final section = find.byType(IncidentHomeSection);
    final before = tester.state(section);
    await tester.fling(find.byType(ListView).first, const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(identical(tester.state(section), before), isFalse);
  });

  testWidgets('the staff card lines up its icons, labels and values', (
    tester,
  ) async {
    await _officer(tester);
    final staff = find.byKey(const ValueKey('officer.staff'));
    Rect at(String text) =>
        tester.getRect(find.descendant(of: staff, matching: find.text(text)));
    final labels = [at('SPC'), at('SPC Contact'), at('DM')];
    final values = [
      at('S. Karunaratne'),
      at('+94 70 000 0102\ns.karunaratne@example.org'),
      at('R. Fernando'),
    ];
    for (final rect in [...labels.skip(1)]) {
      expect(rect.left, moreOrLessEquals(labels.first.left, epsilon: 0.5));
    }
    for (final rect in values.skip(1)) {
      expect(rect.left, moreOrLessEquals(values.first.left, epsilon: 0.5));
    }
    // Even spacing: the same distance between each row's centre.
    final gaps = [
      labels[1].center.dy - labels[0].center.dy,
      labels[2].center.dy - labels[1].center.dy,
    ];
    expect(gaps[0], moreOrLessEquals(gaps[1], epsilon: 1));
  });
}
