import 'dart:js_interop';

import 'web_captcha_focus_state.dart';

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

@JS('scaviumCaptcha.focusState')
external JSNumber _focusState();

WebCaptchaFocusState webCaptchaFocusState() {
  try {
    return switch (_focusState().toDartDouble) {
      1 => WebCaptchaFocusState.pending,
      2 => WebCaptchaFocusState.owned,
      3 => WebCaptchaFocusState.returning,
      _ => WebCaptchaFocusState.none,
    };
  } catch (_) {
    return WebCaptchaFocusState.none;
  }
}
