import 'package:shared_preferences/shared_preferences.dart';

/// Issue #272: whether someone has dismissed the first-use guidance on
/// creating and assigning societies. Kept per account on this device.
abstract interface class CreateGuidePreference {
  bool seen(String accountId);
  void markSeen(String accountId);
}

/// Forgets on restart: for tests and screens pumped alone.
class MemoryCreateGuidePreference implements CreateGuidePreference {
  final _seen = <String>{};

  @override
  bool seen(String accountId) => _seen.contains(accountId);

  @override
  void markSeen(String accountId) => _seen.add(accountId);
}

class DeviceCreateGuidePreference implements CreateGuidePreference {
  DeviceCreateGuidePreference(this._preferences);

  final SharedPreferences _preferences;

  static Future<DeviceCreateGuidePreference> open() async =>
      DeviceCreateGuidePreference(await SharedPreferences.getInstance());

  static String _key(String accountId) => 'guide.createSocieties.$accountId';

  @override
  bool seen(String accountId) => _preferences.getBool(_key(accountId)) == true;

  @override
  void markSeen(String accountId) {
    _preferences.setBool(_key(accountId), true);
  }
}
