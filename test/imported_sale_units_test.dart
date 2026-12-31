import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'a pack-based import can sell individual pieces using the same stock',
    () {
      final pack = <String, dynamic>{
        'stockUnitName': 'Pack',
        'salesUnitName': 'Pack',
        'salesConversionFactor': 1,
        'sellingPrice': 120,
        'units': [
          {'unitName': 'Pack', 'conversionFactor': 1},
          {'id': 'piece', 'unitName': 'Pcs', 'conversionFactor': 1 / 12},
          {'unitName': 'Archived', 'conversionFactor': 1, 'isActive': false},
        ],
      };
      final piece = alternateSaleUnits(pack).single;
      expect(piece['productUnitId'], 'piece');
      expect(piece['sellingPrice'], 10);
      expect(piece['stockUnitName'], 'Pack');
      expect(sellableStockQty(piece, 4), closeTo(48, 1e-9));
      expect(6 * salesConversionFactor(piece), closeTo(.5, 1e-9));
    },
  );
  test(
    'Units shows raw, distinct equations in the pack and piece direction',
    () {
      final pack = <String, dynamic>{
        'stockUnitName': 'Pack',
        'units': [
          {'unitName': 'Pcs', 'conversionFactor': 1 / 12},
        ],
      };
      final bag = <String, dynamic>{
        'stockUnitName': 'Bag',
        'units': [
          {'unitName': 'Pcs', 'conversionFactor': 1 / 11},
        ],
      };
      expect(catalogUnitEquations([pack, bag, pack]), [
        '1 Bag',
        '1 Bag = 11 Pcs',
        '1 Pack',
        '1 Pack = 12 Pcs',
      ]);
    },
  );
}
