import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/home/home_screens.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/society_admin/assign_staff_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_admin/create_society_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_admin/society_admin_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/demo_society_record_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/exco_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// 25 members in the agreed groups; seats 10–12 hold the three offices
/// unless [offices] says otherwise.
List<ExcoMember> _fullExco({
  Map<int, String> offices = const {
    10: 'President',
    11: 'Secretary',
    12: 'Treasurer',
  },
}) {
  final groups = [
    for (final (group, seats) in const [
      ('CHILDREN', 3),
      ('YOUTH', 3),
      ('MOTHERS', 3),
      ('ORDINARY', 9),
      ('ELDERS_COUNCIL', 7),
    ])
      for (var i = 0; i < seats; i++) group,
  ];
  return [
    for (final (index, group) in groups.indexed)
      ExcoMember(
        id: 'm${index + 1}',
        seatNumber: index + 1,
        fullName: 'Fictional Member ${index + 1}',
        position: offices[index + 1] ?? 'Member',
        seatType: group,
      ),
  ];
}

class _FakeAdmin implements SocietyAdminApi {
  _FakeAdmin({
    this.refuseCreate,
    this.options = hqOptions,
    this.failOptions = 0,
  });

  static const hqOptions = CreationOptions(
    districts: [DistrictChoice(id: 'd1', name: 'Kurunegala', coordinators: 2)],
    canSetGrade: true,
  );

  final SocietyRecordException? refuseCreate;
  final CreationOptions options;

  /// How many option loads fail before one succeeds.
  int failOptions;
  int optionLoads = 0;
  NewSociety? created;
  ({String deputy, String coordinator, String officer})? assigned;

  @override
  Future<CreationOptions> fetchCreationOptions() async {
    optionLoads++;
    if (failOptions > 0) {
      failOptions--;
      throw const SocietyRecordException('offline', offline: true);
    }
    return options;
  }

  @override
  Future<String> createSociety(NewSociety society) async {
    if (refuseCreate != null) throw refuseCreate!;
    created = society;
    return 'new-society';
  }

  @override
  Future<StaffChoices> fetchStaffChoices(String societyId) async =>
      const StaffChoices(
        districtManagers: [
          StaffChoice(
            id: 'dm',
            displayName: 'R. Fernando',
            username: 'r.fernando',
            assignedHere: false,
            otherSocieties: 0,
          ),
        ],
        deputies: [
          StaffChoice(
            id: 'ddm',
            displayName: 'P. Dissanayake',
            username: 'p.d',
            assignedHere: false,
            otherSocieties: 2,
          ),
        ],
        coordinators: [
          StaffChoice(
            id: 'spc',
            displayName: 'M. Herath',
            username: 'm.herath',
            assignedHere: false,
            otherSocieties: 4,
          ),
        ],
        officers: [
          StaffChoice(
            id: 'so',
            displayName: 'N. Wijesinghe',
            username: 'n.w',
            assignedHere: false,
            otherSocieties: 0,
          ),
        ],
      );

  @override
  Future<void> assignStaff(
    String societyId, {
    required String deputyId,
    required String coordinatorId,
    required String officerId,
  }) async {
    assigned = (
      deputy: deputyId,
      coordinator: coordinatorId,
      officer: officerId,
    );
  }
}

Future<void> _pump(WidgetTester tester, DemoStore store, Widget home) async {
  tester.view.physicalSize = const Size(412 * 3, 2400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ),
  );
  await tester.pumpAndSettle();
}

/// Counts how often a record is loaded, to see the overview reload.
class _CountingRecords extends DemoSocietyRecordApi {
  _CountingRecords({required super.user, required super.clock})
    : super(delay: Duration.zero);

  int loads = 0;

  @override
  Future<SocietyRecord> fetchRecord(String id) {
    loads++;
    return super.fetchRecord(id);
  }
}

Future<void> _choose(WidgetTester tester, String hint, String option) async {
  await tester.ensureVisible(find.text(hint).first);
  await tester.tap(find.text(hint).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(option).last);
  await tester.pumpAndSettle();
}

