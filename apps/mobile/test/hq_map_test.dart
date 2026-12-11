import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sarvodaya_connect_mobile/src/diag/maplibre_stub.dart';
import 'package:sarvodaya_connect_mobile/src/l10n/l10n.dart';
import 'package:sarvodaya_connect_mobile/src/models/user.dart';
import 'package:sarvodaya_connect_mobile/src/national/demo_national_api.dart';
import 'package:sarvodaya_connect_mobile/src/national/hq_society_map.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_models.dart';
import 'package:sarvodaya_connect_mobile/src/national/national_screens.dart';
import 'package:sarvodaya_connect_mobile/src/state/demo_store.dart';
import 'package:sarvodaya_connect_mobile/src/theme/app_theme.dart';

class _StubNationalApi extends DemoNationalApi {
  _StubNationalApi({required this.mapData, required super.user})
    : super(delay: Duration.zero);

  final SocietyMapData mapData;
  final List<String> fetchedSocietyIds = <String>[];

  @override
  Future<SocietyMapData> fetchMap() async => mapData;

  @override
  Future<SocietyAtAGlance> fetchSociety(String id) {
    fetchedSocietyIds.add(id);
    return super.fetchSociety(id);
  }
}

class _FakeMapSurface extends StatefulWidget {
  const _FakeMapSurface({
    required this.config,
    required this.onConfig,
    this.autoLoad = true,
  });

  final HqMapSurfaceConfig config;
  final ValueChanged<HqMapSurfaceConfig> onConfig;
  final bool autoLoad;

  @override
  State<_FakeMapSurface> createState() => _FakeMapSurfaceState();
}

