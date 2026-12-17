class EvmAmounts {
  static bool isPositiveDecimal(String value) {
    final normalized = value.trim().replaceAll(',', '.');
    return RegExp(r'^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$').hasMatch(normalized) &&
        RegExp(r'[1-9]').hasMatch(normalized);
  }

  static bool hasTooManyDecimals(String value, int decimals) {
    final normalized = value.trim().replaceAll(',', '.');
    final parts = normalized.split('.');
    if (parts.length < 2) return false;
    return parts[1].length > decimals;
  }
}
