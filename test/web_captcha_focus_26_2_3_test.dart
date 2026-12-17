import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/security/app_lifecycle_guard.dart';
import 'package:scavium_wallet/features/faucet/presentation/web_captcha_bridge.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

class _Probe extends ConsumerStatefulWidget {
  const _Probe({super.key});
  @override
  ConsumerState<_Probe> createState() => _ProbeState();
}

class _ProbeState extends ConsumerState<_Probe> {
  WebCaptchaFocusState focus = WebCaptchaFocusState.none;
  DateTime now = DateTime.utc(2026, 12, 17);
  late final guard = AppLifecycleGuard(
    ref,
    allowsScreenshotFocusGrace: () => false,
    captchaFocus: () => focus,
    clock: () => now,
  );

  void lifecycle(AppLifecycleState state) =>
      guard.didChangeAppLifecycleState(state);
  void unlock() => ref.read(appLockStateControllerProvider.notifier).unlock();
  bool get locked => ref.read(appLockStateControllerProvider);
  Future<void> advance(WidgetTester tester, Duration time) async {
    now = now.add(time);
    await tester.pump(time);
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: Text(
      ref.watch(appLockStateControllerProvider) ? 'locked' : 'unlocked',
    ),
  );
  @override
  void dispose() {
    guard.dispose();
    super.dispose();
  }
}

Future<_ProbeState> _fixture(WidgetTester tester) async {
  final key = GlobalKey<_ProbeState>();
  await tester.pumpWidget(ProviderScope(child: _Probe(key: key)));
  final p = key.currentState!;
  p.unlock();
  return p;
}

void main() {
  testWidgets('blur precedes iframe focus; local return resumes without PIN', (
    tester,
  ) async {
    final p = await _fixture(tester);
    p.focus = WebCaptchaFocusState.pending;
    p.lifecycle(AppLifecycleState.inactive);
    await p.advance(tester, const Duration(milliseconds: 100));
    expect(p.locked, false);
    p.focus = WebCaptchaFocusState.owned;
    await p.advance(tester, const Duration(seconds: 1));
    expect(p.locked, false);
    p.focus = WebCaptchaFocusState.returning;
    await p.advance(tester, const Duration(milliseconds: 100));
    expect(p.locked, false);
    p.lifecycle(AppLifecycleState.resumed);
    p.focus = WebCaptchaFocusState.none;
    await p.advance(tester, const Duration(seconds: 2));
    expect(p.locked, false);
    p.lifecycle(AppLifecycleState.inactive);
    expect(p.locked, true);
  });
  testWidgets(
    'unproven foreground locks; duplicate inactive cannot extend grace',
    (tester) async {
      final p = await _fixture(tester);
      p.focus = WebCaptchaFocusState.pending;
      p.lifecycle(AppLifecycleState.inactive);
      await p.advance(tester, const Duration(milliseconds: 200));
      expect(p.locked, false);
      p.lifecycle(AppLifecycleState.inactive);
      await p.advance(tester, const Duration(milliseconds: 100));
      expect(p.locked, true);
    },
  );
  testWidgets('actual focus loss during interaction locks after short probe', (
    tester,
  ) async {
    final p = await _fixture(tester);
    p.focus = WebCaptchaFocusState.owned;
    p.lifecycle(AppLifecycleState.inactive);
    p.focus = WebCaptchaFocusState.pending;
    await p.advance(tester, const Duration(milliseconds: 50));
    await p.advance(tester, const Duration(milliseconds: 300));
    expect(p.locked, true);
  });
  testWidgets('return lease disappearing before resume locks', (tester) async {
    final p = await _fixture(tester);
    p.focus = WebCaptchaFocusState.returning;
    p.lifecycle(AppLifecycleState.inactive);
    p.focus = WebCaptchaFocusState.none;
    await p.advance(tester, const Duration(milliseconds: 50));
    expect(p.locked, true);
  });
  for (final state in [
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.detached,
  ]) {
    testWidgets('$state locks immediately even in owned iframe', (
      tester,
    ) async {
      final p = await _fixture(tester);
      p.focus = WebCaptchaFocusState.owned;
      p.lifecycle(AppLifecycleState.inactive);
      expect(p.locked, false);
      p.lifecycle(state);
      expect(p.locked, true);
    });
  }
  testWidgets('absolute CAPTCHA deadline cannot extend indefinitely', (
    tester,
  ) async {
    final p = await _fixture(tester);
    p.focus = WebCaptchaFocusState.owned;
    p.lifecycle(AppLifecycleState.inactive);
    await p.advance(tester, const Duration(minutes: 2));
    expect(p.locked, true);
  });
}