class _FakeMapSurfaceState extends State<_FakeMapSurface> {
  @override
  void initState() {
    super.initState();
    widget.onConfig(widget.config);
    if (widget.autoLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.config.onStyleLoaded();
      });
    }
  }

  @override
  void didUpdateWidget(covariant _FakeMapSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    widget.onConfig(widget.config);
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const ValueKey('fake.maplibre.surface'),
      color: const Color(0xFFDCE7EC),
      child: Center(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final point in widget.config.points)
              InkWell(
                key: ValueKey('pin.${point.id}'),
                onTap: () => widget.config.onSelectPoint(point),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: hqMapGradeColours[point.societyClass],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${point.id}:${point.lat},${point.lng}',
                    style: const TextStyle(fontSize: 10, color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Future<DemoStore> _pumpMap(
  WidgetTester tester, {
  required SocietyMapData mapData,
  _StubNationalApi? api,
  Future<bool> Function()? basemapCheck,
  HqMapSurfaceBuilder? surfaceBuilder,
  Duration styleLoadTimeout = const Duration(seconds: 15),
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  late DemoStore store;
  final nationalApi =
      api ?? _StubNationalApi(mapData: mapData, user: () => store.user);
  store = DemoStore(
    demo: true,
    loadDelay: Duration.zero,
    nationalApi: nationalApi,
  )..switchDemoRole(UserRole.hqAdmin);

  await tester.pumpWidget(
    DemoScope(
      store: store,
      child: MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SocietyMapScreen(
          key: UniqueKey(),
          basemapCheck: basemapCheck,
          mapSurfaceBuilder: surfaceBuilder,
          styleLoadTimeout: styleLoadTimeout,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return store;
}

void main() {
  group('OpenFreeMap configuration and probe', () {
    test('uses dashboard Positron style without any Mapbox token', () {
      expect(
        HqOpenFreeMapConfig.styleUrl,
        'https://tiles.openfreemap.org/styles/positron',
      );
      expect(
        HqOpenFreeMapConfig.styleUrl.toLowerCase(),
        isNot(contains('mapbox')),
      );
      expect(HqOpenFreeMapConfig.styleUrl, isNot(contains('access_token')));
      expect(
        HqOpenFreeMapConfig.sriLankaBounds.southwest,
        const LatLng(5.6, 79.2),
      );
      expect(
        HqOpenFreeMapConfig.sriLankaBounds.northeast,
        const LatLng(10.1, 82.3),
      );
      expect(HqOpenFreeMapConfig.panBounds.southwest, const LatLng(4.0, 76.0));
      expect(HqOpenFreeMapConfig.panBounds.northeast, const LatLng(11.7, 85.5));
    });

    test('checkBasemap succeeds for Positron style, TileJSON, and Sri Lanka vector tile with no token', () async {
      final seenRequests = <http.Request>[];
      final client = MockClient((request) async {
        seenRequests.add(request);
        if (request.url.toString() == HqOpenFreeMapConfig.styleUrl) {
          return http.Response(
            jsonEncode({
              'version': 8,
              'sources': {
                'openmaptiles': {
                  'type': 'vector',
                  'url': 'https://tiles.openfreemap.org/planet',
                },
              },
            }),
            200,
          );
        }
        if (request.url.toString() == 'https://tiles.openfreemap.org/planet') {
          return http.Response(
            jsonEncode({
              'tiles': [
                'https://tiles.openfreemap.org/planet/latest/{z}/{x}/{y}.pbf',
              ],
            }),
            200,
          );
        }
        if (request.url.toString() ==
            'https://tiles.openfreemap.org/planet/latest/6/46/30.pbf') {
          return http.Response.bytes(const [1, 2, 3], 200);
        }
        return http.Response('not found', 404);
      });

      final ok = await HqOpenFreeMapConfig.checkBasemap(client: client);
      expect(ok, isTrue);
      expect(seenRequests.length, 3);
      for (final req in seenRequests) {
        expect(req.headers.containsKey('Authorization'), isFalse);
        expect(req.url.queryParameters.containsKey('access_token'), isFalse);
      }
    });

    test('checkBasemap returns false when style, TileJSON, or sample vector tile fails', () async {
      final styleDown = MockClient((_) async => http.Response('error', 503));
      expect(
        await HqOpenFreeMapConfig.checkBasemap(client: styleDown),
        isFalse,
      );

      final tileJsonDown = MockClient((request) async {
        if (request.url.toString() == HqOpenFreeMapConfig.styleUrl) {
          return http.Response(
            jsonEncode({
              'version': 8,
              'sources': {
                'openmaptiles': {
                  'type': 'vector',
                  'url': 'https://tiles.openfreemap.org/planet',
                },
              },
            }),
            200,
          );
        }
        return http.Response('tilejson error', 500);
      });
      expect(
        await HqOpenFreeMapConfig.checkBasemap(client: tileJsonDown),
        isFalse,
      );

      final vectorTileDown = MockClient((request) async {
        if (request.url.toString() == HqOpenFreeMapConfig.styleUrl) {
          return http.Response(
            jsonEncode({
              'version': 8,
              'sources': {
                'openmaptiles': {
                  'type': 'vector',
                  'url': 'https://tiles.openfreemap.org/planet',
                },
              },
            }),
            200,
          );
        }
        if (request.url.toString() == 'https://tiles.openfreemap.org/planet') {
          return http.Response(
            jsonEncode({
              'tiles': [
                'https://tiles.openfreemap.org/planet/latest/{z}/{x}/{y}.pbf',
              ],
            }),
            200,
          );
        }
        return http.Response('tile server unavailable', 503);
      });
      expect(
        await HqOpenFreeMapConfig.checkBasemap(client: vectorTileDown),
        isFalse,
      );
    });
  });

  group('Coordinate validation and GeoJSON pins', () {
    test('SocietyMapData.fromJson filters missing and out-of-range points', () {
      final data = SocietyMapData.fromJson({
        'counts': {'A': 5, 'B': 10, 'C': 15, 'notActive': 20},
        'points': [
          {
            'id': 'soc-1',
            'name': 'Pahala Kosgama SSS',
            'class': 'B',
            'latitude': 7.55,
            'longitude': 80.25,
          },
          {
            'id': 'soc-null',
            'name': 'Missing Coords SSS',
            'class': 'A',
            'latitude': null,
            'longitude': null,
          },
          {
            'id': 'soc-invalid',
            'name': 'Invalid Coords SSS',
            'class': 'C',
            'latitude': 120.0,
            'longitude': 80.0,
          },
        ],
      });

      expect(data.counts.a, 5);
      expect(data.counts.b, 10);
      expect(data.counts.c, 15);
      expect(data.notActive, 20);
      expect(data.points.map((p) => p.id), ['soc-1']);
    });

    test('buildSocietyPinsGeoJson emits [lng, lat] for valid points only', () {
      final geoJson = buildSocietyPinsGeoJson(const [
        MapPoint('soc-1', 'Pahala Kosgama SSS', 'B', 7.55, 80.25),
        MapPoint('soc-nan', 'NaN SSS', 'A', double.nan, 80.1),
        MapPoint('soc-oob', 'Out of Bounds SSS', 'C', 7.1, 200.0),
      ]);
      final features = geoJson['features'] as List<Map<String, dynamic>>;
      expect(features, hasLength(1));
      expect(features.first['id'], 'soc-1');
      expect(
        (features.first['geometry'] as Map<String, dynamic>)['coordinates'],
        [80.25, 7.55],
      );
      expect(
        (features.first['properties'] as Map<String, dynamic>)['grade'],
        'B',
      );
    });

    test('pickNearestSocietyFromFeatures chooses the closest society', () {
      const a = MapPoint('a', 'Alpha', 'A', 7.50, 80.20);
      const b = MapPoint('b', 'Beta', 'B', 7.55, 80.25);
      final nearest = pickNearestSocietyFromFeatures(
        [
          {
            'id': 'a',
            'properties': {'id': 'a'},
          },
          {
            'id': 'b',
            'properties': {'id': 'b'},
          },
        ],
        {'a': a, 'b': b},
        const LatLng(7.549, 80.249),
      );
      expect(nearest?.id, 'b');
    });
  });

  group('SocietyMapScreen', () {
    testWidgets(
      'loads Positron basemap with valid pins, attribution, and opens tapped society',
      (tester) async {
        HqMapSurfaceConfig? capturedConfig;
        const mapData = SocietyMapData(GradeCounts(a: 14, b: 22, c: 38), 120, [
          MapPoint(
            'society-pahala-kosgama',
            'Pahala Kosgama SSS',
            'B',
            7.55,
            80.25,
          ),
          MapPoint('sample-1', 'Sample society 1', 'A', 6.92, 79.86),
          MapPoint('bad-1', 'Bad Coords SSS', 'C', 99.0, 80.0),
        ]);
        late DemoStore store;
        final api = _StubNationalApi(mapData: mapData, user: () => store.user);

        store = await _pumpMap(
          tester,
          mapData: mapData,
          api: api,
          basemapCheck: () async => true,
          surfaceBuilder: (context, config) => _FakeMapSurface(
            config: config,
            onConfig: (value) => capturedConfig = value,
          ),
        );

        // Grade legend counts are preserved.
        expect(find.text('A 14'), findsOneWidget);
        expect(find.text('B 22'), findsOneWidget);
        expect(find.text('C 38'), findsOneWidget);
        expect(find.text('Not Active 120'), findsOneWidget);

        // Positron basemap config and Sri Lanka bounds without any token.
        expect(capturedConfig, isNotNull);
        expect(
          capturedConfig!.styleUrl,
          'https://tiles.openfreemap.org/styles/positron',
        );
        expect(capturedConfig!.points.map((p) => p.id), [
          'society-pahala-kosgama',
          'sample-1',
        ]);
        expect(find.byKey(const ValueKey('pin.bad-1')), findsNothing);
        expect(find.text('society-pahala-kosgama:7.55,80.25'), findsOneWidget);

        // Attribution is shown and opens attribution dialog when tapped.
        expect(
          find.text('OpenFreeMap © OpenMapTiles · Data from OpenStreetMap'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('hq.map.attribution')));
        await tester.pumpAndSettle();
        expect(find.text('Map Attribution'), findsOneWidget);
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Tapping a sample pin shows its summary without navigation.
        await tester.tap(find.byKey(const ValueKey('pin.sample-1')));
        await tester.pumpAndSettle();
        expect(find.text('Sample society 1'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right), findsNothing);

        // Tapping a real society pin shows its summary and opens its record.
        await tester.tap(
          find.byKey(const ValueKey('pin.society-pahala-kosgama')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pahala Kosgama SSS'), findsOneWidget);
        expect(find.byIcon(Icons.chevron_right), findsOneWidget);

        await tester.tap(find.text('Pahala Kosgama SSS'));
        await tester.pumpAndSettle();
        expect(find.byType(SocietySummaryScreen), findsOneWidget);
        expect(api.fetchedSocietyIds, ['society-pahala-kosgama']);
        expect(find.textContaining('S-104233'), findsOneWidget);
      },
    );

    testWidgets(
      'keeps grade counts visible when preflight style/tile probe fails and recovers on Retry',
      (tester) async {
        var attempts = 0;
        const mapData = SocietyMapData(
          GradeCounts(a: 144, b: 172, c: 760),
          4264,
          [
            MapPoint(
              'society-pahala-kosgama',
              'Pahala Kosgama SSS',
              'B',
              7.55,
              80.25,
            ),
          ],
        );

        await _pumpMap(
          tester,
          mapData: mapData,
          basemapCheck: () async {
            attempts += 1;
            return attempts >= 2;
          },
          surfaceBuilder: (context, config) =>
              _FakeMapSurface(config: config, onConfig: (_) {}),
        );

        // First attempt failed: counts stay visible, clear error + Retry shown.
        expect(find.text('A 144'), findsOneWidget);
        expect(find.text('B 172'), findsOneWidget);
        expect(find.text('C 760'), findsOneWidget);
        expect(find.text('Not Active 4,264'), findsOneWidget);
        expect(find.text('The Map Could Not Load'), findsOneWidget);
        expect(
          find.text(
            'Check your connection and try again. The grade counts above are still shown.',
          ),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('hq.map.retry')), findsOneWidget);
        expect(
          find.byKey(const ValueKey('fake.maplibre.surface')),
          findsNothing,
        );

        // Retry succeeds and loads the map surface with pins.
        await tester.tap(find.byKey(const ValueKey('hq.map.retry')));
        await tester.pumpAndSettle();
        expect(attempts, 2);
        expect(find.text('The Map Could Not Load'), findsNothing);
        expect(
          find.byKey(const ValueKey('fake.maplibre.surface')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('pin.society-pahala-kosgama')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'shows error with Retry if native MapLibre style load times out and ignores stale completion',
      (tester) async {
        HqMapSurfaceConfig? capturedConfig;
        const mapData = SocietyMapData(GradeCounts(a: 3, b: 4, c: 5), 10, [
          MapPoint('soc-1', 'Test SSS', 'A', 7.2, 80.6),
        ]);

        await _pumpMap(
          tester,
          mapData: mapData,
          basemapCheck: () async => true,
          styleLoadTimeout: const Duration(milliseconds: 200),
          surfaceBuilder: (context, config) => _FakeMapSurface(
            config: config,
            onConfig: (value) => capturedConfig = value,
            autoLoad: false,
          ),
        );

        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();

        expect(find.text('A 3'), findsOneWidget);
        expect(find.text('Not Active 10'), findsOneWidget);
        expect(find.text('The Map Could Not Load'), findsOneWidget);
        expect(find.byKey(const ValueKey('hq.map.retry')), findsOneWidget);

        // A stale onStyleLoaded callback arriving after timeout must not clear
        // the retryable error state while the surface is unmounted.
        capturedConfig!.onStyleLoaded();
        await tester.pumpAndSettle();

        expect(find.text('The Map Could Not Load'), findsOneWidget);
        expect(find.byKey(const ValueKey('hq.map.retry')), findsOneWidget);
      },
    );

    testWidgets(
      'explains why there are no pins when map loads without saved coordinates',
      (tester) async {
        const mapData = SocietyMapData(GradeCounts(a: 12, b: 8, c: 25), 40, [
          // Invalid coordinate should be filtered out, leaving zero pins.
          MapPoint('soc-bad', 'Unlocated SSS', 'A', double.nan, 80.0),
        ]);

        await _pumpMap(
          tester,
          mapData: mapData,
          basemapCheck: () async => true,
          surfaceBuilder: (context, config) =>
              _FakeMapSurface(config: config, onConfig: (_) {}),
        );

        expect(find.text('A 12'), findsOneWidget);
        expect(find.text('B 8'), findsOneWidget);
        expect(find.text('C 25'), findsOneWidget);
        expect(find.text('Not Active 40'), findsOneWidget);
        expect(
          find.byKey(const ValueKey('fake.maplibre.surface')),
          findsOneWidget,
        );
        expect(find.text('No Society Pins to Show'), findsOneWidget);
        expect(
          find.text('None of the societies have saved map coordinates yet.'),
          findsOneWidget,
        );
        expect(
          find.text('OpenFreeMap © OpenMapTiles · Data from OpenStreetMap'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'error and empty states lay out without overflow on a small phone with large text',
      (tester) async {
        const emptyData = SocietyMapData(GradeCounts(a: 1, b: 2, c: 3), 4, []);

        await _pumpMap(
          tester,
          mapData: emptyData,
          basemapCheck: () async => false,
          size: const Size(320, 568),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('The Map Could Not Load'), findsOneWidget);

        await _pumpMap(
          tester,
          mapData: emptyData,
          basemapCheck: () async => true,
          surfaceBuilder: (context, config) =>
              _FakeMapSurface(config: config, onConfig: (_) {}),
          size: const Size(320, 568),
          textScale: 2.0,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('No Society Pins to Show'), findsOneWidget);
      },
    );
  });
}
