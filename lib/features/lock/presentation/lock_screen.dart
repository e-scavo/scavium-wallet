import 'package:flutter/material.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/wallet/presentation/restore_backup_screen.dart';
import 'package:scavium_wallet/core/services/biometric_auth_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/core/security/screenshot_guard.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/lock/application/lock_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_primary_button.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/scavium_secondary_button.dart';

class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({super.key});

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  final _controller = TextEditingController();
  String? _error;
  bool _bioLoading = false;
  bool _missingPin = false;
  bool _checkingPin = true;
  bool _recovering = false;
  bool _unlocking = false;

  Future<void> _checkMissingPin() async {
    try {
      final missing =
          await ref.read(walletRepositoryProvider).canRecoverMissingPin();
      if (mounted) setState(() => _missingPin = missing);
    } catch (_) {
      // Unavailable storage is not a missing PIN.
    } finally {
      if (mounted) setState(() => _checkingPin = false);
    }
  }

  Future<void> _recoverPin() async {
    if (_recovering || !_missingPin) return;
    setState(() => _recovering = true);
    try {
      final recovered = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => const RestoreBackupScreen(recoverMissingPin: true),
        ),
      );
      if (!mounted) return;
      await _checkMissingPin();
      if (mounted && recovered == true) {
        _controller.clear();
        setState(() => _error = null);
      }
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  @override
  void initState() {
    super.initState();
    ScreenshotGuard.enableProtection();
    _checkMissingPin();
  }

  @override
  void dispose() {
    _controller.dispose();
    ScreenshotGuard.disableProtection();
    super.dispose();
  }

  Future<void> _unlock() async {
    if (_unlocking || _bioLoading || _missingPin || _recovering) return;
    setState(() {
      _error = null;
      _unlocking = true;
    });
    final lock = ref.read(appLockStateControllerProvider.notifier);
    final revision = lock.lockRevision;
    bool ok = false;
    bool storageError = false;
    try {
      ok = await ref
          .read(lockControllerProvider.notifier)
          .validatePin(_controller.text);
    } catch (_) {
      // Fail closed on storage errors.
      storageError = true;
    } finally {
      if (mounted) setState(() => _unlocking = false);
    }

    if (!mounted) return;

    if (ok && lock.lockRevision != revision) return;
    if (ok) {
      lock.unlock();
      // GoRouter's lock redirect restores only an allowlisted safe route.
      // Never resume an in-progress signing or deployment confirmation.
    } else {
      setState(() {
        _error =
            storageError
                ? 'Wallet storage unavailable. Keep your backup and try again.'
                : 'PIN inválido';
      });
    }
  }

  Future<void> _unlockBiometric() async {
    if (_unlocking || _bioLoading || _missingPin || _recovering) return;
    setState(() {
      _error = null;
      _bioLoading = true;
    });

    final lock = ref.read(appLockStateControllerProvider.notifier);
    final revision = lock.lockRevision;
    bool ok = false;
    try {
      ok = await ref.read(lockControllerProvider.notifier).tryBiometricUnlock();
    } catch (_) {
      // Never unlock on an unavailable profile.
    }

    if (!mounted) return;

    setState(() {
      _bioLoading = false;
    });

    if (ok && lock.lockRevision != revision) return;
    if (ok) {
      lock.unlock();
      // GoRouter's lock redirect restores only an allowlisted safe route.
      // Never resume an in-progress signing or deployment confirmation.
    } else {
      setState(() {
        _error = 'No se pudo autenticar con biometría';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ScaviumScaffold(
      maxContentWidth: 680,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Spacer(),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Unlock wallet',
                  style: theme.textTheme.headlineLarge?.copyWith(
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _missingPin
                      ? 'No local PIN was configured. Verify your encrypted backup to set one.'
                      : BiometricAuthService.platformSupported
                      ? 'Enter your PIN or use biometrics.'
                      : 'Enter your PIN.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (!_missingPin)
              TextField(
                controller: _controller,
                obscureText: true,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(hintText: 'PIN', errorText: _error),
              ),
            const SizedBox(height: 16),
            if (_missingPin)
              ScaviumPrimaryButton(
                text: 'Verify backup and set PIN',
                onPressed: _recovering ? null : _recoverPin,
              )
            else
              ScaviumPrimaryButton(
                text: 'Unlock',
                onPressed: _checkingPin || _unlocking ? null : _unlock,
              ),
            const SizedBox(height: 12),
            if (!_missingPin &&
                !_checkingPin &&
                BiometricAuthService.platformSupported)
              ScaviumSecondaryButton(
                text: _bioLoading ? 'Checking...' : 'Use biometrics',
                onPressed: _bioLoading ? null : _unlockBiometric,
              ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
