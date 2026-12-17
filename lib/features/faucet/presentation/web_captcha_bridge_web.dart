import 'dart:js_interop';

@JS('scaviumCaptcha.open')
external JSPromise<JSString> _open(JSString siteKey);

@JS('scaviumCaptcha.cancel')
external void _cancel();

Future<String?> solveWebCaptcha(String siteKey) async {
  try {
    final token = (await _open(siteKey.toJS).toDart).toDart;
    return token.isEmpty || token.length > 2048 ? null : token;
  } catch (_) {
    return null;
  }
}

void cancelWebCaptcha() {
  try {
    _cancel();
  } catch (_) {
    // Bridge unavailable; no token can be admitted.
  }
}

@JS('scaviumCaptcha.ownsFocus')
external JSBoolean _ownsFocus();

bool webCaptchaOwnsFocus() {
  try {
    return _ownsFocus().toDart;
  } catch (_) {
    return false;
  }
}
