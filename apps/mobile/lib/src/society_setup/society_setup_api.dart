import '../auth/api_auth_service.dart';
import '../auth/auth_service.dart';
import 'location_service.dart';

/// Issue #271: why a setup request did not go through.
class SetupException implements Exception {
  const SetupException(this.message, {this.status, this.offline = false});

  /// The server's own words, or null when the phone could not reach it.
  final String message;
  final int? status;
  final bool offline;

  /// The S number did not match the assigned society (400 from verify).
  bool get mismatch => status == 400;

  @override
  String toString() => message;
}

/// Issue #271: first-sign-in society setup, against the API from #279.
/// The server checks the S number against the officer's own society and
/// never says what the right number is.
abstract interface class SocietySetupApi {
  Future<void> verify(String societyId, String societyCode);

  /// Finishes setup, with the location when one was captured. Returns when
  /// setup was completed (a retry keeps the first time).
  Future<DateTime> complete(
    String societyId,
    String societyCode, {
    CapturedLocation? location,
  });
}

class HttpSocietySetupApi implements SocietySetupApi {
  HttpSocietySetupApi(this._api);
  final IdentityApi _api;

  Future<dynamic> _call(String path, Map<String, dynamic> body) async {
    try {
      return await _api.request(path, method: 'POST', body: body);
    } on IdentityError catch (error) {
      throw SetupException(error.message, status: error.status);
    } on AuthNetworkException {
      throw const SetupException('', offline: true);
    } on AuthServiceException {
      throw const SetupException('', status: 500);
    }
  }

  @override
  Future<void> verify(String societyId, String societyCode) async {
    await _call('/societies/$societyId/first-login/verify', {
      'societyCode': societyCode.trim(),
    });
  }

  @override
  Future<DateTime> complete(
    String societyId,
    String societyCode, {
    CapturedLocation? location,
  }) async {
    final data = await _call('/societies/$societyId/first-login/complete', {
      'societyCode': societyCode.trim(),
      if (location != null) 'location': location.toJson(),
    }) as Map<String, dynamic>;
    return DateTime.parse(data['societySetupCompletedAt'] as String);
  }
}

/// Demonstration data: the fictional society's S number is S-104233. Case
/// and spaces are ignored, as on the server.
class DemoSocietySetupApi implements SocietySetupApi {
  DemoSocietySetupApi({required this.clock, this.isOnline});

  final DateTime Function() clock;
  final bool Function()? isOnline;
  DateTime? _completedAt;

  /// The last location sent, for the demonstration and tests.
  CapturedLocation? savedLocation;

  static const _codes = {'society-pahala-kosgama': 'S-104233'};

  static String _normal(String code) =>
      code.replaceAll(RegExp(r'\s'), '').toUpperCase();

  void _check(String societyId, String societyCode) {
    if (!(isOnline?.call() ?? true)) {
      throw const SetupException('', offline: true);
    }
    final expected = _codes[societyId];
    if (expected == null || _normal(societyCode) != _normal(expected)) {
      throw const SetupException(
        'This S number does not match your assigned society. Check the number '
        'on your society documents and try again, or ask your DM or HQ to '
        'check your assignment.',
        status: 400,
      );
    }
  }

  @override
  Future<void> verify(String societyId, String societyCode) async {
    _check(societyId, societyCode);
  }

  @override
  Future<DateTime> complete(
    String societyId,
    String societyCode, {
    CapturedLocation? location,
  }) async {
    _check(societyId, societyCode);
    if (location != null) savedLocation = location;
    return _completedAt ??= clock();
  }
}
