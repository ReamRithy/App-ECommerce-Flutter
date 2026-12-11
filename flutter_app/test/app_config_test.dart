import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_app/core/config/app_config.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('local web and desktop use the configured backend port', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AppConfig.localDevBaseUrl, 'http://localhost:5001/api');
  });

  test('Android emulator uses the host backend on the same port', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppConfig.localDevBaseUrl, 'http://10.0.2.2:5001/api');
  });
}
