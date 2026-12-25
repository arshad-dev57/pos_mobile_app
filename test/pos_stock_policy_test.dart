import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Tracked sales respect stock by default and can exceed it when enabled',
    () {
      final normal = PosStockPolicy.fromSettings({});
      const enabled = PosStockPolicy(allowNegative: true);
      for (final stock in [-3.0, 0.0, 2.0]) {
        expect(normal.saleLimit(stock, tracked: true), stock);
        expect(normal.saleLimit(stock, tracked: false), double.infinity);
        expect(enabled.saleLimit(stock, tracked: true), greaterThan(5));
        expect(enabled.adjustedQuantity(stock, -5), stock - 5);
      }
      expect(normal.adjustedQuantity(2, -5), 0);
      expect(normal.adjustedQuantity(-3, 1), -2);
      expect(normal.adjustedQuantity(-3, 4), 1);
    },
  );

  test(
    'Stock preference survives a rejected offline sale and stays scoped to its company',
    () async {
      final dir = await Directory.systemTemp.createTemp('sale-stock-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      final db = LocalDb.instance;
      final data = PosDataService.instance;
      Future<PosStockPolicy> read() async =>
          PosStockPolicy.fromSettings(await data.getPosSettings());
      await db.setCompanyScope('store-a');
      await data.savePosSettings({PosStockPolicy.key: true});
      final result = await data.completeSale({
        'total': 50,
        'items': [
          {'productId': 'test-item', 'quantity': 5, 'unitPrice': 10},
        ],
      }, stockPolicy: await read());
      expect(result.success, isFalse);
      expect(await db.getSalesQueue(), isEmpty);
      await db.setCompanyScope('store-b');
      expect((await read()).allowNegative, isFalse);
      await db.setCompanyScope('store-a');
      expect((await read()).allowNegative, isTrue);
      await data.savePosSettings({PosStockPolicy.key: false});
      expect((await read()).allowNegative, isFalse);
    },
  );
}
