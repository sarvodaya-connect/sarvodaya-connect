import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/l10n.dart';
import '../theme/app_theme.dart';
import 'national_models.dart';

/// OpenFreeMap settings shared with the web dashboard (`map-settings.ts`).
/// Uses OpenFreeMap's public Positron vector style and OpenStreetMap data
/// directly with MapLibre — no Mapbox token or API key is required.
class HqOpenFreeMapConfig {
  const HqOpenFreeMapConfig._();

  /// OpenFreeMap's light Positron style keeps society grade pins readable.
  static const styleUrl = 'https://tiles.openfreemap.org/styles/positron';

  /// Sri Lanka with a small margin; initial camera fits these bounds.
  static final sriLankaBounds = LatLngBounds(
    southwest: const LatLng(5.6, 79.2),
    northeast: const LatLng(10.1, 82.3),
  );

  /// Wider pan bounds matching the dashboard so panning near the coast stays smooth.
  static final panBounds = LatLngBounds(
    southwest: const LatLng(4.0, 76.0),
    northeast: const LatLng(11.7, 85.5),
  );

  /// Fallback camera centre before the first bounds fit completes.
  static const initialCenter = LatLng(7.85, 80.75);
  static const initialZoom = 6.5;
  static const minZoom = 5.0;
  static const maxZoom = 16.0;

  static final openFreeMapUri = Uri.parse('https://openfreemap.org');
  static final openMapTilesUri = Uri.parse('https://www.openmaptiles.org/');
  static final openStreetMapUri = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  /// Sri Lanka sample vector tile coordinates (z=6 covers the island) used to
  /// verify the OpenFreeMap tile server itself answers before mounting the map.
  static const sampleTileZ = 6;
  static const sampleTileX = 46;
  static const sampleTileY = 30;

  /// Expands a `{z}/{x}/{y}` vector tile URL template to the Sri Lanka sample
  /// tile URL, or returns `null` if [template] is not a valid HTTP(S) URI.
  static Uri? sampleTileUri(String template) {
    final expanded = template
        .replaceAll('{z}', '$sampleTileZ')
        .replaceAll('{x}', '$sampleTileX')
        .replaceAll('{y}', '$sampleTileY');
    final uri = Uri.tryParse(expanded);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
      return null;
    }
    return uri;
  }

  /// Verifies that OpenFreeMap's Positron style, its vector TileJSON source,
  /// and a live Sri Lanka vector tile are reachable without any Mapbox token.
  /// Returns `false` if offline, blocked, timed out, or returning invalid data.
  static Future<bool> checkBasemap({
    http.Client? client,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final httpClient = client ?? http.Client();
    final ownsClient = client == null;
    try {
      final styleResponse = await httpClient
          .get(Uri.parse(styleUrl))
          .timeout(timeout);
      if (styleResponse.statusCode != 200) return false;
      final styleJson = jsonDecode(styleResponse.body);
      if (styleJson is! Map<String, dynamic>) return false;
      final sources = styleJson['sources'];
      if (sources is! Map<String, dynamic> || sources.isEmpty) return false;

      for (final source in sources.values) {
        if (source is Map<String, dynamic> &&
            source['type'] == 'vector' &&
            source['url'] is String) {
          final tileResponse = await httpClient
              .get(Uri.parse(source['url'] as String))
              .timeout(timeout);
          if (tileResponse.statusCode != 200) return false;
          final tileJson = jsonDecode(tileResponse.body);
          if (tileJson is! Map<String, dynamic>) return false;
          final tiles = tileJson['tiles'];
          if (tiles is! List || tiles.isEmpty) return false;
          final firstTemplate = tiles.first;
          if (firstTemplate is! String) return false;
          final tileUri = sampleTileUri(firstTemplate);
          if (tileUri == null) return false;
          final sampleResponse = await httpClient.get(tileUri).timeout(timeout);
          if (sampleResponse.statusCode != 200 &&
              sampleResponse.statusCode != 204) {
            return false;
          }
        }
      }
      return true;
    } catch (_) {
      return false;
    } finally {
      if (ownsClient) httpClient.close();
    }
  }
}

