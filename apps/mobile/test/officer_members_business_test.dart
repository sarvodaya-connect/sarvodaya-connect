import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/economy/business_screens.dart';
import 'package:sarvodaya_connect_mobile/src/economy/demo_economy_api.dart';
import 'package:sarvodaya_connect_mobile/src/economy/economy_api.dart';
import 'package:sarvodaya_connect_mobile/src/economy/economy_models.dart';
import 'package:sarvodaya_connect_mobile/src/economy/economy_widgets.dart';
import 'package:sarvodaya_connect_mobile/src/economy/member_business_api.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_api.dart';
import 'package:sarvodaya_connect_mobile/src/membership/monthly_membership_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/society_officer_home_screen.dart';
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

/// Never answers, like an economy service that has stalled.
class _StalledEconomyApi extends DemoEconomyApi {
  _StalledEconomyApi({required super.user, required super.clock})
    : super(delay: Duration.zero);

  @override
  Future<EconomicProfile> fetchProfile(String societyId) =>
      Completer<EconomicProfile>().future;
}

class _StalledMemberBusinessApi extends DemoMemberBusinessApi {
  _StalledMemberBusinessApi({required super.user, required super.clock});

  @override
  Future<MemberBusinessList> list(String societyId) =>
      Completer<MemberBusinessList>().future;
}

/// Counts profile reads, so a test can see the shortcut read it again.
class _CountingEconomyApi extends DemoEconomyApi {
  _CountingEconomyApi({required super.user, required super.clock})
    : super(delay: Duration.zero);

  int reads = 0;

  @override
  Future<EconomicProfile> fetchProfile(String societyId) {
    reads++;
    return super.fetchProfile(societyId);
  }
}

Future<DemoStore> _home(
  WidgetTester tester, {
  EconomyApi Function(AuthenticatedUser? Function() user)? economy,
  MemberBusinessApi Function(AuthenticatedUser? Function() user)? members,
}) async {
  tester.view.physicalSize = const Size(390, 2400) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  DemoStore? holder;
  final store = DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    economyApi: economy?.call(() => holder?.user),
    memberBusinessApi: members?.call(() => holder?.user),
  )..switchDemoRole(UserRole.societyOfficer);
  holder = store;
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        home: const SocietyOfficerHomeScreen(societyId: _pahala),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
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

  testWidgets('the SPC gets the styled card and keeps Edit', (tester) async {
    await _record(tester, role: UserRole.programmeCoordinator);
    expect(_card, findsOneWidget);
    expect(
      find.descendant(
        of: _card,
        matching: find.byKey(const ValueKey('membership.edit')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: _card,
        matching: find.byKey(const ValueKey('membership.monthly')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Families'), findsNothing);
  });

  testWidgets('the DDM keeps the plain Members card and Edit', (tester) async {
    await _record(tester, role: UserRole.deputyDistrictManager);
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

  testWidgets('Home shows while the business services have not answered', (
    tester,
  ) async {
    final store = await _home(
      tester,
      economy: (user) => _StalledEconomyApi(user: user, clock: () => demoNow),
      members: (user) =>
          _StalledMemberBusinessApi(user: user, clock: () => demoNow),
    );
    // The record and every other action are there straight away.
    expect(find.text('Manage Your Society'), findsOneWidget);
    expect(find.text('Pahala Kosgama SSS'), findsOneWidget);
    // Until permissions arrive, the business actions open the tab.
    await tester.tap(find.byKey(const ValueKey('officer.addSocietyBusiness')));
    await tester.pumpAndSettle();
    expect(store.selectedTab, OfficerTabs.economy);
  });

  testWidgets('Add Society Business reads the businesses again first', (
    tester,
  ) async {
    late _CountingEconomyApi api;
    await _home(
      tester,
      economy: (user) =>
          api = _CountingEconomyApi(user: user, clock: () => demoNow),
    );
    final before = api.reads;
    // A business added elsewhere (the Economic Profile tab) after Home loaded.
    final added = await api.createBusiness(
      _pahala,
      const BusinessInput(name: 'Kosgama Coir Mats', industry: 'HANDICRAFTS'),
    );
    final shortcut = find.byKey(const ValueKey('officer.addSocietyBusiness'));
    await tester.ensureVisible(shortcut);
    await tester.pumpAndSettle();
    await tester.tap(shortcut);
    await tester.pumpAndSettle();
    expect(api.reads, before + 1);
    final form = tester.widget<BusinessFormScreen>(
      find.byType(BusinessFormScreen),
    );
    expect(form.existingIds, contains(added.id));
  });

  test(
    'a demo monthly submission becomes the society record figures',
    () async {
      final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
        ..switchDemoRole(UserRole.societyOfficer);
      final view = await store.monthlyMembership.view(_pahala);
      final month = view.monthsOpen.last;
      await store.monthlyMembership.submit(
        _pahala,
        month: month,
        counts: const MembershipCounts(
          male18Plus: 100,
          female18Plus: 120,
          maleUnder18: 10,
          femaleUnder18: 12,
        ),
        clientMutationId: 'test-1',
      );
      final record = await store.societyRecords.fetchRecord(_pahala);
      expect(record.memberCount, 242);
      expect(record.femaleMembers, 132);
      expect(record.maleMembers, 110);
      expect(record.under18Members, 22);
      expect(record.membershipUpdatedAt, demoNow);
    },
  );
}
