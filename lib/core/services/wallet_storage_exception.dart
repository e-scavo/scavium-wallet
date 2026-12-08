/// No underlying platform exception or potentially sensitive storage contents
/// are surfaced to the UI or telemetry.
class WalletStorageUnavailableException implements Exception {
  const WalletStorageUnavailableException();

  @override
  String toString() =>
      'Protected wallet storage is unavailable or inconsistent. No data was intentionally reset.';
}