/// Mobile HQ map grade palette (matches the legend chips on SocietyMapScreen).
const hqMapGradeColours = <String, Color>{
  'A': Color(0xFF3F7D4F),
  'B': Color(0xFFE1B84A),
  'C': Color(0xFFDE7C3A),
  'UNGRADED': Color(0xFF7C8A99),
  'NOT_ACTIVE': Color(0xFFA3A8A2),
};

const _gradeColorHex = <String, String>{
  'A': '#3F7D4F',
  'B': '#E1B84A',
  'C': '#DE7C3A',
  'UNGRADED': '#7C8A99',
  'NOT_ACTIVE': '#A3A8A2',
};

/// Returns the hex color string for [societyClass], defaulting to Not Active.
String hqMapGradeColorHex(String societyClass) =>
    _gradeColorHex[societyClass] ?? '#A3A8A2';

/// MapLibre style match expression colouring each pin by its society grade.
List<Object> hqMapGradeColorExpression() => const [
  'match',
  ['get', 'grade'],
  'A',
  '#3F7D4F',
  'B',
  '#E1B84A',
  'C',
  '#DE7C3A',
  'UNGRADED',
  '#7C8A99',
  'NOT_ACTIVE',
  '#A3A8A2',
  '#A3A8A2',
];

/// Builds a GeoJSON FeatureCollection containing only societies with valid
/// saved coordinates, in GeoJSON `[longitude, latitude]` order.
Map<String, dynamic> buildSocietyPinsGeoJson(Iterable<MapPoint> points) {
  return <String, dynamic>{
    'type': 'FeatureCollection',
    'features': <Map<String, dynamic>>[
      for (final point in points)
        if (point.hasValidCoordinates)
          <String, dynamic>{
            'type': 'Feature',
            'id': point.id,
            'geometry': <String, dynamic>{
              'type': 'Point',
              'coordinates': <double>[point.lng, point.lat],
            },
            'properties': <String, dynamic>{
              'id': point.id,
              'name': point.name,
              'grade': point.societyClass,
            },
          },
    ],
  };
}

/// Resolves the nearest [MapPoint] among MapLibre rendered [features] to a tap
/// at [tapCoordinates]. Returns `null` if no queried feature matches a point.
MapPoint? pickNearestSocietyFromFeatures(
  Iterable<dynamic> features,
  Map<String, MapPoint> pointsById,
  LatLng tapCoordinates,
) {
  MapPoint? nearest;
  var bestDistance = double.infinity;
  for (final raw in features) {
    if (raw is! Map) continue;
    final properties = raw['properties'];
    final id =
        (properties is Map ? properties['id'] : null)?.toString() ??
        raw['id']?.toString();
    if (id == null) continue;
    final point = pointsById[id];
    if (point == null) continue;
    final dLat = point.lat - tapCoordinates.latitude;
    final dLng = point.lng - tapCoordinates.longitude;
    final distance = dLat * dLat + dLng * dLng;
    if (distance < bestDistance) {
      bestDistance = distance;
      nearest = point;
    }
  }
  return nearest;
}

/// Configuration handed to the MapLibre surface widget (or a test fake).
class HqMapSurfaceConfig {
  const HqMapSurfaceConfig({
    required this.styleUrl,
    required this.initialBounds,
    required this.panBounds,
    required this.minZoom,
    required this.maxZoom,
    required this.points,
    required this.selectedId,
    required this.onSelectPoint,
    required this.onStyleLoaded,
    required this.onLoadError,
  });

  final String styleUrl;
  final LatLngBounds initialBounds;
  final LatLngBounds panBounds;
  final double minZoom;
  final double maxZoom;
  final List<MapPoint> points;
  final String? selectedId;
  final ValueChanged<MapPoint?> onSelectPoint;
  final VoidCallback onStyleLoaded;
  final VoidCallback onLoadError;
}

typedef HqMapSurfaceBuilder = Widget Function(
  BuildContext context,
  HqMapSurfaceConfig config,
);

enum _HqMapPhase { loading, ready, error }

