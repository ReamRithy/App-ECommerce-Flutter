import 'dart:js_interop';

@JS('localStorage')
external _WebStorage? get _localStorage;

extension type _WebStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

bool get isWebKvSupported => _localStorage != null;

String? readWebKv(String key) {
  try {
    return _localStorage?.getItem(key);
  } catch (_) {
    return null;
  }
}

void writeWebKv(String key, String value) {
  try {
    _localStorage?.setItem(key, value);
  } catch (_) {}
}

void deleteWebKv(String key) {
  try {
    _localStorage?.removeItem(key);
  } catch (_) {}
}
