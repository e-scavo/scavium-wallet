import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/app/router/lock_return_destination.dart';
import 'package:scavium_wallet/app/router/route_names.dart';
import 'package:scavium_wallet/core/security/app_lifecycle_guard.dart';
import 'package:scavium_wallet/core/security/transient_focus_policy.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

class _FocusProbe extends ConsumerStatefulWidget {
  const _FocusProbe({super.key, required this.permitShortFocusLoss});
  final bool permitShortFocusLoss;
  @override
  ConsumerState<_FocusProbe> createState() => _FocusProbeState();
}

class _FocusProbeState extends ConsumerState<_FocusProbe> {
  late final AppLifecycleGuard guard = AppLifecycleGuard(
    ref,
    allowsScreenshotFocusGrace: () => widget.permitShortFocusLoss,
    focusGrace: const Duration(seconds: 2),
  );
  void lifecycle(AppLifecycleState state) =>
      guard.didChangeAppLifecycleState(state);
  void unlock() => ref.read(appLockStateControllerProvider.notifier).unlock();
  bool get locked => ref.read(appLockStateControllerProvider);
  @override
  void dispose() {
    guard.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(
    ref.watch(appLockStateControllerProvider) ? 'locked' : 'unlocked',
    textDirection: TextDirection.ltr,
  );
}

void main() {
  test(
    'only read-only/non-secret routes receive transient screenshot grace',
    () {
      expect(
        TransientFocusPolicy.permitsShortFocusLoss(RouteNames.faucetOwner),
        true,
      );
      expect(TransientFocusPolicy.permitsShortFocusLoss(RouteNames.home), true);
      for (final sensitive in [
        RouteNames.lock,
        RouteNames.signing,
        RouteNames.send,
        RouteNames.importWallet,
        RouteNames.backupMnemonic,
        RouteNames.confirmMnemonic,
        RouteNames.settings,
        '/unknown',
      ]) {
        expect(TransientFocusPolicy.permitsShortFocusLoss(sensitive), false);
      }
    },
  );
  test(
    'PIN return is session-only and refuses to resume sensitive workflow',
    () {
      final intent = LockReturnDestination();
      intent.remember(RouteNames.faucetOwner);
      expect(intent.take(), RouteNames.faucetOwner);
      expect(intent.take(), RouteNames.home);
      for (final sensitive in [
        RouteNames.send,
        RouteNames.signing,
        RouteNames.backupMnemonic,
        '/unknown',
      ]) {
        intent.remember(sensitive);
        expect(intent.take(), RouteNames.home);
      }
    },
  );
  testWidgets('short screenshot focus loss can resume without PIN', (
    tester,
  ) async {
    final key = GlobalKey<_FocusProbeState>();
    await tester.pumpWidget(
      ProviderScope(child: _FocusProbe(key: key, permitShortFocusLoss: true)),
    );
    key.currentState!.unlock();
    key.currentState!.lifecycle(AppLifecycleState.inactive);
    await tester.pump(const Duration(milliseconds: 600));
    expect(key.currentState!.locked, false);
    key.currentState!.lifecycle(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 3));
    expect(key.currentState!.locked, false);
  });
  testWidgets('long app switch, hidden and sensitive routes still lock', (
    tester,
  ) async {
    final key = GlobalKey<_FocusProbeState>();
    await tester.pumpWidget(
      ProviderScope(child: _FocusProbe(key: key, permitShortFocusLoss: true)),
    );
    key.currentState!.unlock();
    key.currentState!.lifecycle(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 3));
    expect(key.currentState!.locked, true);
    key.currentState!.unlock();
    key.currentState!.lifecycle(AppLifecycleState.hidden);
    expect(key.currentState!.locked, true);
  });
  testWidgets('sensitive views lock on first inactive event', (tester) async {
    final key = GlobalKey<_FocusProbeState>();
    await tester.pumpWidget(
      ProviderScope(child: _FocusProbe(key: key, permitShortFocusLoss: false)),
    );
    key.currentState!.unlock();
    key.currentState!.lifecycle(AppLifecycleState.inactive);
    expect(key.currentState!.locked, true);
  });
}