/// Interactive MapLibre street map for the mobile HQ Map screen.
///
/// Renders OpenFreeMap's Positron style centered on Sri Lanka without a Mapbox
/// token, plots only societies with valid saved coordinates, keeps attribution
/// visible, and handles initial style/tile failures with a Retry action as well
/// as the no-saved-coordinates empty state.
///
/// Note: `maplibre_gl` 0.28.1 does not expose a native runtime tile-error
/// callback after `onStyleLoadedCallback` fires, so post-load tile failures are
/// not surfaced to the error screen (matching the web dashboard's `use-map.ts`,
/// which only enters the error state before initial load).
class HqSocietyMap extends StatefulWidget {
  const HqSocietyMap({
    super.key,
    required this.points,
    required this.selectedId,
    required this.onSelectPoint,
    this.basemapCheck,
    this.surfaceBuilder,
    this.styleLoadTimeout = const Duration(seconds: 15),
  });

  final List<MapPoint> points;
  final String? selectedId;
  final ValueChanged<MapPoint?> onSelectPoint;

  /// Tests inject a deterministic reachability check instead of live HTTP.
  @visibleForTesting
  final Future<bool> Function()? basemapCheck;

  /// Tests swap the native MapLibre platform view for an inspectable fake.
  @visibleForTesting
  final HqMapSurfaceBuilder? surfaceBuilder;

  /// Maximum time to wait for MapLibre's style-loaded callback before failing.
  @visibleForTesting
  final Duration styleLoadTimeout;

  @override
  State<HqSocietyMap> createState() => _HqSocietyMapState();
}

class _HqSocietyMapState extends State<HqSocietyMap> {
  _HqMapPhase _phase = _HqMapPhase.loading;
  bool _probePassed = false;
  int _attempt = 0;
  Timer? _watchdog;

  List<MapPoint> get _validPoints => [
    for (final point in widget.points)
      if (point.hasValidCoordinates) point,
  ];

  @override
  void initState() {
    super.initState();
    _startLoad();
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    super.dispose();
  }

  Future<void> _startLoad() async {
    _watchdog?.cancel();
    final attempt = ++_attempt;
    if (mounted) {
      setState(() {
        _phase = _HqMapPhase.loading;
        _probePassed = false;
      });
    }

    final check = widget.basemapCheck ?? HqOpenFreeMapConfig.checkBasemap;
    bool reachable;
    try {
      reachable = await check();
    } catch (_) {
      reachable = false;
    }

    if (!mounted || attempt != _attempt) return;
    if (!reachable) {
      setState(() {
        _phase = _HqMapPhase.error;
        _probePassed = false;
      });
      return;
    }

    setState(() {
      _probePassed = true;
    });

    _watchdog = Timer(widget.styleLoadTimeout, () {
      if (!mounted || attempt != _attempt || _phase == _HqMapPhase.ready) {
        return;
      }
      setState(() {
        _phase = _HqMapPhase.error;
        _probePassed = false;
      });
    });
  }

  void _onStyleLoaded(int attempt) {
    if (!mounted ||
        attempt != _attempt ||
        !_probePassed ||
        _phase != _HqMapPhase.loading) {
      return;
    }
    _watchdog?.cancel();
    setState(() => _phase = _HqMapPhase.ready);
  }

  void _onLoadError(int attempt) {
    if (!mounted || attempt != _attempt) return;
    _watchdog?.cancel();
    if (_phase != _HqMapPhase.error) {
      setState(() {
        _phase = _HqMapPhase.error;
        _probePassed = false;
      });
    }
  }

  void _retry() {
    widget.onSelectPoint(null);
    _startLoad();
  }