void main() {
  group('Exco completion (the API rules)', () {
    test('a new society with no Exco is incomplete', () {
      final status = ExcoStatus.of(const []);
      expect(status.complete, isFalse);
      expect(status.filledSeats, 0);
      expect(status.problems, ['No Exco members have been entered yet.']);
      expect(status.shortLabel, 'Not Entered Yet');
    });

    test('a partial Exco says how many seats are left', () {
      final status = ExcoStatus.of(_fullExco().sublist(9, 12));
      expect(status.complete, isFalse);
      expect(status.filledSeats, 3);
      expect(status.problems, ['22 of 25 seats are still to fill.']);
      expect(status.shortLabel, '3 of 25');
    });

    test('25 valid seats missing an office bearer stay incomplete', () {
      final status = ExcoStatus.of(
        _fullExco(offices: const {10: 'President', 11: 'Secretary'}),
      );
      expect(status.complete, isFalse);
      expect(status.filledSeats, 25);
      expect(status.missingOffices, ['Treasurer']);
      expect(status.problems, ['No Treasurer chosen yet.']);
      expect(status.shortLabel, 'No Treasurer');
    });

    test('a full Exco with all three office bearers is complete', () {
      final status = ExcoStatus.of(_fullExco());
      expect(status.complete, isTrue);
      expect(status.problems, isEmpty);
      expect(status.missingOffices, isEmpty);
    });

    test('an older record with two Treasurers is incomplete', () {
      final status = ExcoStatus.of(
        _fullExco(
          offices: const {
            10: 'President',
            11: 'Secretary',
            12: 'Treasurer',
            13: 'Treasurer',
          },
        ),
      );
      expect(status.complete, isFalse);
      expect(status.problems, [
        '2 members are recorded as Treasurer; choose one.',
      ]);
    });

    test('the record uses the status the server sent', () {
      final json = {
        'filledSeats': 25,
        'totalSeats': 25,
        'complete': false,
        'missingOffices': ['Treasurer'],
        'problems': ['No Treasurer chosen yet.'],
      };
      final status = ExcoStatus.fromJson(json);
      expect(status.complete, isFalse);
      expect(status.missingOffices, ['Treasurer']);
      expect(status.problems, ['No Treasurer chosen yet.']);
    });

    test(
      'saving refuses a second office holder and a group over its number',
      () {
        Map<String, Object?> seat(int n, String group, [String p = 'Member']) =>
            {'seatNumber': n, 'seatType': group, 'position': p};
        expect(
          excoSaveProblem([
            seat(1, 'ORDINARY', 'President'),
            seat(2, 'ORDINARY', 'President'),
          ]),
          'Choose only one President',
        );
        expect(
          excoSaveProblem([for (var n = 1; n <= 4; n++) seat(n, 'CHILDREN')]),
          "Council can have only 3 children's seats",
        );
        // A partial Exco, or 25 seats without office bearers, saves.
        expect(excoSaveProblem([seat(1, 'ORDINARY')]), isNull);
        expect(
          excoSaveProblem([
            for (final member in _fullExco(offices: const {}))
              member.toCouncilJson(),
          ]),
          isNull,
        );
      },
    );
  });

  testWidgets(
    'a full Exco without a Treasurer shows as incomplete and says why',
    (tester) async {
      final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
        ..switchDemoRole(UserRole.societyOfficer);
      const id = 'society-pahala-kosgama';
      final record = await store.societyRecords.fetchRecord(id);
      final treasurer = record.exco.firstWhere(
        (member) => member.position == 'Treasurer',
      );
      await store.societyRecords.updateCouncil(
        id,
        councilWith(
          record.exco,
          office: (seat: treasurer.seatNumber, office: 'Member'),
        ),
      );

      await _pump(tester, store, const SocietyRecordScreen(societyId: id));
      await tester.tap(find.widgetWithText(Tab, 'Members & Exco'));
      await tester.pumpAndSettle();

      expect(find.text('25 of 25 members entered'), findsOneWidget);
      expect(find.text('● Incomplete'), findsOneWidget);
      expect(find.text('● Complete'), findsNothing);
      expect(find.textContaining('No Treasurer chosen yet.'), findsOneWidget);
      expect(find.text('Treasurer Not Chosen'), findsOneWidget);
    },
  );

  testWidgets('HQ creates a society without an Exco, then assigns its staff', (
    tester,
  ) async {
    final admin = _FakeAdmin();
    final store = DemoStore(
      loadDelay: Duration.zero,
      clock: () => demoNow,
      societyAdminApi: admin,
    )..switchDemoRole(UserRole.hqAdmin);
    await _pump(tester, store, const CreateSocietyScreen());

    expect(find.text('The Exco Is Entered Later'), findsOneWidget);
    await tester.tap(find.text('Save and Assign Staff'));
    await tester.pumpAndSettle();
    expect(admin.created, isNull);
    expect(find.text('Choose the district.'), findsWidgets);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Fictional Wellawa Society');
    await tester.enterText(fields.at(1), 'S-777001');
    await _choose(tester, 'Choose a District', 'Kurunegala');
    await tester.enterText(fields.at(3), 'Fictional DS');
    await tester.enterText(fields.at(5), 'Fictional Road');
    await tester.enterText(fields.at(6), '164');
    await tester.tap(find.text('Save and Assign Staff'));
    await tester.pumpAndSettle();

    expect(admin.created?.nameEn, 'Fictional Wellawa Society');
    expect(admin.created!.toJson().containsKey('council'), isFalse);
    expect(admin.created!.toJson()['districtId'], 'd1');

    // Step 2: all three roles are needed before saving.
    expect(find.byType(AssignStaffScreen), findsOneWidget);
    expect(find.text('R. Fernando'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save Assignments');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await _choose(tester, 'Choose a Person', 'P. Dissanayake');
    await _choose(tester, 'Choose a Person', 'M. Herath');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await _choose(tester, 'Choose a Person', 'N. Wijesinghe');
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(admin.assigned, (deputy: 'ddm', coordinator: 'spc', officer: 'so'));
  });

  group('issue #272: a District Manager creates in their district', () {
    const dmOptions = CreationOptions(
      districts: [
        DistrictChoice(id: 'dm-d', name: 'Kurunegala', coordinators: 2),
      ],
      canSetGrade: false,
    );

    DemoStore dmStore(
      _FakeAdmin admin, {
      UserRole role = UserRole.districtManager,
    }) => DemoStore(
      loadDelay: Duration.zero,
      clock: () => demoNow,
      societyAdminApi: admin,
    )..switchDemoRole(role);

    testWidgets('the district is fixed and no grade is chosen or sent', (
      tester,
    ) async {
      final admin = _FakeAdmin(options: dmOptions);
      await _pump(tester, dmStore(admin), const CreateSocietyScreen());

      expect(find.text('Choose a District'), findsNothing);
      expect(find.text('Kurunegala'), findsOneWidget);
      expect(
        find.text('You create societies in your own district.'),
        findsOneWidget,
      );
      expect(find.text('Grade C · Needs Strengthening'), findsOneWidget);
      expect(
        find.text(
          'New societies start at grade C. HQ confirms or changes the grade.',
        ),
        findsOneWidget,
      );

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Fictional Wellawa Society');
      await tester.enterText(fields.at(1), 'S-777003');
      await tester.enterText(fields.at(3), 'Fictional DS');
      await tester.enterText(fields.at(5), 'Fictional Road');
      await tester.enterText(fields.at(6), '80');
      await tester.tap(find.text('Save and Assign Staff'));
      await tester.pumpAndSettle();

      final sent = admin.created!.toJson();
      expect(sent['districtId'], 'dm-d');
      expect(sent.containsKey('grade'), isFalse);
      // The same assign step as HQ follows.
      expect(find.byType(AssignStaffScreen), findsOneWidget);
    });

    testWidgets('with no SPC in the district the form is not offered', (
      tester,
    ) async {
      final admin = _FakeAdmin(
        options: const CreationOptions(
          districts: [DistrictChoice(id: 'dm-d', name: 'Kurunegala')],
          canSetGrade: false,
        ),
      );
      await _pump(tester, dmStore(admin), const CreateSocietyScreen());
      expect(find.text('No SPC Available in Kurunegala'), findsOneWidget);
      expect(
        find.textContaining('Ask HQ to add or reactivate'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(admin.created, isNull);
    });

    testWidgets('the form waits for the options, with a retry', (tester) async {
      final admin = _FakeAdmin(options: dmOptions, failOptions: 1);
      await _pump(tester, dmStore(admin), const CreateSocietyScreen());
      // Nothing to type into while it is not known what may be created.
      expect(find.byType(TextField), findsNothing);
      expect(find.text('The districts could not be loaded.'), findsOneWidget);
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsWidgets);
      expect(
        find.text('You create societies in your own district.'),
        findsOneWidget,
      );
    });

    testWidgets('the DM can assign staff later from their own society only', (
      tester,
    ) async {
      final admin = _FakeAdmin(options: dmOptions);
      DemoStore? holder;
      late final _CountingRecords records;
      final store = DemoStore(
        loadDelay: Duration.zero,
        clock: () => demoNow,
        societyAdminApi: admin,
        societyRecordApi: records = _CountingRecords(
          user: () => holder?.user,
          clock: () => demoNow,
        ),
      )..switchDemoRole(UserRole.districtManager);
      holder = store;
      // Pahala Kosgama is in the DM's district (Kurunegala).
      await _pump(
        tester,
        store,
        const SocietyRecordScreen(societyId: 'society-pahala-kosgama'),
      );
      final assign = find.byKey(const ValueKey('overview.assignStaff'));
      await tester.ensureVisible(assign);
      await tester.tap(assign);
      await tester.pumpAndSettle();
      expect(find.byType(AssignStaffScreen), findsOneWidget);

      // Saving returns to the record, which loads again with the new staff.
      final before = records.loads;
      await _choose(tester, 'Choose a Person', 'P. Dissanayake');
      await _choose(tester, 'Choose a Person', 'M. Herath');
      await _choose(tester, 'Choose a Person', 'N. Wijesinghe');
      await tester.tap(find.widgetWithText(FilledButton, 'Save Assignments'));
      await tester.pumpAndSettle();
      expect(find.byType(AssignStaffScreen), findsNothing);
      expect(admin.assigned, (
        deputy: 'ddm',
        coordinator: 'spc',
        officer: 'so',
      ));
      expect(records.loads, greaterThan(before));

      // A DDM, even assigned to it, cannot.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(
        tester,
        dmStore(admin, role: UserRole.deputyDistrictManager),
        const SocietyRecordScreen(societyId: 'society-pahala-kosgama'),
      );
      expect(find.byKey(const ValueKey('overview.assignStaff')), findsNothing);
    });

    testWidgets('only the DM gets Create society and the guidance, once', (
      tester,
    ) async {
      final admin = _FakeAdmin(options: dmOptions);
      final store = dmStore(admin);
      await _pump(tester, store, const DistrictSocietiesScreen());
      expect(find.text('Create Society'), findsOneWidget);
      expect(find.text('New: Create and Assign Societies'), findsOneWidget);
      expect(
        find.textContaining('You can now create societies in Kurunegala.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();
      expect(find.text('New: Create and Assign Societies'), findsNothing);
      // Opening the screen again does not bring it back for this account,
      // and nothing is loaded for a guide that will not show.
      final loads = admin.optionLoads;
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(tester, store, const DistrictSocietiesScreen());
      expect(find.text('New: Create and Assign Societies'), findsNothing);
      expect(admin.optionLoads, loads);

      // A DDM's societies screen offers neither.
      await tester.pumpWidget(const SizedBox.shrink());
      await _pump(
        tester,
        dmStore(admin, role: UserRole.deputyDistrictManager),
        const DistrictSocietiesScreen(),
      );
      expect(find.text('Create Society'), findsNothing);
      expect(find.text('New: Create and Assign Societies'), findsNothing);
    });
  });

  testWidgets('a role the server refuses cannot create a society', (
    tester,
  ) async {
    final admin = _FakeAdmin(
      refuseCreate: const SocietyRecordException(
        'Only HQ can do this',
        status: 403,
      ),
    );
    final store = DemoStore(
      loadDelay: Duration.zero,
      clock: () => demoNow,
      societyAdminApi: admin,
    )..switchDemoRole(UserRole.societyOfficer);
    await _pump(tester, store, const CreateSocietyScreen());
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Fictional Society');
    await tester.enterText(fields.at(1), 'S-777002');
    await _choose(tester, 'Choose a District', 'Kurunegala');
    await tester.enterText(fields.at(3), 'Fictional DS');
    await tester.enterText(fields.at(5), 'Fictional Road');
    await tester.enterText(fields.at(6), '90');
    await tester.tap(find.text('Save and Assign Staff'));
    await tester.pumpAndSettle();
    expect(find.text('The Society Was Not Created'), findsOneWidget);
    expect(find.textContaining('Only HQ can do this'), findsOneWidget);
    expect(find.byType(AssignStaffScreen), findsNothing);
  });
}
