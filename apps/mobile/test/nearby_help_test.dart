import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/demo_incident_api.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/incident_api.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/incident_screens.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/nearby_help_api.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Issue #276 (V6 M44n, M44h): nearby incidents and offers of help for
/// Society Officers. Every society, person and number here is fictional.

const _helper = SocietyRef(
  id: 'helper',
  name: 'Fictional Helper Society',
  code: 'S-1',
  districtName: 'Fictional District',
);
const _affected = SocietyRef(
  id: 'affected',
  name: 'Fictional Affected Society',
  code: 'S-2',
  districtName: 'Fictional District',
);

IncidentSummary _incident(String id, {bool closed = false}) => IncidentSummary(
  id: id,
  reference: 'INC-2026-$id',
  title: 'Fictional flood $id',
  type: 'FLOOD',
  isClosed: closed,
  areaNames: const ['Fictional District'],
  reportingSociety: _affected,
  openedByName: 'Fictional HQ',
  openedByRole: 'HQ_ADMIN',
  openedAt: demoNow.subtract(const Duration(hours: 3)),
  societiesInArea: 10,
  assessed: 2,
);

const _water = RequestedItem(
  id: 'req-water',
  need: 'DRINKING_WATER',
  title: 'Drinking water for 40 families',
  quantity: 200,
  unit: 'litres',
  forSociety: _affected,
);

/// Answers from fixed data; offers are remembered by their id, like the API.
class _FakeNearby implements NearbyHelpApi {
  _FakeNearby({
    this.rows = const [],
    this.requested = const [_water],
    this.closed = false,
    this.contact = const AffectedContact(
      society: _affected,
      name: 'Fictional President',
      position: 'President',
      phone: '+94 77 000 0002',
    ),
    this.nearbyError,
  });

  final List<NearbyIncident> rows;
  final List<RequestedItem> requested;
  final bool closed;
  final AffectedContact? contact;
  final IncidentException? nearbyError;
  bool offline = false;
  bool loseOfferResponse = false;
  IncidentException? helpError;
  final sentIds = <String>[];
  final sent = <HelpOfferInput>[];
  final _offers = <HelpOffer>[];

  @override
  Future<NearbyList> nearby() async {
    if (nearbyError != null) throw nearbyError!;
    return NearbyList(society: _helper, incidents: rows);
  }

  @override
  Future<HelpView> help(String incidentId) async {
    if (helpError case final error?) throw error;
    return HelpView(
      incident: _incident(incidentId, closed: closed),
      location: 'Fictional canal road',
      hasCoordinates: true,
      canOffer: !closed,
      requested: requested,
      contact: contact,
      yourOffers: List.of(_offers),
    );
  }

  @override
  Future<HelpOffer> offer(String incidentId, HelpOfferInput input) async {
    sentIds.add(input.clientMutationId);
    if (offline) {
      throw const IncidentException('offline', offline: true);
    }
    sent.add(input);
    final request = requested.where((r) => r.id == input.requestId).firstOrNull;
    final offer = HelpOffer(
      id: 'offer-${_offers.length}',
      need: request?.need ?? input.need!,
      quantity: input.quantity,
      unit: input.unit ?? request?.unit ?? '',
      note: input.note ?? '',
      requestId: request?.id,
      requestTitle: request?.title,
      offeredAt: demoNow,
    );
    _offers.insert(0, offer);
    if (loseOfferResponse) {
      throw const IncidentException('The server did not answer', offline: true);
    }
    return offer;
  }
}

NearbyIncident _row(
  String id, {
  bool pinned = true,
  int requested = 1,
  int offers = 0,
  bool own = false,
}) => NearbyIncident(
  incident: _incident(id),
  location: pinned ? 'Fictional canal road' : 'Fictional hill road',
  hasCoordinates: pinned,
  concernsYourSociety: own,
  requestedItems: requested,
  yourOffers: offers,
);

