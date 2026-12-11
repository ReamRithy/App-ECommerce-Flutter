import 'package:flutter/foundation.dart';

enum Environment { dev, staging, prod }

class AppConfig {
  final Environment environment;
  final String apiBaseUrl;
  final String appName;
  final bool enableLogging;

  const AppConfig({
    required this.environment,
    required this.apiBaseUrl,
    required this.appName,
    this.enableLogging = true,
  });

  static AppConfig? _instance;
  static AppConfig get instance => _instance ?? devConfig;

  static void initialize(AppConfig config) {
    _instance = config;
  }

  /// Optional build-time override:
  /// `flutter run --dart-define=API_BASE_URL=https://your-service.onrender.com/api`
  static const String _envApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  /// Set `--dart-define=USE_CLOUD_API=true` in dev to target `cloudApiBaseUrl` instead of local `backend/`.
  static const bool _useCloudApi = bool.fromEnvironment(
    'USE_CLOUD_API',
    defaultValue: false,
  );

  /// Hosted Cloud Backend URL (update this once your new Firebase-backed `backend/` is deployed on Render/Koyeb)
  static const String cloudApiBaseUrl =
      'https://e-restaurant-uk4w.onrender.com/api';

  /// Override the local backend port with `--dart-define=API_PORT=...`.
  static const int _localApiPort = int.fromEnvironment(
    'API_PORT',
    defaultValue: 5001,
  );

  /// Local Node.js + Firebase Firestore backend URL (`backend/`, port 5001).
  /// Uses `10.0.2.2` on Android Emulator and `localhost` on Web, Windows, macOS, and iOS Simulator.
  static String get localDevBaseUrl {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$_localApiPort/api';
    }
    return 'http://localhost:$_localApiPort/api';
  }

  /// Picks `--dart-define=API_BASE_URL` if provided, otherwise uses local `backend/`
  /// in dev (or `cloudApiBaseUrl` when `--dart-define=USE_CLOUD_API=true`).
  static String get defaultDevBaseUrl {
    if (_envApiBaseUrl.isNotEmpty) return _envApiBaseUrl;
    return _useCloudApi ? cloudApiBaseUrl : localDevBaseUrl;
  }

  static AppConfig get devConfig => AppConfig(
    environment: Environment.dev,
    apiBaseUrl: defaultDevBaseUrl,
    appName: 'ភោជនីយដ្ឋាន ភូមិយើង',
    enableLogging: true,
  );

  static const AppConfig prodConfig = AppConfig(
    environment: Environment.prod,
    apiBaseUrl: _envApiBaseUrl != '' ? _envApiBaseUrl : cloudApiBaseUrl,
    appName: 'ភោជនីយដ្ឋាន ភូមិយើង',
    enableLogging: false,
  );
}
