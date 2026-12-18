import 'package:flutter_riverpod/flutter_riverpod.dart';

final appLockStateControllerProvider =
    NotifierProvider<AppLockStateController, bool>(AppLockStateController.new);

class AppLockStateController extends Notifier<bool> {
  int _lockRevision = 0;
  int get lockRevision => _lockRevision;

  @override
  bool build() => true;

  void lock() {
    _lockRevision++;
    state = true;
  }

  void unlock() {
    state = false;
  }

  void forceUnlockedForFreshWallet() {
    state = false;
  }
}
