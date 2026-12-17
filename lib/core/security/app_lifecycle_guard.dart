import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/router/app_router.dart';
import 'package:scavium_wallet/core/security/transient_focus_policy.dart';
import 'package:scavium_wallet/core/security/native_file_dialog_guard.dart';
import 'package:scavium_wallet/features/home/application/home_auto_refresh_controller.dart';
import 'package:scavium_wallet/features/faucet/presentation/web_captcha_bridge.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

class AppLifecycleGuard extends WidgetsBindingObserver {
  final WidgetRef ref;

  AppLifecycleGuard(
    this.ref, {
    bool Function()? allowsScreenshotFocusGrace,
    this.focusGrace = const Duration(milliseconds: 2200),
    @visibleForTesting WebCaptchaFocusState Function()? captchaFocus,
    @visibleForTesting DateTime Function()? clock,
  }) : _allowsScreenshotFocusGrace = allowsScreenshotFocusGrace,
       _captchaFocus = captchaFocus,
       _clock = clock ?? DateTime.now;

  final bool Function()? _allowsScreenshotFocusGrace;
  final Duration focusGrace;
  Timer? _focusLoss;
  final WebCaptchaFocusState Function()? _captchaFocus;
  final DateTime Function() _clock;
  bool _captchaMonitoring = false;

  WebCaptchaFocusState get _captchaState =>
      _captchaFocus?.call() ??
      (kIsWeb ? webCaptchaFocusState() : WebCaptchaFocusState.none);

  void _lock() {
    ref.read(appLockStateControllerProvider.notifier).lock();
    if (kIsWeb) cancelWebCaptcha();
  }

  bool _isInactive = false;

  bool get _permitsGrace =>
      _allowsScreenshotFocusGrace?.call() ??
      (defaultTargetPlatform == TargetPlatform.windows &&
          !kIsWeb &&
          TransientFocusPolicy.permitsShortFocusLoss(
            ref.read(appRouterProvider).routeInformationProvider.value.uri.path,
          ));

  void _cancelGrace() {
    _focusLoss?.cancel();
    _focusLoss = null;
    _captchaMonitoring = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final refresh = ref.read(homeAutoRefreshControllerProvider.notifier);

    if (state == AppLifecycleState.inactive) {
      _isInactive = true;
      refresh.stop();
      if (_captchaMonitoring) return;
      _cancelGrace();
      if (ref.read(nativeFileDialogGuardProvider).permitsInactiveFocusLoss) {
        return;
      }
      // The browser blur event and activeElement update can arrive in either
      // order. Only an active first-party CAPTCHA scope may receive a short
      // probe. Positive ownership is mandatory for the longer interval.
      final initialCaptchaState = _captchaState;
      if (initialCaptchaState != WebCaptchaFocusState.none &&
          !ref.read(appLockStateControllerProvider)) {
        _captchaMonitoring = true;
        final deadline = _clock().add(const Duration(minutes: 2));
        DateTime? uncertainSince;
        if (initialCaptchaState == WebCaptchaFocusState.pending) {
          uncertainSince = _clock();
        }
        _focusLoss = Timer.periodic(const Duration(milliseconds: 50), (_) {
          if (!_isInactive) {
            _cancelGrace();
            return;
          }
          final now = _clock();
          final state = _captchaState;
          if (state == WebCaptchaFocusState.pending) {
            uncertainSince ??= now;
          } else {
            uncertainSince = null;
          }
          if (state == WebCaptchaFocusState.none ||
              !now.isBefore(deadline) ||
              (uncertainSince != null &&
                  now.difference(uncertainSince!) >=
                      const Duration(milliseconds: 300))) {
            if (kIsWeb) {
              debugPrint(
                "[SCAVIUM CAPTCHA Wallet 26.2.3] lifecycle-lock-"
                "${state.name}",
              );
            }
            _cancelGrace();
            _lock();
          }
        });
        return;
      }
      if (_permitsGrace && !ref.read(appLockStateControllerProvider)) {
        _focusLoss = Timer(focusGrace, () {
          _focusLoss = null;
          if (_isInactive &&
              !ref
                  .read(nativeFileDialogGuardProvider)
                  .permitsInactiveFocusLoss) {
            _lock();
          }
        });
        return;
      }
      _lock();
      return;
    }

    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _isInactive = false;
      _cancelGrace();
      ref.read(nativeFileDialogGuardProvider).revoke();
      _lock();
      refresh.stop();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      _isInactive = false;
      _cancelGrace();
      final isLocked = ref.read(appLockStateControllerProvider);
      if (isLocked) {
        refresh.stop();
        return;
      }
      refresh.start();
      refresh.refreshNow();
    }
  }

  void dispose() {
    _isInactive = false;
    _cancelGrace();
  }
}
