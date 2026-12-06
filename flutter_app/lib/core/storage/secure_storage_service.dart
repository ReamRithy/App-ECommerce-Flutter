import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'web_kv_stub.dart' if (dart.library.js_interop) 'web_kv_web.dart' as web_kv;

class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _keyToken = 'auth_id_token';
  static const String _keyRefreshToken = 'auth_refresh_token';
  static const String _keyUserId = 'user_uid';
  static const String _keyCustomerUser = 'customer_user_data';
  static const String _keyOrdersCachePrefix = 'orders_cache_';
  static const String _webPrefix = 'phum_yeung_';

  final Map<String, String> _memoryFallback = <String, String>{};
  String? _cachedToken;
  bool _tokenLoaded = false;

  final StreamController<void> _sessionExpiredController =
      StreamController<void>.broadcast();

  Stream<void> get sessionExpiredStream => _sessionExpiredController.stream;

  void notifySessionExpired() {
    if (!_sessionExpiredController.isClosed) {
      _sessionExpiredController.add(null);
    }
  }

  Future<String?> _readKey(String key) async {
    if (kIsWeb && web_kv.isWebKvSupported) {
      return web_kv.readWebKv('$_webPrefix$key') ?? _memoryFallback[key];
    }
    try {
      return await _storage.read(key: key);
    } catch (e) {
      if (kDebugMode) debugPrint('Storage read failed ($key): $e');
      // Clear corrupted entry (e.g. WebCrypto OperationError) and use fallback
      await _deleteKey(key);
      return _memoryFallback[key];
    }
  }

  Future<void> _writeKey(String key, String value) async {
    _memoryFallback[key] = value;
    if (kIsWeb && web_kv.isWebKvSupported) {
      web_kv.writeWebKv('$_webPrefix$key', value);
      return;
    }
    try {
      await _storage.write(key: key, value: value);
    } catch (e) {
      if (kDebugMode) debugPrint('Storage write failed ($key): $e');
    }
  }

  Future<void> _deleteKey(String key) async {
    _memoryFallback.remove(key);
    if (kIsWeb && web_kv.isWebKvSupported) {
      web_kv.deleteWebKv('$_webPrefix$key');
      return;
    }
    try {
      await _storage.delete(key: key);
    } catch (e) {
      if (kDebugMode) debugPrint('Storage delete failed ($key): $e');
    }
  }

  Future<void> saveAuthToken(String token) async {
    _cachedToken = token;
    _tokenLoaded = true;
    await _writeKey(_keyToken, token);
  }

  Future<String?> getAuthToken() async {
    if (_tokenLoaded) return _cachedToken;
    _cachedToken = await _readKey(_keyToken);
    _tokenLoaded = true;
    return _cachedToken;
  }

  Future<void> saveUserId(String uid) async {
    await _writeKey(_keyUserId, uid);
  }

  Future<String?> getUserId() async {
    return _readKey(_keyUserId);
  }

  Future<void> saveCustomerUser(String jsonStr) async {
    await _writeKey(_keyCustomerUser, jsonStr);
  }

  Future<String?> getCustomerUser() async {
    return _readKey(_keyCustomerUser);
  }

  Future<void> saveOrdersCache(String scopeKey, String jsonStr) async {
    await _writeKey('$_keyOrdersCachePrefix$scopeKey', jsonStr);
  }

  Future<String?> getOrdersCache(String scopeKey) async {
    return _readKey('$_keyOrdersCachePrefix$scopeKey');
  }

  Future<void> clearCustomerUser() async {
    await clearAuth();
  }

  Future<void> clearAuth() async {
    _cachedToken = null;
    _tokenLoaded = true;
    await _deleteKey(_keyToken);
    await _deleteKey(_keyRefreshToken);
    await _deleteKey(_keyUserId);
    await _deleteKey(_keyCustomerUser);
  }
}
