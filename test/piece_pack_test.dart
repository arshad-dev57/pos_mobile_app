import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/item_options.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const raw = {
    'id': 'soap',
    'name': 'Green Soap',
    'stockUnitName': 'Pcs',
    'salesUnitName': 'Pack',
    'salesConversionFactor': 12,
    'sellingPrice': 120,
    'stockQuantity': 15,
  };
  test('Packs and loose pieces use the same stock', () {
    expect(hasPieceSales(raw), isTrue);
    final piece = pieceSaleProduct(raw);
    expect(piece['sellingPrice'], 10);
    expect(hasPieceSales(piece), isFalse);
    expect(
      hasPieceSales({...raw, 'stockUnitName': 'g', 'salesUnitName': 'kg'}),
      isFalse,
    );
    final lines = [
      for (final p in [raw, piece])
        CartLine(
          id: p['salesUnitName'].toString(),
          productId: 'soap',
          name: 'Soap',
          qty: p == raw ? 1 : 3,
          unitPrice: (p['sellingPrice'] as num).toDouble(),
          productRaw: p,
        ),
    ];
    expect(lines.first.stockQuantity + lines.last.stockQuantity, 15);
    expect(lines.first.lineTotal + lines.last.lineTotal, 150);
    expect(
      PosDataService.stockChange(
        {'items': []},
        {
          'items': [
            for (final line in lines)
              {
                'productId': line.productId,
                'quantity': line.qty,
                'baseQuantity': line.stockQuantity,
              },
          ],
        },
      ),
      {'soap': -15},
    );
  });
  testWidgets('Enable piece and pack sales and set pack size', (tester) async {
    final o = ItemOptions();
    final price = TextEditingController(text: '10');
    addTearDown(o.dispose);
    addTearDown(price.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Form(child: ItemUnits(o, price))),
      ),
    );
    await tester.tap(find.text('Sell by piece and pack'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), '12');
    await tester.pump();
    expect(o.sale, 'Pack');
    expect(price.text, '120.00');
    expect(find.textContaining('Rs 10.00 / Pcs'), findsOneWidget);
  });
  testWidgets('New Sale allows leftover pieces after adding a pack', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1100, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final dir = Directory.systemTemp.createTempSync('pieces');
    messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
    addTearDown(() {
      messenger.setMockMethodCallHandler(channel, null);
      dir.deleteSync(recursive: true);
    });
    await tester.runAsync(() async {
      final db = LocalDb.instance;
      await db.setCompanyScope('packs');
      await db.savePosSettings({'salePrintMode': 'report'});
      await db.saveProductsCache([
        {...raw},
      ]);
      await tester.pumpWidget(
        const MaterialApp(home: SellScreen(embedded: false)),
      );
      for (
        var i = 0;
        i < 50 && find.text('Green Soap').evaluate().isEmpty;
        i++
      ) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    await tester.pumpAndSettle();
    await tester.tap(find.text('Green Soap').first);
    await tester.pumpAndSettle();
    expect(find.text('15 available'), findsOneWidget);
    await tester.tap(find.text('Sell by Pack'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Green Soap').first);
    await tester.pumpAndSettle();
    expect(find.text('3 available'), findsOneWidget);
    expect(
      tester
          .widget<ListTile>(find.widgetWithText(ListTile, 'Sell by Pack'))
          .enabled,
      isFalse,
    );
    await tester.tap(find.text('Sell by Pcs'));
    await tester.pumpAndSettle();
    expect(find.text('View Sale (2)'), findsOneWidget);
    await tester.tap(find.text('Green Soap').first);
    await tester.pumpAndSettle();
    expect(find.text('2 available'), findsOneWidget);
    await tester.tap(find.text('Sell by Pcs'));
    await tester.pumpAndSettle();
    expect(find.text('View Sale (2)'), findsOneWidget);
  });
}