  void _showAttributionDialog(BuildContext context) {
    final l = context.l10n;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l.nationalMapAttributionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.nationalMapAttributionBody),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton(
                  onPressed: () => launchUrl(
                    HqOpenFreeMapConfig.openFreeMapUri,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('OpenFreeMap'),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    HqOpenFreeMapConfig.openMapTilesUri,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('OpenMapTiles'),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    HqOpenFreeMapConfig.openStreetMapUri,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('OpenStreetMap'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(l.commonClose),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final validPoints = _validPoints;
    final attempt = _attempt;

    final config = HqMapSurfaceConfig(
      styleUrl: HqOpenFreeMapConfig.styleUrl,
      initialBounds: HqOpenFreeMapConfig.sriLankaBounds,
      panBounds: HqOpenFreeMapConfig.panBounds,
      minZoom: HqOpenFreeMapConfig.minZoom,
      maxZoom: HqOpenFreeMapConfig.maxZoom,
      points: validPoints,
      selectedId: widget.selectedId,
      onSelectPoint: widget.onSelectPoint,
      onStyleLoaded: () => _onStyleLoaded(attempt),
      onLoadError: () => _onLoadError(attempt),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Semantics(
        label: l.nationalMapSemantics(validPoints.length),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xFFE9EEF1),
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_probePassed)
                  KeyedSubtree(
                    key: ValueKey('hq-map-surface-$attempt'),
                    child:
                        widget.surfaceBuilder?.call(context, config) ??
                        _MapLibreHqSurface(config: config),
                  ),
                if (_phase == _HqMapPhase.loading)
                  ColoredBox(
                    color: const Color(0xFFE9EEF1),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          l.nationalMapLoading,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_phase == _HqMapPhase.error)
                  ColoredBox(
                    color: const Color(0xFFEEF1EE),
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.map_outlined,
                              size: 36,
                              color: AppColors.muted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l.nationalMapErrorTitle,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              l.nationalMapErrorBody,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.muted,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 14),
                            FilledButton.icon(
                              key: const ValueKey('hq.map.retry'),
                              onPressed: _retry,
                              icon: const Icon(Icons.refresh, size: 18),
                              label: Text(l.nationalMapRetry),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (_phase == _HqMapPhase.ready && validPoints.isEmpty)
                  Align(
                    alignment: Alignment.topCenter,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 40),
                      child: Material(
                        color: AppColors.surface.withValues(alpha: 0.94),
                        elevation: 2,
                        borderRadius: BorderRadius.circular(12),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_off_outlined,
                                size: 20,
                                color: AppColors.muted,
                              ),
                              const SizedBox(width: 10),
                              Flexible(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l.nationalMapNoPinsTitle,
                                      style: const TextStyle(
                                        color: AppColors.ink,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      l.nationalMapNoPinsBody,
                                      style: const TextStyle(
                                        color: AppColors.muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_phase != _HqMapPhase.error)
                  Align(
                    alignment: Alignment.bottomRight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Material(
                        color: AppColors.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(6),
                        child: InkWell(
                          key: const ValueKey('hq.map.attribution'),
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => _showAttributionDialog(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            child: Text(
                              l.nationalMapAttribution,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapLibreHqSurface extends StatefulWidget {
  const _MapLibreHqSurface({required this.config});

  final HqMapSurfaceConfig config;

  @override
  State<_MapLibreHqSurface> createState() => _MapLibreHqSurfaceState();
}

class _MapLibreHqSurfaceState extends State<_MapLibreHqSurface> {
  static const _sourceId = 'hq-societies-source';
  static const _pinsLayerId = 'hq-societies-pins';
  static const _selectedLayerId = 'hq-societies-selected';

  MapLibreMapController? _controller;
  bool _styleReady = false;
  late Map<String, MapPoint> _pointsById;

  @override
  void initState() {
    super.initState();
    _pointsById = _indexPoints(widget.config.points);
  }

  Map<String, MapPoint> _indexPoints(List<MapPoint> points) => {
    for (final point in points) point.id: point,
  };

  List<Object> _selectedFilter(String? selectedId) => [
    '==',
    ['get', 'id'],
    selectedId ?? '',
  ];

  bool _samePoints(List<MapPoint> a, List<MapPoint> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].lat != b[i].lat ||
          a[i].lng != b[i].lng ||
          a[i].societyClass != b[i].societyClass) {
        return false;
      }
    }
    return true;
  }

  @override
  void didUpdateWidget(covariant _MapLibreHqSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    _pointsById = _indexPoints(widget.config.points);
    final controller = _controller;
    if (!_styleReady || controller == null) return;
    if (!_samePoints(oldWidget.config.points, widget.config.points)) {
      unawaited(
        controller
            .setGeoJsonSource(
              _sourceId,
              buildSocietyPinsGeoJson(widget.config.points),
            )
            .catchError((_) {}),
      );
    }
    if (oldWidget.config.selectedId != widget.config.selectedId) {
      unawaited(
        controller
            .setLayerFilter(
              _selectedLayerId,
              _selectedFilter(widget.config.selectedId),
            )
            .catchError((_) {}),
      );
    }
  }

  @override
  void dispose() {
    _controller?.onFeatureTapped.remove(_onFeatureTapped);
    super.dispose();
  }

  void _onMapCreated(MapLibreMapController controller) {
    _controller = controller;
    controller.onFeatureTapped.add(_onFeatureTapped);
  }

  void _onFeatureTapped(
    math.Point<double> point,
    LatLng coordinates,
    String id,
    String layerId,
    Annotation? annotation,
  ) {
    if (layerId != _pinsLayerId) return;
    final society = _pointsById[id];
    if (society != null) {
      widget.config.onSelectPoint(society);
    }
  }

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (!mounted || controller == null) return;
    try {
      await controller.addGeoJsonSource(
        _sourceId,
        buildSocietyPinsGeoJson(widget.config.points),
        promoteId: 'id',
      );
      await controller.addCircleLayer(
        _sourceId,
        _pinsLayerId,
        CircleLayerProperties(
          circleRadius: 6.5,
          circleColor: hqMapGradeColorExpression(),
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 1.5,
        ),
        enableInteraction: true,
      );
      await controller.addCircleLayer(
        _sourceId,
        _selectedLayerId,
        CircleLayerProperties(
          circleRadius: 10.0,
          circleColor: hqMapGradeColorExpression(),
          circleStrokeColor: '#1E2A22',
          circleStrokeWidth: 2.5,
        ),
        filter: _selectedFilter(widget.config.selectedId),
        enableInteraction: false,
      );
      try {
        await controller.moveCamera(
          CameraUpdate.newLatLngBounds(
            widget.config.initialBounds,
            left: 16,
            top: 16,
            right: 16,
            bottom: 16,
          ),
        );
      } catch (_) {
        // Keep the initial Sri Lanka centre/zoom if bounds fit is unavailable.
      }
      if (!mounted) return;
      _styleReady = true;
      widget.config.onStyleLoaded();
    } catch (_) {
      if (!mounted) return;
      widget.config.onLoadError();
    }
  }

  Future<void> _onMapClick(math.Point<double> point, LatLng coordinates) async {
    final controller = _controller;
    if (!_styleReady || controller == null) return;
    try {
      final features = await controller.queryRenderedFeaturesInRect(
        Rect.fromCircle(center: Offset(point.x, point.y), radius: 22),
        const [_pinsLayerId],
        null,
      );
      if (!mounted) return;
      final nearest = pickNearestSocietyFromFeatures(
        features,
        _pointsById,
        coordinates,
      );
      widget.config.onSelectPoint(nearest);
    } catch (_) {
      // Ignore transient query failures while the map is transitioning.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
      styleString: widget.config.styleUrl,
      initialCameraPosition: const CameraPosition(
        target: HqOpenFreeMapConfig.initialCenter,
        zoom: HqOpenFreeMapConfig.initialZoom,
      ),
      cameraTargetBounds: CameraTargetBounds(widget.config.panBounds),
      minMaxZoomPreference: MinMaxZoomPreference(
        widget.config.minZoom,
        widget.config.maxZoom,
      ),
      scrollGesturesEnabled: true,
      zoomGesturesEnabled: true,
      doubleClickZoomEnabled: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      compassEnabled: false,
      myLocationEnabled: false,
      logoEnabled: false,
      attributionEnabled: false,
      onMapCreated: _onMapCreated,
      onStyleLoadedCallback: _onStyleLoaded,
      onMapClick: _onMapClick,
    );
  }
}
