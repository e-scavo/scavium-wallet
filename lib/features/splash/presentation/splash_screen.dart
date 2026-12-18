import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/router/wallet_route_guard.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/shared/widgets/scavium_logo.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  bool _storageUnavailable = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _storageUnavailable = false;
    });
    try {
      final destination =
          await ref.read(walletRouteGuardProvider).startupDestination();
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
      ref.read(appLockStateControllerProvider.notifier).lock();
      context.go(destination);
    } catch (_) {
      // Fail closed on transient DPAPI errors or inconsistent wallet records.
      // Never display the create-wallet route on an unverified storage read.
      if (mounted) {
        ref.read(appLockStateControllerProvider.notifier).lock();
        setState(() => _storageUnavailable = true);
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_storageUnavailable) {
      return ScaviumScaffold(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.shield_outlined, size: 52),
                const SizedBox(height: 18),
                const Text(
                  'Wallet storage unavailable',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Your saved wallet could not be verified. Do not reset or '
                  'create a new wallet here. Preserve this browser profile or device '
                  'data and your recovery phrase or encrypted backup. '
                  'Try again from the original profile or device.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _checking ? null : () => unawaited(_load()),
                  child: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return const ScaviumScaffold(
      useSafeArea: false,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ScaviumLogo(size: 88),
            SizedBox(height: 20),
            Text(
              'SCAVIUM Wallet',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
