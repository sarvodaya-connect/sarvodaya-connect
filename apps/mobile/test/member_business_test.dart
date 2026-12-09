import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/economy/member_business_api.dart';
import 'package:sarvodaya_connect_mobile/src/economy/member_business_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/generated/app_localizations.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

/// Issue #274 (V6 M06pm, M06pm0, M06bm, M06dm, M06em, M06bi, M06bp, M06bo,
/// M06bq) on the phone. Every society, person and NIC here is fictional.

final _now = DateTime.utc(2026, 12, 5, 4);

MemberBusiness _business({
  String id = 'mb-1',
  String name = 'Kamala’s coir mats',
  String industry = 'HANDICRAFTS',
  List<String> products = const ['HANDICRAFT_ITEMS'],
  String status = 'OPERATING',
  int version = 1,
}) => MemberBusiness(
  id: id,
  societyId: 'soc-1',
  name: name,
  memberName: 'K. Fictional',
  nicMasked: '••••567V',
  industry: industry,
  products: products,
  description: 'Makes coir mats at home and sells to two shops.',
  status: status,
  version: version,
  updatedAt: _now,
  updatedBy: 'Fictional Officer',
);

/// Answers from fixed data and records what was sent.
class _FakeApi implements MemberBusinessApi {
  _FakeApi({
    List<MemberBusiness> businesses = const [],
    this.canManage = true,
    this.failUpdate,
  }) : rows = [...businesses];

  final List<MemberBusiness> rows;
  final bool canManage;
  SocietyRecordException? failUpdate;

  /// The next detail request fails with this, once.
  SocietyRecordException? failDetail;

  /// While set, reveals and updates wait for these.
  Completer<String>? revealGate;
  Completer<void>? updateGate;
  MemberBusinessInput? created;
  Map<String, dynamic>? changes;
  int reveals = 0;

  @override
  Future<MemberBusinessList> list(String societyId) async =>
      MemberBusinessList(businesses: List.of(rows), canManage: canManage);

  @override
  Future<MemberBusiness> detail(String businessId) async {
    final failure = failDetail;
    if (failure != null) {
      failDetail = null;
      throw failure;
    }
    return rows.firstWhere((r) => r.id == businessId);
  }

  @override
  Future<MemberBusiness> create(
    String societyId,
    MemberBusinessInput input,
  ) async {
    created = input;
    final row = _business(
      id: 'new',
      name: input.name.trim(),
      industry: input.industry,
      products: input.products,
      status: input.status,
    );
    rows.add(row);
    return row;
  }

  @override
  Future<MemberBusiness> update(
    String businessId,
    Map<String, dynamic> changes,
  ) async {
    this.changes = changes;
    await updateGate?.future;
    final failure = failUpdate;
    if (failure != null) {
      failUpdate = null;
      throw failure;
    }
    final before = rows.firstWhere((r) => r.id == businessId);
    final row = _business(
      id: before.id,
      name: changes['name'] as String? ?? before.name,
      status: changes['status'] as String? ?? before.status,
      version: before.version + 1,
    );
    rows[rows.indexOf(before)] = row;
    return row;
  }

