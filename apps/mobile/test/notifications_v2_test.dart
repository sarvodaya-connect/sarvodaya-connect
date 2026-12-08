import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarvodaya_connect_mobile/src/auth/api_auth_service.dart';
import 'package:sarvodaya_connect_mobile/src/incidents/incident_screens.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/generated/app_localizations.dart';
import 'package:sarvodaya_connect_mobile/src/models/notification.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/notifications/notification_destination.dart';
import 'package:sarvodaya_connect_mobile/src/notifications/notification_open_screen.dart';
import 'package:sarvodaya_connect_mobile/src/screens/notifications_screen.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/activity_screens.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_models.dart';
import 'package:sarvodaya_connect_mobile/src/society_record/society_record_screen.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

import 'test_helpers.dart';

/// Issue #277 (Notifications V2) on the phone. The signed-in tests use the
/// real API client over a mock connection; every account, society and id is
/// fictional and nothing contacts a real API.

const _society = '22222222-2222-4222-8222-222222222222';
const _activity = '11111111-1111-4111-8111-111111111111';
const _incident = '33333333-3333-4333-8333-333333333333';

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

Map<String, dynamic> _row(
  String id,
  String title, {
  String? link,
  String? body,
  String topic = 'RECORDS',
  String category = 'REQUEST',
}) => {
  'id': id,
  'category': category,
  'topic': topic,
  'title': title,
  'body': ?body,
  'linkPath': ?link,
  'read': false,
  'createdAt': '2026-12-08T04:00:00.000Z',
};

/// The API as the phone sees it. Linked records answer with [recordStatus],
/// or drop the connection when it is 0.
class _Server {
  var recordStatus = 403;
  final requests = <String>[];

  /// A list request for this filter answers late, with a server error.
  String? failFilter;

  late final client = MockClient((request) async {
    final path = request.url.path.replaceFirst('/api/v1', '');
    final query = request.url.query;
    requests.add('${request.method} $path${query.isEmpty ? '' : '?$query'}');
    if (path == '/identity/login') {
      return _json({
        'token': 'token-fictional',
        'user': {
          'id': 'fictional-dm',
          'displayName': 'Fictional DM',
          'roles': ['DISTRICT_MANAGER'],
          'districtIds': ['d1'],
          'societyIds': <String>[],
        },
      });
    }
    if (path == '/notifications' && request.method == 'GET') {
      final filter = request.url.queryParameters['filter'];
      if (filter != null && filter == failFilter) {
        await Future<void>.delayed(const Duration(milliseconds: 30));
        return _json({
          'error': {'message': 'Fictional failure'},
        }, 500);
      }
      final incidents = filter == 'incidents';
      return _json({
        'data': [
          if (!incidents) ...[
            _row(
              'n-society',
              'HQ request: Fictional minutes',
              link: '/societies/$_society',
              body: 'Please respond by 15 Dec 2026.',
              topic: 'INFORMATION_REQUEST',
            ),
            _row(
              'n-activity',
              'Activity to approve: Fictional camp',
              link: '/activities-to-approve/$_activity',
              topic: 'ACTIVITY',
              category: 'APPROVAL',
            ),
            _row(
              'n-membership',
              'Membership correction to review',
              link: '/membership/corrections',
            ),
            _row('n-plain', 'Fictional notice without a link'),
          ],
          _row(
            'n-incident',
            'New incident: Fictional flood',
            link: '/emergencies/$_incident',
            topic: 'INCIDENT',
            category: 'EMERGENCY',
          ),
        ],
        'meta': {'unreadCount': 7},
      });
    }
    if (path.startsWith('/notifications/')) return _json({'read': true});
    // A linked record: the society, the activity or the incident.
    if (recordStatus == 0) throw http.ClientException('offline');
    return _json({
      'error': {'message': 'Fictional refusal naming Secret Society'},
    }, recordStatus);
  });
}

/// A signed-out store that talks to [server] through the real API client.
DemoStore _liveStore(_Server server) {
  final api = IdentityApi(
    baseUrl: 'http://fictional.invalid/api/v1',
    client: server.client,
  );
  return DemoStore(
    demo: false,
    loadDelay: Duration.zero,
    authService: ApiAuthService(api),
    identityApi: api,
  );
}

