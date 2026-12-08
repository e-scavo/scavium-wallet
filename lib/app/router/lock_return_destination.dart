import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scavium_wallet/app/router/route_names.dart';

final lockReturnDestinationProvider = Provider<LockReturnDestination>(
  (ref) => LockReturnDestination(),
);

/// Session-only, non-persistent destination for a completed PIN/biometric unlock.
/// Never re-enter a signing, send, recovery or mnemonic workflow automatically.
class LockReturnDestination {
  static const _returnable = {
    RouteNames.home,
    RouteNames.assets,
    RouteNames.history,
    RouteNames.settings,
    RouteNames.accounts,
    RouteNames.faucet,
    RouteNames.faucetOwner,
    RouteNames.receive,
  };

  String? _pending;

  void remember(String location) {
    // Be conservative: only explicit static routes, no query strings or extras.
    _pending = _returnable.contains(location) ? location : RouteNames.home;
  }

  String take() {
    final destination = _pending ?? RouteNames.home;
    _pending = null;
    return destination;
  }
}
