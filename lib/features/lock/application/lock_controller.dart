import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/router/wallet_route_guard.dart';
import 'package:scavium_wallet/core/services/wallet_storage_exception.dart';
import 'package:scavium_wallet/features/wallet/application/wallet_controller.dart';
import 'package:scavium_wallet/core/services/biometric_auth_service.dart';
import 'package:scavium_wallet/core/providers/service_providers.dart';
import 'package:scavium_wallet/features/wallet/data/wallet_repository_impl.dart';

final lockControllerProvider = AsyncNotifierProvider<LockController, bool>(
  LockController.new,
);

class LockController extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final repo = ref.read(walletRepositoryProvider);
    final profile = await repo.loadWalletProfile();
    return profile != null;
  }

  Future<bool> validatePin(String pin) async {
    final repo = ref.read(walletRepositoryProvider);
    if (!await repo.validatePin(pin)) return false;
    await _verifyUnlockedProfile();
    return true;
  }

  Future<void> _verifyUnlockedProfile() async {
    if (await ref.read(walletRouteGuardProvider).verifyProfile() == null) {
      throw const WalletStorageUnavailableException();
    }
    await ref.read(walletControllerProvider.notifier).refresh();
    if (ref.read(walletControllerProvider).requireValue == null) {
      throw const WalletStorageUnavailableException();
    }
  }

  Future<bool> tryBiometricUnlock() async {
    if (!BiometricAuthService.platformSupported) return false;
    final repo = ref.read(walletRepositoryProvider);
    final enabled = await repo.isBiometricEnabled();
    if (!enabled) return false;

    final bio = ref.read(biometricAuthProvider);
    if (!await bio.authenticate()) return false;
    await _verifyUnlockedProfile();
    return true;
  }
}