Future<(DemoStore, _Server)> _signedIn(WidgetTester tester) async {
  tester.view.physicalSize = const Size(412, 1600) * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final server = _Server();
  final store = _liveStore(server);
  await tester.runAsync(() => store.signIn('fictional', 'not-a-real-password'));
  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const NotificationsScreen(),
      ),
    ),
  );
  await _settle(tester);
  return (store, server);
}

/// Lets requests over the mock connection finish, then the screen rebuild.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  test('an API notification opens only a V2 destination', () {
    final society = AppNotification.fromApi(
      _row('1', 'x', link: '/societies/$_society/work-plan'),
    );
    expect(society.destination?.kind, DestinationKind.societyWorkPlan);
    expect(society.destination?.id, _society);
    expect(society.opensItem, isTrue);
    expect(society.unsupportedLink, isFalse);

    final outside = AppNotification.fromApi(
      _row('2', 'x', link: '/membership/corrections'),
    );
    expect(outside.destination, isNull);
    expect(outside.unsupportedLink, isTrue);
    expect(outside.opensItem, isFalse);

    for (final bad in ['https://evil.example/societies/$_society', '//x']) {
      expect(
        AppNotification.fromApi(_row('3', 'x', link: bad)).destination,
        isNull,
      );
    }
    expect(AppNotification.fromApi(_row('4', 'x')).unsupportedLink, isFalse);
    expect(
      AppNotification.fromApi(_row('5', 'x', topic: 'INCIDENT')).kind,
      NotificationKind.incident,
    );
    // Marking read keeps where it opens.
    expect(society.markedRead().destination?.id, _society);
  });

  testWidgets('shows the context line, the server’s unread count and the '
      'topic filters', (tester) async {
    final (store, server) = await _signedIn(tester);
    expect(find.text('HQ request: Fictional minutes'), findsOneWidget);
    expect(find.text('Please respond by 15 Dec 2026.'), findsOneWidget);
    // The count is the server's total, not the 5 rows on this page.
    expect(store.unreadNotificationCount, 7);
    for (final label in [
      'All',
      'Grade requests',
      'Incidents',
      'Access',
      'Records',
      'Activities',
    ]) {
      expect(find.widgetWithText(ChoiceChip, label), findsOneWidget);
    }

    await _tap(tester, find.widgetWithText(ChoiceChip, 'Incidents'));
    expect(
      server.requests,
      contains('GET /notifications?pageSize=50&filter=incidents'),
    );
    expect(find.text('New incident: Fictional flood'), findsOneWidget);
    expect(find.text('HQ request: Fictional minutes'), findsNothing);
    // Still everything unread, whatever the filter.
    expect(store.unreadNotificationCount, 7);
  });

  test('a failed request for a filter the person has left does not hide the '
      'current list', () async {
    final server = _Server();
    final store = _liveStore(server);
    await store.signIn('fictional', 'not-a-real-password');
    await store.loadNotifications();
    // The "access" request is slow and then fails; "incidents" is chosen
    // meanwhile and succeeds.
    server.failFilter = 'access';
    final stale = store.setNotificationFilter('access');
    final current = store.setNotificationFilter('incidents');
    await Future.wait([stale, current]);
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(store.notificationFilter, 'incidents');
    expect(store.notificationsError, isNull);
    expect(store.notifications.map((n) => n.title), [
      'New incident: Fictional flood',
    ]);
  });

  testWidgets('lost access: marked read, a plain message, and back to the '
      'list', (tester) async {
    final (store, server) = await _signedIn(tester);
    await _tap(tester, find.text('HQ request: Fictional minutes'));

    expect(server.requests, contains('POST /notifications/n-society/read'));
    expect(store.unreadNotificationCount, 6);
    expect(server.requests, contains('GET /societies/$_society'));
    expect(find.text('You No Longer Have Access'), findsOneWidget);
    // Nothing from the refusal, such as a society's name, is shown.
    expect(find.textContaining('Secret Society'), findsNothing);
    expect(find.byType(SocietyRecordScreen), findsNothing);

    await _tap(tester, find.text('Back to Notifications'));
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(find.byKey(const ValueKey('unread-n-society')), findsNothing);
    expect(find.byKey(const ValueKey('unread-n-activity')), findsOneWidget);
  });

  testWidgets('a record that is gone says so', (tester) async {
    final (_, server) = await _signedIn(tester);
    server.recordStatus = 404;
    await _tap(tester, find.text('Activity to approve: Fictional camp'));
    expect(server.requests, contains('GET /activities/$_activity'));
    expect(find.text('No Longer Available'), findsOneWidget);
    expect(find.byType(ActivityReviewScreen), findsNothing);
    await _tap(tester, find.text('Back to Notifications'));
    expect(find.byType(NotificationsScreen), findsOneWidget);
  });

  testWidgets('offline: try again, or go back', (tester) async {
    final (_, server) = await _signedIn(tester);
    server.recordStatus = 0;
    await _tap(tester, find.text('New incident: Fictional flood'));
    expect(find.text('You’re Offline'), findsOneWidget);
    final before = server.requests.length;
    await _tap(tester, find.text('Try again'));
    expect(server.requests.length, greaterThan(before));
    expect(find.text('You’re Offline'), findsOneWidget);
    await _tap(tester, find.text('Back to Notifications'));
    expect(find.byType(NotificationsScreen), findsOneWidget);
  });

  testWidgets('a link outside the V2 matrix is marked read and opens '
      'nothing', (tester) async {
    final (store, server) = await _signedIn(tester);
    await _tap(tester, find.text('Membership correction to review'));
    expect(server.requests, contains('POST /notifications/n-membership/read'));
    expect(
      find.text('This notification has nothing to open on the phone.'),
      findsOneWidget,
    );
    expect(find.byType(NotificationOpenScreen), findsNothing);
    expect(store.unreadNotificationCount, 6);
    // Opening it again does not count it twice.
    await _tap(tester, find.text('Membership correction to review'));
    expect(store.unreadNotificationCount, 6);
  });

  testWidgets('mark all read clears the count and tells the API once', (
    tester,
  ) async {
    final (store, server) = await _signedIn(tester);
    await _tap(tester, find.text('Mark all read'));
    expect(store.unreadNotificationCount, 0);
    expect(
      server.requests.where((r) => r == 'POST /notifications/read-all'),
      hasLength(1),
    );
    expect(find.byKey(const ValueKey('unread-n-plain')), findsNothing);
  });

  group('opens the record when the reader can', () {
    Future<void> open(
      WidgetTester tester,
      UserRole role,
      NotificationDestination Function(DemoStore) destination,
    ) async {
      tester.view.physicalSize = const Size(412, 1600) * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final store = DemoStore(loadDelay: Duration.zero, clock: () => demoNow)
        ..switchDemoRole(role);
      final target = destination(store);
      await tester.pumpWidget(
        DemoScope(
          store: store,
          child: MaterialApp(
            theme: AppTheme.light(),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => NotificationOpenScreen(destination: target),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('an incident', (tester) async {
      await open(
        tester,
        UserRole.societyOfficer,
        (_) => const NotificationDestination(
          DestinationKind.incident,
          'incident-demo',
        ),
      );
      expect(find.byType(IncidentScreen), findsOneWidget);
      expect(find.byType(NotificationOpenScreen), findsNothing);
    });

    testWidgets('a society’s work plan, and Back returns to where it was '
        'opened from', (tester) async {
      await open(
        tester,
        UserRole.societyOfficer,
        (_) => const NotificationDestination(
          DestinationKind.societyWorkPlan,
          'society-pahala-kosgama',
        ),
      );
      final screen = tester.widget<SocietyRecordScreen>(
        find.byType(SocietyRecordScreen),
      );
      expect(screen.initialTab, RecordTab.workPlan);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('open'), findsOneWidget);
    });

    testWidgets('a record the demo does not have is "no longer available"', (
      tester,
    ) async {
      await open(
        tester,
        UserRole.societyOfficer,
        (_) => const NotificationDestination(
          DestinationKind.society,
          'society-that-is-gone',
        ),
      );
      expect(find.byType(SocietyRecordScreen), findsNothing);
      expect(find.text('Back to Notifications'), findsOneWidget);
    });
  });

  test('a new activity carries one id; a change to one does not', () {
    const input = ActivityInput(
      year: 2027,
      month: 4,
      clientMutationId: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      catalogueRef: '10.1',
      name: '',
      description: '',
      allocatedCost: 0,
    );
    expect(
      input.toJson()['clientMutationId'],
      'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    );
    expect(
      const ActivityInput(
        year: 2027,
        month: 4,
        catalogueRef: '10.1',
        name: '',
        description: '',
        allocatedCost: 0,
      ).toJson(),
      isNot(contains('clientMutationId')),
    );
  });
}
