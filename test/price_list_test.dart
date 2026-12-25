import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/price_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final db = LocalDb.instance;
  const products = [
    {'id': 'a', 'name': 'Tea', 'sku': 'T01', 'sellingPrice': 95},
    {'id': 'b', 'name': 'Milk', 'sku': 'M02', 'sellingPrice': 120},
  ];
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('price-selection-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    await db.setCompanyScope('shop');
    await db.saveProductsCache(products);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  testWidgets(
    'Prices keeps only added items per company and preserves catalog',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      addTearDown(tester.view.reset);
      Future<void> settle() async {
        for (var i = 0; i < 50; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 100));
          if (find.byType(LinearProgressIndicator).evaluate().isEmpty &&
              !tester.binding.hasScheduledFrame) {
            break;
          }
        }
      }

      Future<void> open() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(const MaterialApp(home: PriceListScreen()));
        await settle();
      }

      Future<void> tap(String text) async {
        await tester.tap(find.text(text));
        await settle();
      }

      await open();
      expect(find.text('Tea'), findsNothing);
      await tap('Add Items');
      await tester.enterText(find.byType(TextField), 'T01');
      await tester.pump();
      expect(find.text('Milk'), findsNothing);
      await tap('Tea');
      await tap('Save list (1)');
      await open();
      expect(find.text('Tea'), findsOneWidget);
      expect(find.text('Milk'), findsNothing);
      await tap('Tea');
      await tap('Add Items');
      await tap('Milk');
      await tap('Tea');
      await tap('Save list (1)');
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Tea'), findsNothing);
      expect(find.text('Print 1'), findsNothing);
      await tester.runAsync(() async {
        expect(await db.getProductsCache(), products);
        await db.setCompanyScope('other');
        await db.saveProductsCache(products);
      });
      await open();
      expect(find.text('Milk'), findsNothing);
    },
  );
}
