import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthTokenStorage {
  AuthTokenStorage({
    FlutterSecureStorage? secureStorage,
  }) : _secureStorage = secureStorage ?? const FlutterSecureStorage();

  static const String _sanctumTokenKey = 'sanctum_token';
  static const String _deviceIdKey = 'device_id';

  final FlutterSecureStorage _secureStorage;

  Future<void> saveSanctumToken(String token) {
    return _secureStorage.write(
      key: _sanctumTokenKey,
      value: _normalizeSanctumToken(token),
    );
  }

  Future<String?> readSanctumToken() async {
    final token = await _secureStorage.read(key: _sanctumTokenKey);
    if (token == null) return null;

    final normalizedToken = _normalizeSanctumToken(token);
    if (normalizedToken.isEmpty) return null;

    if (normalizedToken != token) {
      await saveSanctumToken(normalizedToken);
    }

    return normalizedToken;
  }

  Future<void> deleteSanctumToken() {
    return _secureStorage.delete(key: _sanctumTokenKey);
  }

  Future<String> readOrCreateDeviceId() async {
    final storedDeviceId = await _secureStorage.read(key: _deviceIdKey);
    final normalizedDeviceId = storedDeviceId?.trim() ?? '';
    if (normalizedDeviceId.isNotEmpty) {
      return normalizedDeviceId;
    }

    final generatedDeviceId = _generateDeviceId();
    await _secureStorage.write(
      key: _deviceIdKey,
      value: generatedDeviceId,
    );
    return generatedDeviceId;
  }

  String _normalizeSanctumToken(String token) {
    var normalizedToken = token.trim();

    if ((normalizedToken.startsWith('"') && normalizedToken.endsWith('"')) ||
        (normalizedToken.startsWith("'") && normalizedToken.endsWith("'"))) {
      normalizedToken =
          normalizedToken.substring(1, normalizedToken.length - 1).trim();
    }

    const bearerPrefix = 'bearer ';
    if (normalizedToken.toLowerCase().startsWith(bearerPrefix)) {
      normalizedToken = normalizedToken.substring(bearerPrefix.length).trim();
    }

    return normalizedToken;
  }

  String _generateDeviceId() {
    final random = Random.secure();
    final randomSuffix = List<int>.generate(16, (_) => random.nextInt(256))
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'device_${DateTime.now().microsecondsSinceEpoch}_$randomSuffix';
  }
}
