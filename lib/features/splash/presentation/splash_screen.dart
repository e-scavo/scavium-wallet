import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/services/secure_storage_service.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/shared/widgets/scavium_logo.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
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
      final storage = LocalStorageService();
      final onboardingCompleted = await storage.getBool(
        StorageKeys.onboardingCompleted,
      );
      final repo = WalletRepositoryImpl(
        secureStorage: SecureStorageService(),
        localStorage: storage,
      );
      final profile = await repo.loadWalletProfile();
      if (profile != null &&
          !(await storage.getBool(StorageKeys.walletCreated))) {
        // A verified profile wins over a lost non-sensitive preference flag.
        await storage.setBool(StorageKeys.walletCreated, true);
      }
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
      if (!onboardingCompleted) {
        context.go(RouteNames.onboarding);
      } else if (profile == null) {
        context.go(RouteNames.walletEntry);
      } else {
        context.go(RouteNames.home);
      }
    } catch (_) {
      // Fail closed on transient DPAPI errors or inconsistent wallet records.
      // Never display the create-wallet route on an unverified storage read.
      if (mounted) setState(() => _storageUnavailable = true);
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
                  'create a new wallet here. Preserve your Windows application '
                  'data and recovery phrase or encrypted backup. '
                  'Restart under the original Windows user account if needed.',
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
