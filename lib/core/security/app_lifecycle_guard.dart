import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/security/native_file_dialog_guard.dart';
import 'package:scavium_wallet/features/home/application/home_auto_refresh_controller.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

class AppLifecycleGuard extends WidgetsBindingObserver {
  final WidgetRef ref;

  AppLifecycleGuard(this.ref);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final refresh = ref.read(homeAutoRefreshControllerProvider.notifier);

    if (state == AppLifecycleState.inactive) {
      // A Windows native file dialog takes focus away from the Flutter view.
      // This is NOT a reason to interrupt the user's active form with a PIN.
      // Other focus losses continue to lock immediately.
      refresh.stop();
      if (!ref.read(nativeFileDialogGuardProvider).permitsInactiveFocusLoss) {
        ref.read(appLockStateControllerProvider.notifier).lock();
      }
      return;
    }

    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      ref.read(nativeFileDialogGuardProvider).revoke();
      ref.read(appLockStateControllerProvider.notifier).lock();
      refresh.stop();
      return;
    }

    if (state == AppLifecycleState.resumed) {
      final isLocked = ref.read(appLockStateControllerProvider);
      if (isLocked) {
        refresh.stop();
        return;
      }

      refresh.start();
      refresh.refreshNow();
    }
  }
}
