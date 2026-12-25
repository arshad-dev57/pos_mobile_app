import 'package:bisonstechs_pos_mobile/widgets/item_options.dart';
import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Unit conversion uses company rate first, including inverse', () {
    const units = [
      {
        'code': 'BOX',
        'factors': {'PCS': 24, 'OTHER': 0},
      },
    ];
    expect(companyUnitRatio(units, 'Pcs', 'Box'), 24);
    expect(companyUnitRatio(units, 'BOX', 'PCS'), 1 / 24);
    expect(unitRatio('Pcs', 'Box'), isNull);
    expect(unitRatio('Kg', 'g'), .001);
    expect(unitRatio('ml', 'Litre'), 1000);
    expect(unitRatio('Pcs', 'Dozen'), 12);
    final o = ItemOptions(
      stock: 'Pcs',
      sale: 'Box',
      factor: 24,
      code: '0012',
      qrCode: 'scan-A',
    );
    expect(sellableStockQty(o.fields, 48), 2);
    expect(o.fields['barcode'], '0012');
    expect(o.fields['qrCode'], 'scan-A');
    o.dispose();
  });
  testWidgets(
    'Converting prices and changing pack size does not compound the conversion',
    (tester) async {
      final options = ItemOptions();
      final price = TextEditingController(text: '10');
      addTearDown(options.dispose);
      addTearDown(price.dispose);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ItemUnits(options, price))),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('false-Pcs')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dozen').last);
      await tester.pumpAndSettle();
      expect(price.text, '120.00');
      await tester.enterText(find.byType(TextFormField), '24');
      await tester.pump();
      expect(price.text, '240.00');
      expect(options.fields['salesConversionFactor'], 24);
    },
  );
}
