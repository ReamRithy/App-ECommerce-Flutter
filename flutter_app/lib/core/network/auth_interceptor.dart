import 'package:dio/dio.dart';
import '../storage/secure_storage_service.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorageService _storageService;

  AuthInterceptor(this._storageService);

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final token = await _storageService.getAuthToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {
      // Never block outgoing requests if storage fails
    }
    return handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final hasAuthHeader = err.requestOptions.headers['Authorization'] != null;
    if (err.response?.statusCode == 401 && hasAuthHeader) {
      // Clear stored credentials and notify auth state when token is rejected
      await _storageService.clearAuth();
      _storageService.notifySessionExpired();
    }
    return handler.next(err);
  }
}
