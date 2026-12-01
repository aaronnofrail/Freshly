import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/auth_models.dart';

/// Abstraction for secure token and session persistence.
abstract class TokenStorage {
  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });
  Future<User?> getCachedUser();
  Future<void> saveCachedUser(User user);
  Future<String?> getActiveHouseholdId();
  Future<void> saveActiveHouseholdId(String? householdId);
  Future<String?> getSyncDeviceId();
  Future<void> saveSyncDeviceId(String deviceId);
  Future<String?> getDeviceIdentifier();
  Future<void> saveDeviceIdentifier(String identifier);
  Future<void> clearSession();
}

/// Production secure storage backed by `flutter_secure_storage` (Android Keystore).
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  static const _keyAccessToken = 'freshly_access_token';
  static const _keyRefreshToken = 'freshly_refresh_token';
  static const _keyCachedUser = 'freshly_cached_user';
  static const _keyActiveHouseholdId = 'freshly_active_household_id';
  static const _keySyncDeviceId = 'freshly_sync_device_id';
  static const _keyDeviceIdentifier = 'freshly_device_identifier';

  @override
  Future<String?> getAccessToken() => _storage.read(key: _keyAccessToken);

  @override
  Future<String?> getRefreshToken() => _storage.read(key: _keyRefreshToken);

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _keyAccessToken, value: accessToken);
    await _storage.write(key: _keyRefreshToken, value: refreshToken);
  }

  @override
  Future<User?> getCachedUser() async {
    final raw = await _storage.read(key: _keyCachedUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return User.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveCachedUser(User user) {
    return _storage.write(
      key: _keyCachedUser,
      value: jsonEncode(user.toJson()),
    );
  }

  @override
  Future<String?> getActiveHouseholdId() =>
      _storage.read(key: _keyActiveHouseholdId);

  @override
  Future<void> saveActiveHouseholdId(String? householdId) async {
    if (householdId == null) {
      await _storage.delete(key: _keyActiveHouseholdId);
    } else {
      await _storage.write(key: _keyActiveHouseholdId, value: householdId);
    }
  }

  @override
  Future<String?> getSyncDeviceId() => _storage.read(key: _keySyncDeviceId);

  @override
  Future<void> saveSyncDeviceId(String deviceId) =>
      _storage.write(key: _keySyncDeviceId, value: deviceId);

  @override
  Future<String?> getDeviceIdentifier() =>
      _storage.read(key: _keyDeviceIdentifier);

  @override
  Future<void> saveDeviceIdentifier(String identifier) =>
      _storage.write(key: _keyDeviceIdentifier, value: identifier);

  @override
  Future<void> clearSession() async {
    await _storage.delete(key: _keyAccessToken);
    await _storage.delete(key: _keyRefreshToken);
    await _storage.delete(key: _keyCachedUser);
    await _storage.delete(key: _keyActiveHouseholdId);
    await _storage.delete(key: _keySyncDeviceId);
  }
}

/// In-memory implementation for unit & widget testing.
class InMemoryTokenStorage implements TokenStorage {
  String? _accessToken;
  String? _refreshToken;
  User? _user;
  String? _activeHouseholdId;
  String? _syncDeviceId;
  String? _deviceIdentifier;

  @override
  Future<String?> getAccessToken() async => _accessToken;

  @override
  Future<String?> getRefreshToken() async => _refreshToken;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  @override
  Future<User?> getCachedUser() async => _user;

  @override
  Future<void> saveCachedUser(User user) async => _user = user;

  @override
  Future<String?> getActiveHouseholdId() async => _activeHouseholdId;

  @override
  Future<void> saveActiveHouseholdId(String? householdId) async =>
      _activeHouseholdId = householdId;

  @override
  Future<String?> getSyncDeviceId() async => _syncDeviceId;

  @override
  Future<void> saveSyncDeviceId(String deviceId) async =>
      _syncDeviceId = deviceId;

  @override
  Future<String?> getDeviceIdentifier() async => _deviceIdentifier;

  @override
  Future<void> saveDeviceIdentifier(String identifier) async =>
      _deviceIdentifier = identifier;

  @override
  Future<void> clearSession() async {
    _accessToken = null;
    _refreshToken = null;
    _user = null;
    _activeHouseholdId = null;
    _syncDeviceId = null;
  }
}
