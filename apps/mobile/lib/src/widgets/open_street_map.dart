import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../l10n/l10n.dart';
import '../models/society.dart';
import '../national/hq_society_map.dart' show HqOpenFreeMapConfig;
import '../theme/app_theme.dart';

/// One society's location on OpenFreeMap's street map, the source the HQ map
/// already uses: no token or API key. Used when no Mapbox token is set, so a
/// store build always shows the society's real area (App Review 2.1.0). Read
/// only, or with [onPick], tap to set the pin. Only the map position is sent
/// to OpenFreeMap. When the map cannot be reached, a plain notice says so;
/// the drawn demonstration map is never shown in its place.
class OpenFreeMapSocietyMap extends StatefulWidget {
  const OpenFreeMapSocietyMap({
    super.key,
    this.location,
    this.height = 140,
    this.onPick,
    this.semanticLabel,
    this.checkBasemap,
  });

  final GeoLocation? location;
  final double height;
  final ValueChanged<GeoLocation>? onPick;
  final String? semanticLabel;

  /// Tests replace the check that OpenFreeMap answers.
  @visibleForTesting
  final Future<bool> Function()? checkBasemap;

  @override
  State<OpenFreeMapSocietyMap> createState() => _OpenFreeMapSocietyMapState();
}

enum _Basemap { checking, ready, failed }

class _OpenFreeMapSocietyMapState extends State<OpenFreeMapSocietyMap> {
  static const _sourceId = 'society-pin';
  static const _layerId = 'society-pin-circle';

  _Basemap _basemap = _Basemap.checking;
  MapLibreMapController? _controller;
  bool _styleReady = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check({bool retry = false}) async {
    if (retry) setState(() => _basemap = _Basemap.checking);
    final ok =
        await (widget.checkBasemap ?? HqOpenFreeMapConfig.checkBasemap)();
    if (mounted) {
      setState(() => _basemap = ok ? _Basemap.ready : _Basemap.failed);
    }
  }

  @override
  void didUpdateWidget(OpenFreeMapSocietyMap old) {
    super.didUpdateWidget(old);
    final location = widget.location;
    if (location != old.location && _styleReady) {
      _controller?.setGeoJsonSource(_sourceId, _pinGeoJson(location));
      if (location != null) {
        _controller?.animateCamera(
          CameraUpdate.newLatLng(LatLng(location.latitude, location.longitude)),
        );
      }
    }
  }

  static Map<String, dynamic> _pinGeoJson(GeoLocation? location) => {
    'type': 'FeatureCollection',
    'features': [
      if (location != null)
        {
          'type': 'Feature',
          'id': 'society',
          'properties': <String, dynamic>{},
          'geometry': {
            'type': 'Point',
            'coordinates': [location.longitude, location.latitude],
          },
        },
    ],
  };

  Future<void> _onStyleLoaded() async {
    final controller = _controller;
    if (!mounted || controller == null) return;
    try {
      await controller.addGeoJsonSource(
        _sourceId,
        _pinGeoJson(widget.location),
      );
      await controller.addCircleLayer(
        _sourceId,
        _layerId,
        const CircleLayerProperties(
          circleRadius: 8.0,
          circleColor: '#2F6D46',
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 2.5,
        ),
      );
      _styleReady = true;
    } catch (_) {
      if (mounted) setState(() => _basemap = _Basemap.failed);
    }
  }

  void _onMapClick(dynamic point, LatLng coordinates) {
    final onPick = widget.onPick;
    if (onPick == null) return;
    double round(double value) => (value * 1000000).roundToDouble() / 1000000;
    onPick(
      GeoLocation(
        latitude: round(coordinates.latitude),
        longitude: round(coordinates.longitude),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final Widget child = switch (_basemap) {
      _Basemap.checking => _Notice(
        icon: Icons.map_outlined,
        title: l.nationalMapLoading,
        busy: true,
      ),
      _Basemap.failed => _Notice(
        icon: Icons.cloud_off_outlined,
        title: l.nationalMapErrorTitle,
        body: l.errorOffline,
        action: TextButton(
          onPressed: () => _check(retry: true),
          child: Text(l.nationalMapRetry),
        ),
      ),
      _Basemap.ready => _map(l.nationalMapAttribution),
    };
    return Semantics(
      label: widget.semanticLabel ?? 'Street map showing the society location',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(height: widget.height, child: child),
      ),
    );
  }

  Widget _map(String attribution) {
    final location = widget.location;
    final picking = widget.onPick != null;
    return Stack(
      children: [
        MapLibreMap(
          styleString: HqOpenFreeMapConfig.styleUrl,
          initialCameraPosition: CameraPosition(
            target: location == null
                ? HqOpenFreeMapConfig.initialCenter
                : LatLng(location.latitude, location.longitude),
            zoom: location == null ? 7 : 14,
          ),
          cameraTargetBounds: CameraTargetBounds(HqOpenFreeMapConfig.panBounds),
          minMaxZoomPreference: const MinMaxZoomPreference(6, 18),
          // A read-only map in a scrolling page lets the page scroll; the
          // picker takes pans and pinches so the pin can be placed exactly.
          scrollGesturesEnabled: picking,
          zoomGesturesEnabled: picking,
          doubleClickZoomEnabled: picking,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          compassEnabled: false,
          myLocationEnabled: false,
          logoEnabled: false,
          attributionEnabled: false,
          gestureRecognizers: picking
              ? {Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new)}
              : null,
          onMapCreated: (controller) => _controller = controller,
          onStyleLoadedCallback: _onStyleLoaded,
          onMapClick: _onMapClick,
        ),
        // OpenStreetMap's licence asks for visible credit on the map.
        Positioned(
          right: 4,
          bottom: 4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            color: const Color(0xB3FFFFFF),
            child: Text(
              attribution,
              style: const TextStyle(color: AppColors.ink, fontSize: 9),
            ),
          ),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    this.body,
    this.action,
    this.busy = false,
  });

  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final bool busy;

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.surface,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    alignment: Alignment.center,
    // One row, so the notice and its Retry fit the map's own height.
    child: Row(
      children: [
        if (busy)
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        else
          Icon(icon, color: AppColors.muted),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (body != null)
                Text(
                  body!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                ),
            ],
          ),
        ),
        if (action != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: action,
          ),
      ],
    ),
  );
}
