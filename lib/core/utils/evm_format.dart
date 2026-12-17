class EvmFormat {
  static String formatUnits(
    BigInt value,
    int decimals, {
    int? maxFractionDigits,
  }) {
    if (decimals == 0) return value.toString();

    final divisor = BigInt.from(10).pow(decimals);
    final whole = value ~/ divisor;
    final fraction = (value % divisor).toString().padLeft(decimals, '0');

    var trimmed = fraction;
    if (maxFractionDigits != null && trimmed.length > maxFractionDigits) {
      trimmed = trimmed.substring(0, maxFractionDigits);
    }
    trimmed = trimmed.replaceFirst(RegExp(r'0+$'), '');

    if (trimmed.isEmpty) {
      return whole.toString();
    }

    return '$whole.$trimmed';
  }

  static BigInt parseUnits(String value, int decimals) {
    if (decimals < 0 || decimals > 255) {
      throw ArgumentError('Invalid asset precision');
    }
    final normalized = value.trim().replaceAll(',', '.');
    if (!RegExp(r'^(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$').hasMatch(normalized)) {
      throw const FormatException('Invalid decimal amount');
    }
    final parts = normalized.split('.');
    final whole = parts[0].isEmpty ? '0' : parts[0];
    final fraction = parts.length > 1 ? parts[1] : '';
    if (fraction.length > decimals) {
      throw const FormatException('Too many decimal places');
    }
    final raw = BigInt.parse(whole + fraction.padRight(decimals, '0'));
    if (raw.bitLength > 256) {
      throw const FormatException('Amount exceeds uint256');
    }
    return raw;
  }
}