  @override
  Future<String> revealNic(String businessId) async {
    reveals++;
    final gate = revealGate;
    return gate == null ? '851234567V' : gate.future;
  }
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(390, 1400) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Widget _section(MemberBusinessApi api) => Scaffold(
  body: ListView(
    padding: const EdgeInsets.all(14),
    children: [MemberBusinessesSection(api: api, societyId: 'soc-1')],
  ),
);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'M06pm: lists member businesses with the member and a masked NIC only',
    (tester) async {
      await _pump(
        tester,
        _section(
          _FakeApi(
            businesses: [
              _business(),
              _business(
                id: 'mb-2',
                name: 'Sunil’s paddy seedlings',
                industry: 'AGRICULTURE',
                products: const ['PADDY'],
                status: 'SEASONAL',
              ),
            ],
          ),
        ),
      );
      // The heading says it all: no "Businesses run by individual members".
      expect(find.text('Businesses run by individual members.'), findsNothing);
      expect(find.text('Kamala’s coir mats'), findsOneWidget);
      expect(find.text('K. Fictional · NIC ••••567V'), findsNWidgets(2));
      expect(find.text('Handicrafts · Handicraft Items'), findsOneWidget);
      expect(find.text('Agriculture · Paddy'), findsOneWidget);
      expect(find.text('● Seasonal'), findsOneWidget);
      // The full NIC never appears in the list.
      expect(find.textContaining('851234567V'), findsNothing);
      expect(find.text('Add a Member Business'), findsOneWidget);
    },
  );

  testWidgets('M06pm0: the empty state, with Add for the Society Officer', (
    tester,
  ) async {
    await _pump(tester, _section(_FakeApi()));
    expect(find.text('No Member Businesses Yet'), findsOneWidget);
    expect(
      find.text(
        'Add a business run by an individual member, like coir mats or sweets.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('memberBusinesses.addEmpty')),
      findsOneWidget,
    );
  });

  testWidgets('staff who only view see the list without Add or Edit', (
    tester,
  ) async {
    final api = _FakeApi(businesses: [_business()], canManage: false);
    await _pump(tester, _section(api));
    expect(find.text('Add a Member Business'), findsNothing);
    expect(
      find.text(
        'Only the society’s Society Officer adds and changes member businesses.',
      ),
      findsOneWidget,
    );
    await _tap(
      tester,
      find.byKey(const ValueKey('memberBusinesses.card.mb-1')),
    );
    expect(find.text('Business Details'), findsOneWidget);
    expect(find.byKey(const ValueKey('memberBusiness.edit')), findsNothing);
  });

  testWidgets(
    'M06dm: the detail, information only, and the NIC shown on request',
    (tester) async {
      final api = _FakeApi(businesses: [_business()]);
      await _pump(
        tester,
        MemberBusinessDetailScreen(
          api: api,
          businessId: 'mb-1',
          canManage: true,
        ),
      );
      expect(find.text('Kamala’s coir mats'), findsOneWidget);
      expect(find.text('Handicrafts'), findsOneWidget);
      expect(find.text('Handicraft Items'), findsOneWidget);
      expect(find.text('Operating'), findsOneWidget);
      expect(find.text('Information Only'), findsOneWidget);
      expect(
        find.text('No sales, stock or accounts are kept.'),
        findsOneWidget,
      );
      expect(find.textContaining('851234567V'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('memberBusiness.nic')));
      expect(find.text('851234567V'), findsOneWidget);
      expect(api.reveals, 1);
      // It hides again after 30 seconds.
      await tester.pump(const Duration(seconds: 31));
      expect(find.text('851234567V'), findsNothing);
    },
  );

  testWidgets(
    'M06bm: a new business needs a name, member, valid NIC and industry',
    (tester) async {
      final api = _FakeApi();
      await _pump(
        tester,
        MemberBusinessFormScreen(api: api, societyId: 'soc-1'),
      );
      expect(find.text('Add a Member Business'), findsOneWidget);
      expect(
        find.text('Eligibility Rule · Pending Client Confirmation'),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
      expect(find.text('Enter the business name'), findsOneWidget);
      expect(find.text('Enter the member’s name'), findsOneWidget);
      expect(
        find.text('Enter the member’s NIC: 9 digits and V or X, or 12 digits'),
        findsOneWidget,
      );
      expect(find.text('Choose an Industry'), findsWidgets);
      expect(api.created, isNull);

      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.name')),
        'Hema’s sweets',
      );
      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.member')),
        'H. Fictional',
      );
      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.nic')),
        '12345',
      );
      await tester.pump();
      expect(
        find.text('Enter the member’s NIC: 9 digits and V or X, or 12 digits'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.nic')),
        '851234567v',
      );
      // M06bi: the search also finds products ("snack" finds Food processing).
      await _tap(
        tester,
        find.byKey(const ValueKey('memberBusinessForm.industry')),
      );
      expect(find.text('Choose an Industry'), findsWidgets);
      await tester.enterText(
        find.byKey(const ValueKey('industryPicker.search')),
        'snack',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('industryPicker.FOOD_PROCESSING')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('industryPicker.AGRICULTURE')),
        findsNothing,
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('industryPicker.FOOD_PROCESSING')),
      );
      // M06bp: products of the industry, with their units, multi-select.
      await _tap(
        tester,
        find.byKey(const ValueKey('memberBusinessForm.products')),
      );
      expect(find.text('Products for Food Processing'), findsOneWidget);
      expect(find.text('counted in packets'), findsOneWidget);
      await _tap(
        tester,
        find.byKey(const ValueKey('productPicker.SNACK_PACKETS')),
      );
      await _tap(tester, find.byKey(const ValueKey('productPicker.OTHER')));
      expect(find.text('2 chosen'), findsOneWidget);
      // Other needs a name.
      await _tap(tester, find.byKey(const ValueKey('productPicker.done')));
      expect(find.text('Describe the other product'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('productPicker.other')),
        'Kokis',
      );
      await _tap(tester, find.byKey(const ValueKey('productPicker.done')));
      expect(find.text('Snack Packets, Kokis'), findsOneWidget);

      await _tap(
        tester,
        find.byKey(const ValueKey('memberBusinessForm.status.SEASONAL')),
      );
      await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
      final sent = api.created!.toJson();
      expect(sent, {
        'name': 'Hema’s sweets',
        'memberName': 'H. Fictional',
        'memberNic': '851234567V',
        'industry': 'FOOD_PROCESSING',
        'otherIndustry': null,
        'products': ['SNACK_PACKETS', 'OTHER'],
        'otherProduct': 'Kokis',
        'description': null,
        'status': 'SEASONAL',
      });
    },
  );

  testWidgets(
    'M06bo / M06bq: Other needs 10 characters; asking HQ waits for the process',
    (tester) async {
      final api = _FakeApi();
      await _pump(
        tester,
        MemberBusinessFormScreen(api: api, societyId: 'soc-1'),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('memberBusinessForm.industry')),
      );
      await _tap(tester, find.byKey(const ValueKey('industryPicker.askHq')));
      expect(find.byKey(const ValueKey('askHq.dialog')), findsOneWidget);
      expect(
        find.textContaining('opens once HQ’s review process is agreed'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Choose Other'));
      expect(
        find.byKey(const ValueKey('memberBusinessForm.otherIndustry')),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.otherIndustry')),
        'Bees',
      );
      await tester.pump();
      expect(find.text('4 of at least 10 characters'), findsOneWidget);
      await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
      expect(
        find.textContaining('Describe the industry in at least 10 characters'),
        findsOneWidget,
      );
      expect(find.text('Is This a New Kind of Business?'), findsOneWidget);
      expect(find.text('Ask HQ to Add This Industry'), findsOneWidget);
      expect(api.created, isNull);
    },
  );

  testWidgets(
    'M06em: an edit sends only the changes, and the NIC only when replaced',
    (tester) async {
      final api = _FakeApi(businesses: [_business(version: 3)]);
      await _pump(
        tester,
        MemberBusinessFormScreen(
          api: api,
          societyId: 'soc-1',
          business: _business(version: 3),
        ),
      );
      expect(find.text('Edit Member Business'), findsOneWidget);
      expect(
        find.text('Leave empty to keep the saved NIC (••••567V).'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const ValueKey('memberBusinessForm.name')),
        'Kamala’s coir mats and rope',
      );
      await _tap(
        tester,
        find.byKey(
          const ValueKey('memberBusinessForm.status.TEMPORARILY_STOPPED'),
        ),
      );
      await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
      expect(api.changes, {
        'name': 'Kamala’s coir mats and rope',
        'status': 'TEMPORARILY_STOPPED',
        'version': 3,
      });
    },
  );

  testWidgets('M06em: a stale edit says so and reloads the latest version', (
    tester,
  ) async {
    final api = _FakeApi(
      businesses: [_business(version: 4)],
      failUpdate: const SocietyRecordException('Stale', status: 409),
    );
    await _pump(
      tester,
      MemberBusinessFormScreen(
        api: api,
        societyId: 'soc-1',
        business: _business(version: 3),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('memberBusinessForm.name')),
      'A new name',
    );
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
    expect(find.textContaining('Someone else changed this'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.reload')));
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
    // The retry carries the latest version and keeps the typed name.
    expect(api.changes!['version'], 4);
    expect(api.changes!['name'], 'A new name');
  });

  testWidgets('a stale edit takes the latest values for untouched fields', (
    tester,
  ) async {
    // Someone else closed the business while the officer renamed it.
    final api = _FakeApi(
      businesses: [_business(version: 4, status: 'CLOSED')],
      failUpdate: const SocietyRecordException('Stale', status: 409),
    );
    await _pump(
      tester,
      MemberBusinessFormScreen(
        api: api,
        societyId: 'soc-1',
        business: _business(version: 3),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('memberBusinessForm.name')),
      'A new name',
    );
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.reload')));
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
    // Only the name and the latest version: the status stays CLOSED.
    expect(api.changes, {'name': 'A new name', 'version': 4});
  });

  testWidgets('a Reload that fails says so and can be tried again', (
    tester,
  ) async {
    final api = _FakeApi(
      businesses: [_business(version: 4)],
      failUpdate: const SocietyRecordException('Stale', status: 409),
    );
    await _pump(
      tester,
      MemberBusinessFormScreen(
        api: api,
        societyId: 'soc-1',
        business: _business(version: 3),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('memberBusinessForm.name')),
      'A new name',
    );
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.save')));
    api.failDetail = const SocietyRecordException(
      'Fictional server trouble',
      status: 500,
    );
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.reload')));
    expect(tester.takeException(), isNull);
    expect(find.textContaining('Someone else changed this'), findsNothing);
    expect(
      find.byKey(const ValueKey('memberBusinessForm.reload')),
      findsOneWidget,
    );
    expect(find.text('A new name'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('memberBusinessForm.reload')));
    expect(
      find.byKey(const ValueKey('memberBusinessForm.reload')),
      findsNothing,
    );
  });

  testWidgets('the form cannot be changed while a save is on its way', (
    tester,
  ) async {
    final api = _FakeApi(businesses: [_business()])..updateGate = Completer();
    await _pump(
      tester,
      MemberBusinessFormScreen(
        api: api,
        societyId: 'soc-1',
        business: _business(),
      ),
    );
    await tester.enterText(
      find.byKey(const ValueKey('memberBusinessForm.name')),
      'A new name',
    );
    await tester.tap(find.byKey(const ValueKey('memberBusinessForm.save')));
    await tester.pump();
    final name = tester.widget<TextField>(
      find.byKey(const ValueKey('memberBusinessForm.name')),
    );
    expect(name.enabled, isFalse);
    final chip = tester.widget<ChoiceChip>(
      find.byKey(const ValueKey('memberBusinessForm.status.CLOSED')),
    );
    expect(chip.onSelected, isNull);
    api.updateGate!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('a NIC still on its way when the app is left is not shown on '
      'return', (tester) async {
    final api = _FakeApi(businesses: [_business()])..revealGate = Completer();
    await _pump(
      tester,
      MemberBusinessDetailScreen(api: api, businessId: 'mb-1', canManage: true),
    );
    await _tap(tester, find.byKey(const ValueKey('memberBusiness.nic')));
    // Away and back while the reveal is still on its way...
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    // ...then it arrives: it was asked for before leaving, so it is dropped.
    api.revealGate!.complete('851234567V');
    await tester.pumpAndSettle();
    expect(find.text('851234567V'), findsNothing);
    expect(find.text('••••567V · Show'), findsOneWidget);
  });

  for (final (label, change) in [
    ('a description', 'description'),
    ('a status other than Operating', 'status'),
  ]) {
    testWidgets('a new form with only $label asks before leaving', (
      tester,
    ) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MemberBusinessFormScreen(
                  api: _FakeApi(),
                  societyId: 'soc-1',
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      );
      await _tap(tester, find.text('open'));
      if (change == 'description') {
        await tester.enterText(
          find.byKey(const ValueKey('memberBusinessForm.description')),
          'Fictional note',
        );
      } else {
        await _tap(
          tester,
          find.byKey(const ValueKey('memberBusinessForm.status.SEASONAL')),
        );
      }
      await tester.pump();
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
    });
  }

  test('each society\'s demo businesses have their own ids', () async {
    const officer = AuthenticatedUser(
      id: 'so',
      displayName: 'Fictional Officer',
      roles: [UserRole.societyOfficer],
      societyIds: ['soc-a', 'soc-b'],
    );
    final api = DemoMemberBusinessApi(user: () => officer, clock: () => _now);
    final a = await api.list('soc-a');
    final b = await api.list('soc-b');
    final aIds = a.businesses.map((x) => x.id).toSet();
    expect(b.businesses.map((x) => x.id).toSet().intersection(aIds), isEmpty);
    final opened = await api.detail(b.businesses.first.id);
    expect(opened.societyId, 'soc-b');
  });

  testWidgets('leaving with unsaved changes asks first', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  MemberBusinessFormScreen(api: _FakeApi(), societyId: 'soc-1'),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await _tap(tester, find.text('open'));
    await tester.enterText(
      find.byKey(const ValueKey('memberBusinessForm.name')),
      'Half typed',
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
  });

  test(
    'the demo lets only the assigned Society Officer add or change',
    () async {
      const dm = AuthenticatedUser(
        id: 'dm',
        displayName: 'Fictional DM',
        roles: [UserRole.districtManager],
        societyIds: [],
      );
      final api = DemoMemberBusinessApi(user: () => dm, clock: () => _now);
      final list = await api.list('soc-1');
      expect(list.canManage, isFalse);
      expect(list.businesses, isNotEmpty);
      await expectLater(
        api.create(
          'soc-1',
          const MemberBusinessInput(
            name: 'Not allowed',
            memberName: 'X Fictional',
            memberNic: '851234567V',
            industry: 'SERVICES',
            products: [],
            status: 'OPERATING',
          ),
        ),
        throwsA(
          isA<SocietyRecordException>().having((e) => e.status, 'status', 403),
        ),
      );
    },
  );

  testWidgets(
    'from the Village Economic Profile, the Member businesses tab (demo data)',
    (tester) async {
      tester.view.physicalSize = const Size(412, 2400) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final store = DemoStore(loadDelay: Duration.zero, clock: () => _now)
        ..switchDemoRole(UserRole.societyOfficer);
      await tester.pumpWidget(
        DemoScope(
          store: store,
          child: MaterialApp(
            theme: AppTheme.light(),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: const SocietyRecordScreen(
              societyId: 'society-pahala-kosgama',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(Tab, 'Village Economic Profile'));
      // The society's own businesses stay as they were.
      expect(find.text('Kosgama Dairy Collective'), findsOneWidget);
      await _tap(tester, find.text('Member Businesses'));
      expect(find.text('Kamala’s coir mats'), findsOneWidget);
      expect(find.text('Kosgama Dairy Collective'), findsNothing);
      await _tap(tester, find.text('Society Businesses'));
      expect(find.text('Kosgama Dairy Collective'), findsOneWidget);
    },
  );
}
