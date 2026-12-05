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
    final token = await _storageService.getAuthToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    return handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final hasAuthHeader = err.requestOptions.headers['Authorization'] != null;
    if (err.response?.statusCode == 401 && hasAuthHeader) {
      // Only clear stored credentials when an authenticated token was rejected
      _storageService.clearAuth();
    }
    return handler.next(err);
  }
}
