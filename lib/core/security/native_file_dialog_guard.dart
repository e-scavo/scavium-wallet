import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

/// Bounds the loss-of-focus exception to an actual native file dialog.
///
/// A desktop file picker can cause AppLifecycleState.inactive even though the
/// user has not left Wallet. Only that state is exempt, and only for a short
/// period while the native picker Future is still outstanding. Hidden, paused
/// and detached must always lock the Wallet.
final nativeFileDialogGuardProvider = Provider<NativeFileDialogGuard>((ref) {
  final guard = NativeFileDialogGuard(
    onTimeout: () {
      // A hanging picker must not indefinitely bypass the Wallet PIN.
      ref.read(appLockStateControllerProvider.notifier).lock();
    },
  );
  ref.onDispose(guard.revoke);
  return guard;
});

class NativeFileDialogGuard {
  NativeFileDialogGuard({
    DateTime Function()? clock,
    Duration maximumFocusExemption = const Duration(minutes: 2),
    void Function()? onTimeout,
  }) : _clock = clock ?? DateTime.now,
       _maximumFocusExemption = maximumFocusExemption,
       _onTimeout = onTimeout;

  final DateTime Function() _clock;
  final Duration _maximumFocusExemption;
  final void Function()? _onTimeout;
  Timer? _timeout;

  int _nextToken = 0;
  int? _activeToken;
  DateTime? _deadline;

  /// True only for a still-pending native dialog within the bounded interval.
  bool get permitsInactiveFocusLoss {
    final deadline = _deadline;
    if (_activeToken == null || deadline == null) return false;
    if (_clock().isBefore(deadline)) return true;
    revoke();
    return false;
  }

  /// Always called synchronously before opening the native picker.
  Future<T> runDialog<T>(Future<T> Function() open) async {
    if (_activeToken != null) {
      throw StateError('A native file dialog is already in progress.');
    }
    final token = ++_nextToken;
    _activeToken = token;
    _deadline = _clock().add(_maximumFocusExemption);
    _timeout = Timer(_maximumFocusExemption, () {
      if (_activeToken != token) return;
      revoke();
      _onTimeout?.call();
    });
    try {
      return await open();
    } finally {
      // Revocation by hidden/paused/detached cannot be undone by this Future.
      if (_activeToken == token) revoke();
    }
  }

  /// Invoked when Wallet really enters the background, regardless of dialogs.
  void revoke() {
    _timeout?.cancel();
    _timeout = null;
    _activeToken = null;
    _deadline = null;
  }
}
