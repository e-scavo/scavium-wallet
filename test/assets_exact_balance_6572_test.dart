import 'package:flutter_test/flutter_test.dart';
import 'package:scavium_wallet/features/assets/application/assets_controller.dart';
import 'package:scavium_wallet/features/assets/domain/asset_item.dart';
import 'package:scavium_wallet/features/assets/domain/asset_kind.dart';

void main() {
  test('portfolio preserves 18 decimal precision and huge supply', () {
    expect(formatAssetUnits(BigInt.one, 18), '0.000000000000000001');
    expect(
      formatAssetUnits(BigInt.parse('900719925474099312345678901234'), 18),
      '900719925474.099312345678901234',
    );
    expect(
      formatAssetUnits(BigInt.from(10).pow(18), 18, minimumFraction: 6),
      '1.000000',
    );
    expect(formatAssetUnits(BigInt.zero, 18), '0');
  });
  test('stale asset retains last known raw balance explicitly', () {
    final item = AssetItem(
      kind: AssetKind.erc20,
      title: 'Fixture',
      symbol: 'FIX',
      contractAddress: '0x1111111111111111111111111111111111111111',
      decimals: 18,
      rawBalance: BigInt.one,
      displayBalance: '0.000000000000000001',
    );
    final stale = item.asStale();
    expect(item.stale, isFalse);
    expect(stale.stale, isTrue);
    expect(stale.rawBalance, item.rawBalance);
    expect(stale.displayBalance, item.displayBalance);
  });
}