Future<void> _pump(WidgetTester tester, Widget home, NearbyHelpApi api) async {
  tester.view.physicalSize = const Size(402 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final store = DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    incidentApi: DemoIncidentApi(clock: () => demoNow),
    nearbyHelpApi: api,
  )..switchDemoRole(UserRole.societyOfficer);
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'M44n: lists nearby incidents, with HQ requests and unpinned locations',
    (tester) async {
      await _pump(
        tester,
        const NearbyIncidentsScreen(),
        _FakeNearby(
          rows: [
            _row('01', requested: 2, offers: 1),
            _row('02', pinned: false, requested: 0),
            _row('03', own: true),
          ],
        ),
      );
      expect(
        find.textContaining('Active incidents in Fictional District'),
        findsOneWidget,
      );
      expect(find.text('● HQ Asked for 2 Items'), findsOneWidget);
      expect(find.text('● You Offered Help'), findsOneWidget);
      expect(find.text('● No HQ Requests Yet'), findsOneWidget);
      expect(
        find.text('Fictional hill road · Not pinned on the map'),
        findsOneWidget,
      );
      // Two can be helped; the officer's own society's incident is opened instead.
      expect(find.text('How Can I Help?'), findsNWidgets(2));
      expect(find.text('Open Incident'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    },
  );

  testWidgets('M44n: no active incidents', (tester) async {
    await _pump(tester, const NearbyIncidentsScreen(), _FakeNearby());
    expect(find.text('No Active Incidents Near You'), findsOneWidget);
    expect(
      find.text('Active incidents in Fictional District will show here.'),
      findsOneWidget,
    );
  });

  testWidgets('M44n: an officer without a society is told so', (tester) async {
    await _pump(
      tester,
      const NearbyIncidentsScreen(),
      _FakeNearby(
        nearbyError: const IncidentException(
          'You are not assigned to a society yet. Ask your District Manager.',
          status: 404,
        ),
      ),
    );
    expect(find.text('No Society Yet'), findsOneWidget);
    expect(find.textContaining('not assigned to a society'), findsOneWidget);
  });

  testWidgets(
    'M44h: answers an HQ request, confirms it and lists it as the society’s own offer',
    (tester) async {
      final api = _FakeNearby();
      await _pump(tester, const HowCanIHelpScreen(incidentId: '01'), api);
      expect(find.text('Drinking water for 40 families'), findsOneWidget);
      expect(
        find.textContaining(
          'Drinking Water · 200 litres · for Fictional Affected Society',
        ),
        findsOneWidget,
      );
      expect(find.text('Fictional Affected Society'), findsOneWidget);
      expect(
        find.textContaining('Fictional President · President'),
        findsOneWidget,
      );
      expect(find.textContaining('+94 77 000 0002'), findsOneWidget);
      expect(find.byTooltip('Call +94 77 000 0002'), findsOneWidget);

      await _tap(tester, find.text('Offer This'));
      expect(
        find.text('HQ asked for drinking water: 200 litres'),
        findsOneWidget,
      );
      // A request fixes the kind of help, so there is nothing to choose.
      expect(find.byType(ChoiceChip), findsNothing);
      await tester.enterText(
        find.widgetWithText(TextField, 'How Many? (Optional)'),
        '80',
      );
      await _tap(tester, find.text('Send Offer'));

      expect(find.text('Offer Sent'), findsOneWidget);
      expect(
        find.text('Drinking water for 40 families · 80 litres'),
        findsOneWidget,
      );
      expect(api.sent.single.requestId, 'req-water');
      expect(api.sent.single.quantity, 80);
      expect(api.sent.single.need, isNull);

      await _tap(tester, find.text('Done'));
      expect(find.text('Your Offers'), findsOneWidget);
      expect(find.text('● Offered by Your Society'), findsOneWidget);
      expect(find.textContaining('Answers HQ’s request'), findsOneWidget);
    },
  );

  testWidgets('no HQ request: a general offer needs a kind of help', (
    tester,
  ) async {
    final api = _FakeNearby(requested: const [], contact: null);
    await _pump(tester, const HowCanIHelpScreen(incidentId: '02'), api);
    expect(
      find.textContaining('HQ has not asked for anything yet'),
      findsOneWidget,
    );
    expect(
      find.textContaining('has not shared a contact number'),
      findsOneWidget,
    );

    await _tap(tester, find.text('Offer Help'));
    await _tap(tester, find.text('Send Offer'));
    expect(find.text('Choose what kind of help you offer.'), findsOneWidget);
    expect(api.sent, isEmpty);

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Volunteers'));
    await tester.enterText(
      find.widgetWithText(TextField, 'How Many? (Optional)'),
      '6',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Unit (Optional)'),
      'people',
    );
    await _tap(tester, find.text('Send Offer'));
    expect(find.text('Offer Sent'), findsOneWidget);
    expect(api.sent.single.need, 'VOLUNTEERS');
    expect(api.sent.single.unit, 'people');
    expect(api.sent.single.requestId, isNull);
  });

  testWidgets('closed incident: says so and takes no offers', (tester) async {
    await _pump(
      tester,
      const HowCanIHelpScreen(incidentId: '03'),
      _FakeNearby(closed: true),
    );
    expect(find.text('This Incident Is Closed'), findsOneWidget);
    expect(find.text('Offer This'), findsNothing);
    expect(find.text('Offer Something Else'), findsNothing);
    // What HQ asked for stays readable.
    expect(find.text('Drinking water for 40 families'), findsOneWidget);
  });

  testWidgets('an unconfirmed offer keeps its fields and retry ID', (
    tester,
  ) async {
    final api = _FakeNearby()..offline = true;
    await _pump(tester, const HowCanIHelpScreen(incidentId: '01'), api);
    await _tap(tester, find.text('Offer This'));
    await _tap(tester, find.text('Send Offer'));
    expect(find.text('Offer Not Confirmed'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).enabled,
      isFalse,
    );
    expect(find.textContaining('You’re offline'), findsOneWidget);

    api.offline = false;
    await _tap(tester, find.text('Retry Offer'));
    expect(find.text('Offer Sent'), findsOneWidget);
    expect(api.sentIds, hasLength(2));
    expect(api.sentIds.toSet(), hasLength(1));
  });

  testWidgets('closing an unconfirmed offer refreshes the recorded offers', (
    tester,
  ) async {
    final api = _FakeNearby()..loseOfferResponse = true;
    await _pump(tester, const HowCanIHelpScreen(incidentId: '01'), api);
    expect(find.text('Your Offers'), findsNothing);

    await _tap(tester, find.text('Offer This'));
    await _tap(tester, find.text('Send Offer'));
    expect(find.text('Offer Not Confirmed'), findsOneWidget);
    await _tap(tester, find.byTooltip('Close'));

    expect(api.sentIds, hasLength(1));
    expect(find.text('Your Offers'), findsOneWidget);
    expect(find.textContaining('Answers HQ’s request'), findsOneWidget);
  });

  testWidgets('invalid quantities stay in the form and blank is optional', (
    tester,
  ) async {
    final api = _FakeNearby();
    await _pump(tester, const HowCanIHelpScreen(incidentId: '01'), api);
    await _tap(tester, find.text('Offer This'));
    final field = find.widgetWithText(TextField, 'How Many? (Optional)');

    for (final value in ['0', '1.5', '-2', '1000001']) {
      await tester.enterText(field, value);
      await _tap(tester, find.text('Send Offer'));
      expect(
        find.text('Enter a whole number from 1 to 1,000,000.'),
        findsOneWidget,
      );
      expect(tester.widget<TextField>(field).controller!.text, value);
      expect(api.sentIds, isEmpty);
    }

    await tester.enterText(field, '');
    await _tap(tester, find.text('Send Offer'));
    expect(find.text('Offer Sent'), findsOneWidget);
    expect(api.sent.single.quantity, isNull);
  });

  test('demo offline blocks nearby reads and offer creation', () async {
    final store = DemoStore(clock: () => demoNow, demo: true);
    addTearDown(store.dispose);
    final api = store.nearbyHelp;
    final incidentId = (await api.nearby()).incidents.first.incident.id;
    final offlineError = throwsA(
      isA<IncidentException>().having((e) => e.offline, 'offline', true),
    );
    const offer = HelpOfferInput(clientMutationId: 'm1', need: 'CLOTHING');

    store.setDemoOptions(offline: true);
    await expectLater(api.nearby(), offlineError);
    await expectLater(api.help(incidentId), offlineError);
    await expectLater(api.offer(incidentId, offer), offlineError);

    store.setDemoOptions(offline: false);
    expect((await api.help(incidentId)).yourOffers, isEmpty);
    await api.offer(incidentId, offer);
    expect((await api.help(incidentId)).yourOffers, hasLength(1));
  });

  testWidgets('refresh clears contact details after access is lost', (
    tester,
  ) async {
    final api = _FakeNearby();
    await _pump(tester, const HowCanIHelpScreen(incidentId: '01'), api);
    expect(
      find.textContaining('Fictional President · President'),
      findsOneWidget,
    );

    api.helpError = const IncidentException('Not found', status: 404);
    await tester
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();

    expect(find.text('Incident Not Available'), findsOneWidget);
    expect(
      find.textContaining('Fictional President · President'),
      findsNothing,
    );
    expect(find.text('Offer This'), findsNothing);
  });

  testWidgets('the home link opens nearby incidents', (tester) async {
    await _pump(
      tester,
      const Scaffold(body: NearbyIncidentsLink()),
      _FakeNearby(rows: [_row('01')]),
    );
    await _tap(tester, find.text('Incidents Near You'));
    expect(find.text('Fictional flood 01'), findsOneWidget);
    expect(find.text('How Can I Help?'), findsOneWidget);
  });

  test('an offer sends only what was filled in', () {
    expect(
      const HelpOfferInput(
        clientMutationId: 'm1',
        need: 'CLOTHING',
        unit: '  ',
        note: '',
      ).toJson(),
      {'clientMutationId': 'm1', 'need': 'CLOTHING'},
    );
  });
}
