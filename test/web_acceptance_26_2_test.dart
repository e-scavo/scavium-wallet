import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:scavium_wallet/app/bootstrap.dart';
import 'package:scavium_wallet/features/faucet/domain/faucet_claim_admission.dart';
import 'package:scavium_wallet/app/theme/app_theme.dart';
import 'package:scavium_wallet/core/security/screenshot_guard.dart';
import 'package:scavium_wallet/core/services/biometric_auth_service.dart';
import 'package:scavium_wallet/shared/widgets/scavium_scaffold.dart';
import 'package:scavium_wallet/shared/widgets/section_title.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    testWidgets('section heading follows ${theme.brightness}', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: SectionTitle(title: 'Title', subtitle: 'Subtitle'),
          ),
        ),
      );
      expect(
        tester.widget<Text>(find.text('Title')).style?.color,
        theme.colorScheme.onSurface,
      );
      expect(
        tester.widget<Text>(find.text('Subtitle')).style?.color,
        theme.colorScheme.onSurfaceVariant,
      );
    });
  }
  testWidgets('bounded layout preserves height and mobile width', (
    tester,
  ) async {
    const key = Key('content');
    for (final width in [1400.0, 360.0]) {
      await tester.binding.setSurfaceSize(Size(width, 800));
      await tester.pumpWidget(
        const MaterialApp(
          home: ScaviumScaffold(
            maxContentWidth: 680,
            child: SizedBox.expand(key: key),
          ),
        ),
      );
      expect(
        tester.getSize(find.byKey(key)),
        Size(width > 680 ? 680 : width, 800),
      );
    }
    await tester.binding.setSurfaceSize(null);
  });
  test(
    'unsupported biometric platform fails closed without plugin call',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      try {
        expect(BiometricAuthService.platformSupported, false);
        final service = BiometricAuthService();
        expect(await service.isDeviceSupported(), false);
        expect(await service.canCheckBiometrics(), false);
        expect(await service.authenticate(), false);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    },
  );
  test('browser screenshot guard never calls native platform', () async {
    await ScreenshotGuard.enableProtection();
    await ScreenshotGuard.disableProtection();
    expect(BiometricAuthService.platformSupported, false);
  }, skip: !kIsWeb);
  test('only valid public Turnstile site keys are accepted', () {
    Map<String, dynamic> data(String provider, Object? key) => {
      'chain_id': 1987374788,
      'captcha_provider': provider,
      'captcha_site_key': key,
    };
    expect(
      FaucetClaimAdmission.fromJson(
        data('turnstile', '0xPUBLIC-key'),
      ).captchaSiteKey,
      '0xPUBLIC-key',
    );
    expect(
      FaucetClaimAdmission.fromJson(
        data('hcaptcha', '0xPUBLIC-key'),
      ).captchaSiteKey,
      isNull,
    );
    expect(
      FaucetClaimAdmission.fromJson(
        data('turnstile', 'https://evil.invalid'),
      ).captchaSiteKey,
      isNull,
    );
    expect(
      FaucetClaimAdmission.fromJson(data('turnstile', null)).captchaSiteKey,
      isNull,
    );
  });
  test('guarded task diagnostic never contains private exception data', () {
    expect(
      guardedFailureCategory(PlatformException(code: 'key=secret')),
      'platform',
    );
    expect(
      guardedFailureCategory(UnsupportedError('private key')),
      'unsupported',
    );
    expect(guardedFailureCategory(Exception('secret')), 'other');
  });
}
