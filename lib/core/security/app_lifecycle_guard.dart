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
  }) : _allowsScreenshotFocusGrace = allowsScreenshotFocusGrace;

  final bool Function()? _allowsScreenshotFocusGrace;
  final Duration focusGrace;
  Timer? _focusLoss;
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
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final refresh = ref.read(homeAutoRefreshControllerProvider.notifier);

    if (state == AppLifecycleState.inactive) {
      _isInactive = true;
      refresh.stop();
      _cancelGrace();
      if (ref.read(nativeFileDialogGuardProvider).permitsInactiveFocusLoss) {
        return;
      }
      // A focused cross-origin CAPTCHA iframe is still inside this visible
      // Wallet document, not a background window. Fail closed if DOM focus
      // cannot be proven; hidden/paused/detached never take this branch.
      if (kIsWeb &&
          webCaptchaOwnsFocus() &&
          !ref.read(appLockStateControllerProvider)) {
        final deadline = DateTime.now().add(const Duration(minutes: 2));
        _focusLoss = Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (!_isInactive) {
            _cancelGrace();
          } else if (!webCaptchaOwnsFocus() ||
              !DateTime.now().isBefore(deadline)) {
            _cancelGrace();
            ref.read(appLockStateControllerProvider.notifier).lock();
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
            ref.read(appLockStateControllerProvider.notifier).lock();
          }
        });
        return;
      }
      ref.read(appLockStateControllerProvider.notifier).lock();
      return;
    }

    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _isInactive = false;
      _cancelGrace();
      ref.read(nativeFileDialogGuardProvider).revoke();
      ref.read(appLockStateControllerProvider.notifier).lock();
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
