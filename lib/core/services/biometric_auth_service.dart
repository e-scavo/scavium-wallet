import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';

class BiometricAuthService {
  final LocalAuthentication _localAuthentication = LocalAuthentication();

  static bool get platformSupported =>
      !kIsWeb &&
      const {
        TargetPlatform.android,
        TargetPlatform.iOS,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }.contains(defaultTargetPlatform);

  Future<bool> isDeviceSupported() {
    if (!platformSupported) return Future.value(false);
    return _localAuthentication.isDeviceSupported();
  }

  Future<bool> canCheckBiometrics() {
    if (!platformSupported) return Future.value(false);
    return _localAuthentication.canCheckBiometrics;
  }

  Future<bool> authenticate() async {
    if (!platformSupported) return false;
    try {
      final supported = await isDeviceSupported();
      final canCheck = await canCheckBiometrics();

      if (!supported || !canCheck) {
        return false;
      }

      return await _localAuthentication.authenticate(
        localizedReason: 'Authenticate to unlock SCAVIUM Wallet',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
