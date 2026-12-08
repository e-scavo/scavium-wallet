import 'package:scavium_wallet/app/router/route_names.dart';

/// Only non-secret views may briefly ignore a Windows focus loss caused by
/// an OS screenshot overlay. Inactive is ambiguous: a real app switch still
/// locks when the bounded grace expires; background always locks immediately.
/// No opt-out exists for PIN, backup phrases, signing or sensitive workflows.
class TransientFocusPolicy {
  const TransientFocusPolicy._();

  static bool permitsShortFocusLoss(String path) => const {
    RouteNames.home,
    RouteNames.assets,
    RouteNames.history,
    RouteNames.faucet,
    RouteNames.faucetOwner,
  }.contains(path);
}
