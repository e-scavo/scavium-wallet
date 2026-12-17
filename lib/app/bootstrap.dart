import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/app.dart';
import 'package:scavium_wallet/core/security/windows_secure_storage_guard.dart';

void bootstrap() {
  runZonedGuarded(
    () async {
      // The binding and runApp MUST be initialized in the same Zone.
      WidgetsFlutterBinding.ensureInitialized();
      try {
        // Protect existing Windows DPAPI ciphertext before any plugin read.
        await WindowsSecureStorageGuard.ensureReady();
      } catch (_) {
        runApp(
          const MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Secure wallet storage could not be checked. '
                      'The application has not intentionally reset your wallet. '
                      'Do not recreate or reset your wallet. '
                      'Preserve the application data directory and restart '
                      'in the original Windows user session.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        return;
      }
      runApp(const ProviderScope(child: ScaviumWalletApp()));
    },
    (Object error, StackTrace stackTrace) {
      // Do not log raw platform exceptions: they may contain sensitive data.
      debugPrint(
        'A guarded SCAVIUM Wallet task failed: ${guardedFailureCategory(error)}.',
      );
    },
  );
}

/// Fixed categories only: never expose exception messages or stack traces.
String guardedFailureCategory(Object error) => switch (error) {
  MissingPluginException() => 'missing-plugin',
  PlatformException() => 'platform',
  UnsupportedError() => 'unsupported',
  TimeoutException() => 'timeout',
  StateError() => 'state',
  FlutterError() => 'flutter',
  _ => 'other',
};
