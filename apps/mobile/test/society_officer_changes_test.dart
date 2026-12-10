import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/economy/business_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/generated/app_localizations.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/demo_society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/family_count.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Sarvodaya's approved changes to the Society Officer's screens: the
/// family total, the Members & Exco layout, the Add buttons and catalogue
/// item 8.1. Every society, person and figure is fictional.

const _pahala = 'society-pahala-kosgama';
const _wellawa = 'society-wellawa';

/// Counts saves and what they sent.
class _CountingApi extends DemoSocietyRecordApi {
  _CountingApi({required super.user, required super.clock})
    : super(delay: Duration.zero);

  final sent = <Map<String, Object>>[];

  @override
  Future<SocietyRecord> updateRecord(
    String id,
    Map<String, Object> changes,
  ) async {
    sent.add(changes);
    return super.updateRecord(id, changes);
  }
}

Future<DemoStore> _pump(
  WidgetTester tester, {
  String societyId = _pahala,
  int tab = RecordTab.membersExco,
  UserRole role = UserRole.societyOfficer,
  DemoStore? store,
  SocietyRecordApi Function(AuthenticatedUser? Function() user)? records,
}) async {
  tester.view.physicalSize = const Size(412, 2400) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  DemoStore? holder;
  final demo =
      store ??
      (DemoStore(
        loadDelay: Duration.zero,
        clock: () => demoNow,
        societyRecordApi: records?.call(() => holder?.user),
      )..switchDemoRole(role));
  holder = demo;
  await tester.pumpWidget(
    DemoScope(
      store: demo,
      child: MaterialApp(
        theme: AppTheme.light(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: SocietyRecordScreen(societyId: societyId, initialTab: tab),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return demo;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

String _families(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('families.total'))).data!;

/// The Families text in English, as the tests read it.
final _family = FamilyText(lookupAppLocalizations(const Locale('en')));

void main() {
  group('the family total', () {
    testWidgets('starts as not entered, saves 0, and 0 stays after reopening', (
      tester,
    ) async {
      late _CountingApi api;
      final store = await _pump(
        tester,
        records: (user) => api = _CountingApi(user: user, clock: () => demoNow),
      );
      // An existing society loads with its members, and no family total.
      expect(find.byKey(const ValueKey('membership.total')), findsOneWidget);
      expect(_families(tester), 'Not added yet');
      expect(find.byKey(const ValueKey('families.edit')), findsNothing);

      await _tap(tester, find.byKey(const ValueKey('families.add')));
      expect(find.byType(EditFamiliesScreen), findsOneWidget);
      // Empty is never saved, so not entered cannot turn into 0 by itself.
      await _tap(tester, find.byKey(const ValueKey('families.save')));
      expect(find.text(_family.required), findsOneWidget);
      expect(api.sent, isEmpty);

      await tester.enterText(find.byKey(const ValueKey('families.field')), '0');
      await _tap(tester, find.byKey(const ValueKey('families.save')));
      expect(api.sent, [
        {'familyCount': 0},
      ]);
      expect(find.byType(EditFamiliesScreen), findsNothing);
      expect(_families(tester), '0');
      expect(find.byKey(const ValueKey('families.edit')), findsOneWidget);
      expect(find.byKey(const ValueKey('families.add')), findsNothing);

      // Leaving and reopening the record keeps the entered 0.
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, store: store);
      expect(_families(tester), '0');
    });

    testWidgets('other roles keep the tab as it was, without the family card', (
      tester,
    ) async {
      await _pump(
        tester,
        societyId: _wellawa,
        role: UserRole.programmeCoordinator,
      );
      expect(find.byKey(const ValueKey('families.card')), findsNothing);
    });

    testWidgets('refuses a total that is not a whole number from 0', (
      tester,
    ) async {
      late _CountingApi api;
      await _pump(
        tester,
        records: (user) => api = _CountingApi(user: user, clock: () => demoNow),
      );
      await _tap(tester, find.byKey(const ValueKey('families.add')));
      for (final bad in ['-1', '1.5', 'ten', '2000000']) {
        await tester.enterText(
          find.byKey(const ValueKey('families.field')),
          bad,
        );
        await _tap(tester, find.byKey(const ValueKey('families.save')));
        expect(find.text(_family.format), findsOneWidget, reason: bad);
      }
      expect(api.sent, isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('families.field')),
        '37',
      );
      await _tap(tester, find.byKey(const ValueKey('families.save')));
      expect(_families(tester), '37');
      // The members are untouched: the family total is separate.
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('membership.total')))
            .data,
        '412',
      );
      expect(api.sent.single.keys, ['familyCount']);
    });

    test('the demo API keeps not entered, 0 and later changes apart', () async {
      final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
        ..switchDemoRole(UserRole.societyOfficer);
      final api = store.societyRecords;
      expect((await api.fetchRecord(_pahala)).familyCount, isNull);
      expect(
        (await api.updateRecord(_pahala, {'familyCount': 0})).familyCount,
        0,
      );
      expect(
        (await api.updateRecord(_pahala, {'familyCount': 12})).familyCount,
        12,
      );
      await expectLater(
        api.updateRecord(_pahala, {'familyCount': -1}),
        throwsA(isA<SocietyRecordException>()),
      );
      final record = await api.fetchRecord(_pahala);
      expect(record.familyCount, 12);
      // The members are untouched.
      expect(record.memberCount, 412);
    });
  });

  group('Members & Exco for the Society Officer', () {
    testWidgets(
      'screen readers can activate the monthly link and family Edit',
      (tester) async {
        final semantics = tester.ensureSemantics();
        await _pump(tester);
        await _tap(tester, find.byKey(const ValueKey('families.add')));
        await tester.enterText(
          find.byKey(const ValueKey('families.field')),
          '4',
        );
        await _tap(tester, find.byKey(const ValueKey('families.save')));
        bool tappable(String label) => tester
            .getSemantics(find.bySemanticsLabel(label))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap);
        expect(tappable(_family.editLabel), isTrue);
        expect(
          tappable('Monthly Membership. Members by age and gender, each month'),
          isTrue,
        );
        semantics.dispose();
      },
    );

    testWidgets(
      'coloured figures with icons and 0–17, a compact monthly link',
      (tester) async {
        await _pump(tester);
        for (final key in ['female', 'male', 'young']) {
          expect(
            find.byKey(ValueKey('membership.figure.$key')),
            findsOneWidget,
            reason: key,
          );
        }
        expect(find.text('Members 0–17'), findsOneWidget);
        expect(find.textContaining('Under 18'), findsNothing);
        expect(find.byIcon(Icons.woman), findsOneWidget);
        expect(find.byIcon(Icons.man), findsOneWidget);
        // The monthly link: one line with the members icon, no calendar.
        final link = find.byKey(const ValueKey('membership.monthly'));
        expect(link, findsOneWidget);
        expect(
          find.descendant(
            of: link,
            matching: find.byIcon(Icons.groups_outlined),
          ),
          findsOneWidget,
        );
        expect(find.byIcon(Icons.calendar_month_outlined), findsNothing);
        expect(tester.getSize(link).height, lessThan(56));
        expect(tester.getSize(link).height, greaterThanOrEqualTo(48));
        // It still opens monthly membership.
        await _tap(tester, link);
        expect(find.text('Monthly Membership'), findsWidgets);
      },
    );

    testWidgets('the personal details note sits under the Exco list', (
      tester,
    ) async {
      await _pump(tester);
      final note = tester
          .getTopLeft(find.byKey(const ValueKey('exco.personalNote')))
          .dy;
      final search = tester
          .getTopLeft(find.text('Search name or profession'))
          .dy;
      final bearers = tester
          .getTopLeft(find.text('Office Bearers · Chosen from the 25'))
          .dy;
      expect(note, greaterThan(search));
      expect(note, greaterThan(bearers));
    });

    testWidgets('other roles keep the note above the list', (tester) async {
      await _pump(tester, societyId: _wellawa, role: UserRole.hqAdmin);
      final note = tester
          .getTopLeft(find.byKey(const ValueKey('exco.personalNote')))
          .dy;
      final search = tester
          .getTopLeft(find.text('Search name or profession'))
          .dy;
      expect(note, lessThan(search));
      // Every role above the officer now has the coloured card, with Monthly
      // Membership inside it; only the officer's own rules differ.
      expect(
        find.byKey(const ValueKey('membership.figure.female')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('membership.monthly')), findsOneWidget);
    });
  });

  group('the Add buttons', () {
    testWidgets('Add Business spans the width and opens the business form', (
      tester,
    ) async {
      await _pump(tester, tab: RecordTab.economy);
      final add = find.byKey(const ValueKey('vep.addBusiness'));
      expect(add, findsOneWidget);
      final list = tester.getSize(find.byType(ListView).first).width;
      // The list has 14 px padding on each side.
      expect(tester.getSize(add).width, closeTo(list - 28, 1));
      await _tap(tester, add);
      expect(find.byType(BusinessFormScreen), findsOneWidget);
    });

    testWidgets('the larger Work Plan Add opens the activity wizard', (
      tester,
    ) async {
      await _pump(tester, tab: RecordTab.workPlan);
      final add = find.byKey(const ValueKey('workPlan.add'));
      expect(add, findsOneWidget);
      expect(tester.getSize(add).height, greaterThanOrEqualTo(52));
      await _tap(tester, add);
      expect(find.byType(ActivityWizardScreen), findsOneWidget);
    });

    testWidgets('other editors keep the compact Work Plan Add', (tester) async {
      await _pump(
        tester,
        societyId: _wellawa,
        tab: RecordTab.workPlan,
        role: UserRole.programmeCoordinator,
      );
      final add = find.byKey(const ValueKey('workPlan.add'));
      expect(add, findsOneWidget);
      expect(tester.getSize(add).height, lessThan(52));
    });
  });

  test('catalogue item 8.1 adds Dana (Almsgiving) and keeps its reference', () {
    final entry = activityCatalogue.singleWhere((a) => a.ref == '8.1');
    expect(
      entry.name,
      'Organising Sil Observance Programmes, Pilgrimages, Dansal, '
      'Dana (Almsgiving) And Bodhi Pooja Ceremonies',
    );
    expect(entry.area, 8);
    expect(entry.dimension, 'SOCIAL');
    expect(entry.sectors, ['SPIRITUAL_DEVELOPMENT', 'CULTURE']);
  });
}
