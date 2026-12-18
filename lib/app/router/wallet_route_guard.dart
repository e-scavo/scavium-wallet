import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/router/lock_return_destination.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/core/constants/storage_keys.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/core/services/local_storage_service.dart';
import 'package:scavium_wallet/core/services/wallet_storage_exception.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_profile.dart';
import 'package:scavium_wallet/features/wallet/domain/wallet_repository.dart';

final walletRouteGuardProvider = Provider<WalletRouteGuard>((ref) {
  return WalletRouteGuard(
    repository: ref.read(walletRepositoryProvider),
    storage: ref.read(localStorageProvider),
    isLocked: () => ref.read(appLockStateControllerProvider),
    destination: ref.read(lockReturnDestinationProvider),
  );
});

/// Preferences are hints, not proof that a wallet is absent or present.
class WalletRouteGuard {
  WalletRouteGuard({
    required this.repository,
    required this.storage,
    required this.isLocked,
    required this.destination,
  });

  final WalletRepository repository;
  final LocalStorageService storage;
  final bool Function() isLocked;
  final LockReturnDestination destination;

  static const setupRoutes = {
    RouteNames.onboarding,
    RouteNames.welcome,
    RouteNames.walletEntry,
    RouteNames.createWallet,
    RouteNames.importWallet,
  };

  Future<WalletProfile?> verifyProfile() async {
    final profile = await repository.loadWalletProfile();
    if (profile == null) return null;
    // Repair only non-sensitive navigation markers after verified storage.
    for (final key in [
      StorageKeys.walletCreated,
      StorageKeys.onboardingCompleted,
    ]) {
      if (!await storage.getBool(key)) {
        await storage.setBool(key, true);
        if (!await storage.getBool(key)) {
          throw const WalletStorageUnavailableException();
        }
      }
    }
    return profile;
  }

  Future<String> startupDestination() async {
    if (await verifyProfile() != null) return RouteNames.home;
    return await storage.getBool(StorageKeys.onboardingCompleted)
        ? RouteNames.walletEntry
        : RouteNames.onboarding;
  }

  Future<String?> redirect(String current) async {
    if (current == RouteNames.splash) return null;
    try {
      final profile = await verifyProfile();
      if (profile == null) {
        if (setupRoutes.contains(current)) return null;
        return await storage.getBool(StorageKeys.onboardingCompleted)
            ? RouteNames.walletEntry
            : RouteNames.onboarding;
      }
      // Read lock state AFTER storage awaits; a lifecycle lock may have arrived.
      if (isLocked()) {
        if (current == RouteNames.lock) return null;
        destination.remember(current);
        return RouteNames.lock;
      }
      if (current == RouteNames.lock) return destination.take();
      if (setupRoutes.contains(current)) return RouteNames.home;
      return null;
    } catch (_) {
      // Splash owns the retry UI; never enter setup on an uncertain read.
      return RouteNames.splash;
    }
  }
}
