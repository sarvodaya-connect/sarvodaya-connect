import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sarvodaya_connect_mobile/src/app.dart';
import 'package:sarvodaya_connect_mobile/src/drafts/draft_store.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/screens/founder_welcome_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_setup/location_service.dart';
import 'package:sarvodaya_connect_mobile/src/society_setup/society_setup_api.dart';
import 'package:sarvodaya_connect_mobile/src/society_setup/society_setup_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';

import 'test_helpers.dart';

/// Issue #271: first-sign-in society setup on the phone, after the founder
/// welcome (#270), against the demonstration API. Everything is fictional;
/// the demo society's S number is S-104233.

/// Scripted answers from the phone's location services.
class _ScriptedLocation implements LocationService {
  _ScriptedLocation({
    this.access = const [LocationAccess.granted],
    this.captures = const [true],
    this.accuracy = 11.6,
  });

  /// The reading's accuracy in metres.
  final double accuracy;

  /// Answers to check/request, one per call; the last repeats.
  final List<LocationAccess> access;

  /// true captures a reading; false fails. One per call; the last repeats.
  final List<bool> captures;
  var _access = 0;
  var _captures = 0;
  var requests = 0;
  var settingsOpened = 0;

  LocationAccess _next() => access[(_access++).clamp(0, access.length - 1)];

  @override
  Future<LocationAccess> check() async => _next();

  @override
  Future<LocationAccess> request() async {
    requests++;
    return _next();
  }

  @override
  Future<CapturedLocation> capture() async {
    final ok = captures[(_captures++).clamp(0, captures.length - 1)];
    if (!ok) throw const LocationCaptureException(timedOut: true);
    return CapturedLocation(
      latitude: 7.48631,
      longitude: 80.36472,
      accuracyMeters: accuracy,
    );
  }

  @override
  Future<bool> openSettings({bool locationServices = false}) async {
    settingsOpened++;
    return true;
  }
}

/// The demo API, except that finishing is refused as the server would:
/// [rejectLocation] refuses the location (400, validation); [mismatch] says the
/// S number no longer matches on finishing (400) and on checking again.
class _RefusingSetupApi extends DemoSocietySetupApi {
  _RefusingSetupApi({this.rejectLocation = false, this.mismatch = false})
    : super(clock: () => demoNow);

  final bool rejectLocation;
  bool mismatch;
  var completions = 0;

  @override
  Future<void> verify(String societyId, String societyCode) async {
    if (mismatch && completions > 0) {
      throw const SetupException('S number does not match', status: 400);
    }
    return super.verify(societyId, societyCode);
  }

  @override
  Future<DateTime> complete(
    String societyId,
    String societyCode, {
    CapturedLocation? location,
  }) async {
    completions++;
    if (mismatch) {
      throw const SetupException('S number does not match', status: 400);
    }
    if (rejectLocation && location != null) {
      throw const SetupException('Request validation failed', status: 400);
    }
    return super.complete(societyId, societyCode, location: location);
  }
}

DemoStore _store({
  LocationService? location,
  MemoryDraftStorage? drafts,
  SocietySetupApi? api,
}) {
  return DemoStore(
    loadDelay: Duration.zero,
    clock: () => demoNow,
    showSplash: false,
    languageChosen: true,
    societySetupApi: api,
    locationService: location,
    draftStorage: drafts,
  )..setDemoOptions(firstSignInSetup: true);
}

DemoSocietySetupApi _api(DemoStore store) =>
    store.societySetup as DemoSocietySetupApi;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Signs in with the demo account: the founder welcome shows first, then
/// (once its hold ends) whatever comes next.
Future<void> _signIn(WidgetTester tester) async {
  await tester.tap(find.text('Use demo account'));
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  expect(find.byType(FounderWelcomeScreen), findsOneWidget);
  expect(find.byType(SocietySetupScreen), findsNothing);
  await tester.pumpAndSettle();
  expect(find.byType(FounderWelcomeScreen), findsNothing);
}

Future<void> _confirmAndVerify(WidgetTester tester) async {
  await _tap(tester, find.text('Yes, This Is My Society'));
  await tester.enterText(find.byType(TextField), 's-104 233');
  await _tap(tester, find.text('Check S Number'));
}

