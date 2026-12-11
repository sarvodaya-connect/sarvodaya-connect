import 'package:flutter/material.dart';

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
  // DIAGNOSTIC BUILD (diag/ios-no-maplibre): no native map is drawn.
  _Basemap _basemap = _Basemap.checking;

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
      _Basemap.ready => const _Notice(
        icon: Icons.map_outlined,
        title: 'Map unavailable in this diagnostic build',
      ),
    };
    return Semantics(
      label: widget.semanticLabel ?? 'Street map showing the society location',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(height: widget.height, child: child),
      ),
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
