import 'dart:async';

import 'package:geolocator/geolocator.dart';

/// Issue #271: the society's location from the phone's GPS, and how accurate
/// it is.
class CapturedLocation {
  const CapturedLocation({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
  });

  factory CapturedLocation.fromJson(Map<String, dynamic> json) =>
      CapturedLocation(
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        accuracyMeters: (json['accuracyMeters'] as num).toDouble(),
      );

  final double latitude;
  final double longitude;
  final double accuracyMeters;

  /// The accuracy the API accepts (issue #271, #279): 0.1 m to 5,000 m.
  bool get withinAcceptedAccuracy =>
      accuracyMeters >= 0.1 && accuracyMeters <= 5000;

  Map<String, Object> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
    'accuracyMeters': accuracyMeters,
  };
}

/// What the phone allows.
enum LocationAccess {
  granted,

  /// Refused this time; asking again can show the prompt.
  denied,

  /// Refused for good: only the phone's settings can change it.
  deniedForever,

  /// Location services are switched off on the phone.
  serviceOff,
}

/// Why a capture did not give a location.
class LocationCaptureException implements Exception {
  const LocationCaptureException({this.timedOut = false});

  /// No fix in time, for example indoors.
  final bool timedOut;
}

/// Foreground, one-off location only. Nothing tracks the officer.
abstract interface class LocationService {
  /// Checks without asking.
  Future<LocationAccess> check();

  /// Shows the phone's own prompt when it still can.
  Future<LocationAccess> request();

  Future<CapturedLocation> capture();

  /// Opens the app's settings (or location settings) so the officer can
  /// allow location. False when the phone could not open them.
  Future<bool> openSettings({bool locationServices = false});
}

LocationAccess _access(LocationPermission permission) => switch (permission) {
  LocationPermission.always ||
  LocationPermission.whileInUse => LocationAccess.granted,
  LocationPermission.deniedForever => LocationAccess.deniedForever,
  LocationPermission.denied ||
  LocationPermission.unableToDetermine => LocationAccess.denied,
};

/// The phone's GPS through the geolocator plugin.
class GeolocatorLocationService implements LocationService {
  const GeolocatorLocationService({this.timeout = const Duration(seconds: 30)});

  final Duration timeout;

  @override
  Future<LocationAccess> check() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    return _access(await Geolocator.checkPermission());
  }

  @override
  Future<LocationAccess> request() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationAccess.serviceOff;
    }
    final current = await Geolocator.checkPermission();
    if (current == LocationPermission.deniedForever) {
      return LocationAccess.deniedForever;
    }
    return _access(
      current == LocationPermission.denied
          ? await Geolocator.requestPermission()
          : current,
    );
  }

  @override
  Future<CapturedLocation> capture() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: timeout,
        ),
      );
      return CapturedLocation(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyMeters: position.accuracy,
      );
    } on TimeoutException {
      throw const LocationCaptureException(timedOut: true);
    } on Exception {
      throw const LocationCaptureException();
    }
  }

  @override
  Future<bool> openSettings({bool locationServices = false}) => locationServices
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();
}

/// Demonstration: a fictional spot near the sample society, about 12 m
/// accurate. Demo options can make permission refused.
class DemoLocationService implements LocationService {
  DemoLocationService({required this.denied});

  final bool Function() denied;

  @override
  Future<LocationAccess> check() async =>
      denied() ? LocationAccess.denied : LocationAccess.granted;

  @override
  Future<LocationAccess> request() => check();

  @override
  Future<CapturedLocation> capture() async {
    if (denied()) throw const LocationCaptureException();
    return const CapturedLocation(
      latitude: 7.4863,
      longitude: 80.3647,
      accuracyMeters: 12,
    );
  }

  @override
  Future<bool> openSettings({bool locationServices = false}) async => false;
}
