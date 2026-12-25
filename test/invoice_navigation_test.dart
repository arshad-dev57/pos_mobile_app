import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('invoice-navigation-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    final db = LocalDb.instance;
    await db.setCompanyScope('test');
    await db.savePosSettings({
      'salePrintMode': 'report',
      'postSalePrintFlow': 'receipt',
    });
    await db.saveProductsCache([
      for (final name in ['Tea', 'Cake'])
        {'id': name, 'name': name, 'sellingPrice': 100, 'stockQuantity': 10},
    ]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  for (final width in [360.0, 1024.0]) {
    testWidgets('Invoice opens from View Sale at $width', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      Future<void> waitFor(String label) async {
        for (var i = 0; i < 60 && find.text(label).evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 5)),
          );
          await tester.pump(const Duration(milliseconds: 20));
        }
        expect(find.text(label), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.byType(TabBar, skipOffstage: false), findsNothing);
        expect(find.textContaining('Cart', skipOffstage: false), findsNothing);
      }

      await tester.pumpWidget(
        const MaterialApp(home: SellScreen(embedded: false)),
      );
      await waitFor('Tea');
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.add_circle_outline), findsWidgets);
      await tester.tap(find.byTooltip('Card view'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('List view'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tea'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('View Sale ('));
      await waitFor('Sale');
      expect(find.textContaining('#1  Tea'), findsOneWidget);
      await tester.tap(find.text('Add Items'));
      await tester.pumpAndSettle();
      await waitFor('Cake');
      await tester.tap(find.text('Cake'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('View Sale ('));
      await waitFor('Sale');
      expect(find.textContaining('#1  Tea'), findsOneWidget);
      expect(find.textContaining('#2  Cake'), findsOneWidget);
      await tester.tap(find.byTooltip('Remove item').last);
      await tester.pumpAndSettle();
      expect(find.textContaining('#2  Cake'), findsNothing);
      await tester.tap(find.byTooltip('Edit quantity and price'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('2 Pcs'));
      await tester.tap(find.text('Update item'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Subtotal  Rs 200.00'), findsOneWidget);
    });
  }
}
