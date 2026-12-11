// DIAGNOSTIC BUILD ONLY (branch diag/ios-no-maplibre, never merged):
// minimal stand-ins for the maplibre_gl value types, so the app builds without
// the MapLibre native framework.
class LatLng {
  const LatLng(this.latitude, this.longitude);
  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is LatLng &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'LatLng($latitude, $longitude)';
}

class LatLngBounds {
  const LatLngBounds({required this.southwest, required this.northeast});
  final LatLng southwest;
  final LatLng northeast;
}
