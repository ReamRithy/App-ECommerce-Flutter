import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  final FlutterSecureStorage _storage;

  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _keyToken = 'auth_id_token';
  static const String _keyRefreshToken = 'auth_refresh_token';
  static const String _keyUserId = 'user_uid';
  static const String _keyCustomerUser = 'customer_user_data';

  String? _cachedToken;
  bool _tokenLoaded = false;

  Future<void> saveAuthToken(String token) async {
    _cachedToken = token;
    _tokenLoaded = true;
    await _storage.write(key: _keyToken, value: token);
  }

  Future<String?> getAuthToken() async {
    if (_tokenLoaded) return _cachedToken;
    _cachedToken = await _storage.read(key: _keyToken);
    _tokenLoaded = true;
    return _cachedToken;
  }

  Future<void> saveUserId(String uid) async {
    await _storage.write(key: _keyUserId, value: uid);
  }

  Future<String?> getUserId() async {
    return await _storage.read(key: _keyUserId);
  }

  Future<void> saveCustomerUser(String jsonStr) async {
    await _storage.write(key: _keyCustomerUser, value: jsonStr);
  }

  Future<String?> getCustomerUser() async {
    return await _storage.read(key: _keyCustomerUser);
  }

  Future<void> clearCustomerUser() async {
    await clearAuth();
  }

  Future<void> clearAuth() async {
    _cachedToken = null;
    _tokenLoaded = true;
    await Future.wait([
      _storage.delete(key: _keyToken),
      _storage.delete(key: _keyRefreshToken),
      _storage.delete(key: _keyUserId),
      _storage.delete(key: _keyCustomerUser),
    ]);
  }
}
