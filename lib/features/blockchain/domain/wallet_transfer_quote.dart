/// Exact reviewed legacy-fee transaction, never an authorization by itself.
class WalletTransferQuote {
  final String owner, recipient;
  final String? contract;
  final int chainId;
  final BigInt amount, gas, price, nativeBalance, assetBalance;
  const WalletTransferQuote({
    required this.owner,
    required this.recipient,
    required this.contract,
    required this.chainId,
    required this.amount,
    required this.gas,
    required this.price,
    required this.nativeBalance,
    required this.assetBalance,
  });
  BigInt get fee => gas * price;
  BigInt get nativeCost => fee + (contract == null ? amount : BigInt.zero);
  bool get valid =>
      amount > BigInt.zero &&
      amount.bitLength <= 256 &&
      gas >= BigInt.from(21000) &&
      gas <= BigInt.from(8000000) &&
      price > BigInt.zero &&
      price.bitLength <= 256 &&
      amount <= assetBalance &&
      nativeCost <= nativeBalance;
  bool sameTransfer(WalletTransferQuote other) =>
      owner.toLowerCase() == other.owner.toLowerCase() &&
      recipient.toLowerCase() == other.recipient.toLowerCase() &&
      contract?.toLowerCase() == other.contract?.toLowerCase() &&
      chainId == other.chainId &&
      amount == other.amount;
  bool covers(WalletTransferQuote fresh) =>
      valid &&
      fresh.valid &&
      sameTransfer(fresh) &&
      gas >= fresh.gas &&
      price == fresh.price &&
      nativeCost <= fresh.nativeBalance;
}

/// Never estimate a transfer spending the whole native balance. For a
/// variable-cost recipient, reduce monotonically, or fail closed.
Future<({BigInt amount, BigInt gas})> calculateTransferAmount({
  required BigInt nativeBalance,
  required BigInt assetBalance,
  required BigInt price,
  required bool native,
  required BigInt? requested,
  required Future<BigInt> Function(BigInt amount) estimate,
}) async {
  if (price <= BigInt.zero ||
      nativeBalance.isNegative ||
      assetBalance.isNegative) {
    throw StateError('Invalid balance or gas price');
  }
  final intrinsic = BigInt.from(21000) * price;
  var amount = requested ?? (native ? nativeBalance - intrinsic : assetBalance);
  for (var i = 0; i < 8; i++) {
    if (amount <= BigInt.zero ||
        amount.bitLength > 256 ||
        amount > assetBalance ||
        intrinsic + (native ? amount : BigInt.zero) > nativeBalance) {
      throw StateError('Saldo insuficiente para monto + comisión');
    }
    final gas = await estimate(amount);
    if (gas < BigInt.from(21000) || gas > BigInt.from(8000000)) {
      throw StateError('Invalid gas estimate');
    }
    final cost = gas * price;
    if (cost + (native ? amount : BigInt.zero) <= nativeBalance) {
      return (amount: amount, gas: gas);
    }
    if (requested != null || !native) {
      throw StateError('Saldo insuficiente para monto + comisión');
    }
    amount = nativeBalance - cost;
  }
  throw StateError('Gas estimate did not converge; enter a smaller amount');
}
