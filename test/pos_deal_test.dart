import 'dart:io';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/models/pos_deal.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const deal = PosDeal(
  id: 'deal-1',
  number: '1',
  name: '',
  priceCents: 110000,
  items: [
    DealItem(productId: 'tikka', quantity: 1),
    DealItem(productId: 'paratha', quantity: 2),
    DealItem(productId: 'drink', quantity: 1),
  ],
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'deal price allocation preserves the exact price and product quantities',
    () {
      final weighted = deal.allocatePrice([675, 145, 130]);
      final unweighted = deal.allocatePrice([0, 0, 0]);
      expect(weighted.fold(0, (sum, cents) => sum + cents), 110000);
      expect(unweighted, [36667, 36666, 36667]);
      final restored = PosDeal.fromJson(deal.toJson())!;
      expect(restored.label, 'Deal 1');
      expect(restored.items.map((item) => item.quantity), [1, 2, 1]);
    },
  );

  test('deals persist only in the active company', () async {
    final directory = await Directory.systemTemp.createTemp('pos-deal-test-');
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => directory.path);
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      await directory.delete(recursive: true);
    });
    final db = LocalDb.instance;
    await db.setCompanyScope('restaurant-a');
    await db.saveDeals([deal]);
    await db.setCompanyScope('restaurant-b');
    expect(await db.getDeals(), isEmpty);
    await db.setCompanyScope('restaurant-a');
    expect((await db.getDeals()).single.toJson(), deal.toJson());
  });

  test(
    'held items preserve deal identity, real product ID, and exact line total',
    () {
      final reference = DealSaleReference(
        groupId: 'cart-1',
        dealId: deal.id,
        number: deal.number,
        name: deal.name,
      );
      final held = HeldItem.fromMap({
        'name': 'Paratha',
        'sku': 'SKU-8',
        'productId': 'paratha',
        'quantity': 3,
        'unitPrice': 11.666666,
        'total': 35.0,
        'deal': reference.toJson(),
      });
      expect(held.productId, 'paratha');
      expect(held.deal?.label, 'Deal 1');
      expect(held.lineTotal, 35.0);
      expect(
        HeldItem.fromMap({'name': 'Old item', 'unitPrice': 2}).lineTotal,
        2.0,
      );
    },
  );
}
