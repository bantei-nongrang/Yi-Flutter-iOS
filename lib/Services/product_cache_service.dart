import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Small persistent cache for public catalog responses.
///
/// A stale response is deliberately retained as an offline fallback. Expiry
/// only decides whether a new request is attempted while the network is up.
class ProductCacheService {
  ProductCacheService._();

  static final ProductCacheService instance = ProductCacheService._();

  static const _prefix = 'product_catalog_v1:';
  final Map<String, int> _generations = <String, int>{};

  Future<dynamic> getOrFetch(
    String key, {
    required Duration maxAge,
    required Future<dynamic> Function() fetch,
  }) async {
    final generation = _generations[key] ?? 0;
    final cached = await _read(key);
    if (cached != null && !cached.isExpired(maxAge)) return cached.data;

    try {
      final fresh = await fetch();
      // An invalidation while this request was in flight means its response is
      // older than a successful mutation and must never repopulate the cache.
      if ((_generations[key] ?? 0) == generation) {
        await _write(key, fresh);
      }
      return fresh;
    } catch (_) {
      if (cached != null) return cached.data;
      rethrow;
    }
  }

  Future<void> invalidate(String key) async {
    _generations[key] = (_generations[key] ?? 0) + 1;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_prefix$key');
    } catch (_) {
      // In-memory generation still prevents an older request from re-caching.
    }
  }

  Future<_CachedValue?> _read(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('$_prefix$key');
      if (raw == null) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['savedAt'] is! int) return null;
      return _CachedValue(decoded['data'], decoded['savedAt'] as int);
    } catch (_) {
      return null;
    }
  }

  Future<void> _write(String key, dynamic data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_prefix$key',
        jsonEncode(<String, dynamic>{
          'savedAt': DateTime.now().millisecondsSinceEpoch,
          'data': data,
        }),
      );
    } catch (_) {
      // Caching must never prevent a successful catalog request from showing.
    }
  }
}

class _CachedValue {
  const _CachedValue(this.data, this.savedAtMilliseconds);

  final dynamic data;
  final int savedAtMilliseconds;

  bool isExpired(Duration maxAge) {
    final savedAt = DateTime.fromMillisecondsSinceEpoch(savedAtMilliseconds);
    return DateTime.now().difference(savedAt) > maxAge;
  }
}
