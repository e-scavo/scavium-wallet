import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
    ScreenshotGuard.enableProtection();
  }

  @override
  void dispose() {
    _controller.dispose();
    ScreenshotGuard.disableProtection();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() => _error = null);

    final ok = await ref
        .read(lockControllerProvider.notifier)
        .validatePin(_controller.text);

    if (!mounted) return;

    if (ok) {
      ref.read(appLockStateControllerProvider.notifier).unlock();
      // GoRouter's lock redirect restores only an allowlisted safe route.
      // Never resume an in-progress signing or deployment confirmation.
    } else {
      setState(() {
        _error = 'PIN inválido';
      });
    }
  }

  Future<void> _unlockBiometric() async {
    setState(() {
      _error = null;
      _bioLoading = true;
    });

    final ok =
        await ref.read(lockControllerProvider.notifier).tryBiometricUnlock();

    if (!mounted) return;

    setState(() {
      _bioLoading = false;
    });

    if (ok) {
      ref.read(appLockStateControllerProvider.notifier).unlock();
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
                  BiometricAuthService.platformSupported
                      ? 'Enter your PIN or use biometrics.'
                      : 'Enter your PIN.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(hintText: 'PIN', errorText: _error),
            ),
            const SizedBox(height: 16),
            ScaviumPrimaryButton(text: 'Unlock', onPressed: _unlock),
            const SizedBox(height: 12),
            if (BiometricAuthService.platformSupported)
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
