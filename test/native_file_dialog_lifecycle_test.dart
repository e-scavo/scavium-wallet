import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/core/security/app_lifecycle_guard.dart';
import 'package:scavium_wallet/core/security/native_file_dialog_guard.dart';
import 'package:scavium_wallet/features/lock/application/app_lock_state_controller.dart';

class _LifecycleProbe extends ConsumerStatefulWidget {
  const _LifecycleProbe({super.key});

  @override
  ConsumerState<_LifecycleProbe> createState() => _LifecycleProbeState();
}

class _LifecycleProbeState extends ConsumerState<_LifecycleProbe> {
  late final AppLifecycleGuard _lifecycle = AppLifecycleGuard(ref);

  void unlock() => ref.read(appLockStateControllerProvider.notifier).unlock();

  bool get locked => ref.read(appLockStateControllerProvider);

  NativeFileDialogGuard get dialog => ref.read(nativeFileDialogGuardProvider);

  void lifecycle(AppLifecycleState state) {
    _lifecycle.didChangeAppLifecycleState(state);
  }

  @override
  Widget build(BuildContext context) => Text(
    ref.watch(appLockStateControllerProvider) ? 'locked' : 'unlocked',
    textDirection: TextDirection.ltr,
  );
}

void main() {
  testWidgets('native artifact picker does not lock on inactive', (
    tester,
  ) async {
    final key = GlobalKey<_LifecycleProbeState>();
    await tester.pumpWidget(ProviderScope(child: _LifecycleProbe(key: key)));
    final probe = key.currentState!;
    probe.unlock();
    await tester.pump();

    final picker = Completer<void>();
    final waiting = probe.dialog.runDialog(() => picker.future);
    probe.lifecycle(AppLifecycleState.inactive);
    await tester.pump();
    expect(probe.locked, isFalse);
    expect(find.text('unlocked'), findsOneWidget);

    picker.complete();
    await waiting;
    expect(probe.dialog.permitsInactiveFocusLoss, isFalse);
    probe.lifecycle(AppLifecycleState.inactive);
    await tester.pump();
    expect(probe.locked, isTrue);
  });

  testWidgets('ordinary focus loss locks with no picker running', (
    tester,
  ) async {
    final key = GlobalKey<_LifecycleProbeState>();
    await tester.pumpWidget(ProviderScope(child: _LifecycleProbe(key: key)));
    final probe = key.currentState!;
    probe.unlock();
    probe.lifecycle(AppLifecycleState.inactive);
    expect(probe.locked, isTrue);
  });

  testWidgets('hidden state locks and revokes an ongoing picker exemption', (
    tester,
  ) async {
    final key = GlobalKey<_LifecycleProbeState>();
    await tester.pumpWidget(ProviderScope(child: _LifecycleProbe(key: key)));
    final probe = key.currentState!;
    probe.unlock();
    final picker = Completer<void>();
    final waiting = probe.dialog.runDialog(() => picker.future);
    probe.lifecycle(AppLifecycleState.hidden);
    expect(probe.locked, isTrue);
    expect(probe.dialog.permitsInactiveFocusLoss, isFalse);
    picker.complete();
    await waiting;
  });

  test(
    'picker scope is bounded, non-reentrant and released on cancel',
    () async {
      var now = DateTime.utc(2026, 12, 8);
      final gate = NativeFileDialogGuard(
        clock: () => now,
        maximumFocusExemption: const Duration(seconds: 20),
      );
      final picker = Completer<void>();
      final waiting = gate.runDialog(() => picker.future);
      expect(gate.permitsInactiveFocusLoss, isTrue);
      await expectLater(
        gate.runDialog(() async {}),
        throwsA(isA<StateError>()),
      );
      now = now.add(const Duration(seconds: 21));
      expect(gate.permitsInactiveFocusLoss, isFalse);
      picker.complete();
      await waiting;

      final cancelled = await gate.runDialog<String?>(() async => null);
      expect(cancelled, isNull);
      expect(gate.permitsInactiveFocusLoss, isFalse);
    },
  );

  test('picker timeout revokes the exemption even if Future hangs', () async {
    var timeoutCount = 0;
    final gate = NativeFileDialogGuard(
      maximumFocusExemption: const Duration(milliseconds: 20),
      onTimeout: () => timeoutCount++,
    );
    final picker = Completer<void>();
    final waiting = gate.runDialog(() => picker.future);
    expect(gate.permitsInactiveFocusLoss, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 45));
    expect(timeoutCount, 1);
    expect(gate.permitsInactiveFocusLoss, isFalse);
    picker.complete();
    await waiting;
  });

  test('native picker failure never leaves an exemption active', () async {
    final gate = NativeFileDialogGuard();
    await expectLater(
      gate.runDialog<void>(() async => throw StateError('cancelled')),
      throwsA(isA<StateError>()),
    );
    expect(gate.permitsInactiveFocusLoss, isFalse);
  });
}