void main() {
  test('setup is due only when the API says so for a Society Officer', () {
    Map<String, dynamic> json(String role, {bool withField = true}) => {
      'id': 'u1',
      'displayName': 'Fictional Officer',
      'roles': [role],
      'districtIds': <String>[],
      'societyIds': ['s1'],
      if (withField) 'societySetupCompletedAt': null,
    };
    expect(
      AuthenticatedUser.fromJson(json('SOCIETY_OFFICER')).societySetupPending,
      isTrue,
    );
    expect(
      AuthenticatedUser.fromJson({
        ...json('SOCIETY_OFFICER'),
        'societySetupCompletedAt': '2026-12-01T04:30:00.000Z',
      }).societySetupPending,
      isFalse,
    );
    // An older API sends nothing: the officer is never held back.
    expect(
      AuthenticatedUser.fromJson(json('SOCIETY_OFFICER', withField: false))
          .societySetupPending,
      isFalse,
    );
    expect(
      AuthenticatedUser.fromJson(json('PROGRAMME_COORDINATOR'))
          .societySetupPending,
      isFalse,
    );
  });

  testWidgets('success: welcome, then setup, then Home; a returning sign-in '
      'skips it', (tester) async {
    final location = _ScriptedLocation();
    final store = await pumpApp(tester, store: _store(location: location));
    await _signIn(tester);

    expect(find.byType(SocietySetupScreen), findsOneWidget);
    expect(find.text('STEP 1 OF 3'), findsOneWidget);
    // The full assigned name, to confirm.
    expect(find.text('Pahala Kosgama SSS'), findsOneWidget);

    // A wrong S number is refused without revealing the right one.
    await _tap(tester, find.text('Yes, This Is My Society'));
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    await _tap(tester, find.text('Check S Number'));
    expect(find.text('Enter the S number.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'S-999999');
    await _tap(tester, find.text('Check S Number'));
    expect(
      find.textContaining('does not match your assigned society'),
      findsOneWidget,
    );
    expect(
      find.textContaining('ask your District Manager or HQ'),
      findsWidgets,
    );
    expect(find.textContaining('104233'), findsNothing);

    // Case and spaces do not matter.
    await tester.enterText(find.byType(TextField), 's-104 233');
    await _tap(tester, find.text('Check S Number'));
    expect(find.text('STEP 3 OF 3'), findsOneWidget);

    // Why location is needed comes before the phone's prompt.
    expect(find.text('Record Where Your Society Is'), findsOneWidget);
    expect(location.requests, 0);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Location Found'), findsOneWidget);
    expect(find.text('Accurate to about 12 m'), findsOneWidget);
    await _tap(tester, find.text('Use This Location'));

    // Home, with the society's full name.
    expect(find.byType(SocietySetupScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(_api(store).savedLocation?.accuracyMeters, 11.6);
    expect(store.societySetupPending, isFalse);

    // Signing in again goes straight to Home after the welcome.
    store.signOut();
    await tester.pumpAndSettle();
    await _signIn(tester);
    expect(find.byType(SocietySetupScreen), findsNothing);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('the wrong society: a way out, then back', (tester) async {
    await pumpApp(tester, store: _store());
    await _signIn(tester);
    await _tap(tester, find.text('This Isn’t My Society'));
    expect(find.text('Ask for Your Assignment to Be Checked'), findsOneWidget);
    await _tap(tester, find.text('Back'));
    expect(find.text('Is This Your Society?'), findsOneWidget);
    await _tap(tester, find.text('This Isn’t My Society'));
    await _tap(tester, find.text('Sign Out'));
    expect(find.text('Use demo account'), findsOneWidget);
  });

  testWidgets('denied: try again, then continue without a location', (
    tester,
  ) async {
    final location = _ScriptedLocation(access: const [LocationAccess.denied]);
    final store = await pumpApp(tester, store: _store(location: location));
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Location Is Off for Sarvodaya Connect'), findsOneWidget);
    expect(location.requests, 1);
    await _tap(tester, find.text('Try again'));
    expect(location.requests, 2);
    await _tap(tester, find.text('Continue Without Location'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(_api(store).savedLocation, isNull);
  });

  testWidgets('refused for good: Open Settings, then allowed', (tester) async {
    final location = _ScriptedLocation(
      access: const [LocationAccess.deniedForever, LocationAccess.granted],
    );
    await pumpApp(tester, store: _store(location: location));
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.textContaining('in your phone’s settings'), findsOneWidget);
    await _tap(tester, find.text('Open Settings'));
    expect(location.settingsOpened, 1);
    await _tap(tester, find.text('Try again'));
    expect(find.text('Location Found'), findsOneWidget);
  });

  testWidgets('location turned off on the phone', (tester) async {
    final location = _ScriptedLocation(
      access: const [LocationAccess.serviceOff],
    );
    await pumpApp(tester, store: _store(location: location));
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Location Is Turned Off on This Phone'), findsOneWidget);
    await _tap(tester, find.text('Open Settings'));
    expect(location.settingsOpened, 1);
  });

  testWidgets('a failed capture is retried', (tester) async {
    final location = _ScriptedLocation(captures: const [false, true]);
    await pumpApp(tester, store: _store(location: location));
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Couldn’t Find Your Location'), findsOneWidget);
    await _tap(tester, find.text('Try again'));
    expect(find.text('Accurate to about 12 m'), findsOneWidget);
  });

  testWidgets('offline: the step is kept and can be retried', (tester) async {
    final store = await pumpApp(tester, store: _store());
    await _signIn(tester);
    await _tap(tester, find.text('Yes, This Is My Society'));
    store.setDemoOptions(offline: true);
    await tester.enterText(find.byType(TextField), 'S-104233');
    await _tap(tester, find.text('Check S Number'));
    expect(find.textContaining('You’re offline'), findsOneWidget);
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    store.setDemoOptions(offline: false);
    await _tap(tester, find.text('Check S Number'));
    expect(find.text('STEP 3 OF 3'), findsOneWidget);
  });

  testWidgets('an interruption keeps the finished steps', (tester) async {
    final drafts = MemoryDraftStorage();
    final location = _ScriptedLocation();
    var store = await pumpApp(
      tester,
      store: _store(location: location, drafts: drafts),
    );
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Location Found'), findsOneWidget);

    // The app is closed and opened again; the officer signs in again.
    await tester.pumpWidget(const SizedBox());
    store = _store(location: location, drafts: drafts);
    await tester.pumpWidget(SarvodayaConnectApp(store: store));
    await tester.pumpAndSettle();
    await _signIn(tester);
    expect(find.text('STEP 3 OF 3'), findsOneWidget);
    expect(
      find.textContaining('Picking up where you left off'),
      findsOneWidget,
    );
    expect(find.text('Accurate to about 12 m'), findsOneWidget);
    await _tap(tester, find.text('Use This Location'));
    expect(find.byType(NavigationBar), findsOneWidget);

    // Finished: nothing is left on the phone.
    expect(
      await store.drafts.read(DraftKind.societySetup, 'society-pahala-kosgama'),
      isNull,
    );
  });

  testWidgets('a location the server refuses keeps the officer on the '
      'location step', (tester) async {
    final api = _RefusingSetupApi(rejectLocation: true);
    final store = await pumpApp(
      tester,
      store: _store(location: _ScriptedLocation(), api: api),
    );
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    await _tap(tester, find.text('Use This Location'));

    expect(find.text('STEP 3 OF 3'), findsOneWidget);
    expect(find.textContaining('isn’t accurate enough'), findsOneWidget);
    expect(find.textContaining('does not match'), findsNothing);
    expect(find.text('Record Where Your Society Is'), findsOneWidget);
    await _tap(tester, find.text('Continue Without Location'));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(store.societySetupPending, isFalse);
  });

  testWidgets('an S number that no longer matches goes back to step 2', (
    tester,
  ) async {
    final api = _RefusingSetupApi(mismatch: true);
    await pumpApp(
      tester,
      store: _store(location: _ScriptedLocation(), api: api),
    );
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    await _tap(tester, find.text('Use This Location'));
    expect(find.text('STEP 2 OF 3'), findsOneWidget);
    expect(find.textContaining('does not match'), findsOneWidget);
  });

  testWidgets('a reading outside the accepted accuracy is not sent', (
    tester,
  ) async {
    final store = await pumpApp(
      tester,
      store: _store(location: _ScriptedLocation(accuracy: 25000)),
    );
    await _signIn(tester);
    await _confirmAndVerify(tester);
    await _tap(tester, find.text('Allow Location'));
    expect(find.text('Couldn’t Find Your Location'), findsOneWidget);
    await _tap(tester, find.text('Continue Without Location'));
    expect(_api(store).savedLocation, isNull);
  });

  testWidgets('another role goes straight to Home', (tester) async {
    final store = _store()..switchDemoRole(UserRole.programmeCoordinator);
    await pumpApp(tester, store: store);
    expect(find.byType(SocietySetupScreen), findsNothing);
  });
}
