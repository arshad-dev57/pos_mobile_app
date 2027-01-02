import 'dart:io';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  final db = LocalDb.instance;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('full-sale-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    await db.setCompanyScope('test');
    await db.saveProductsCache([
      for (final name in ['Tea', 'Cake'])
        {
          'id': name,
          'name': name,
          'sku': name,
          'sellingPrice': 100,
          'stockQuantity': 10,
          if (name == 'Tea') ...{
            'salesUnitName': 'PACKS',
            'stockUnitName': 'PACKS',
            'units': [
              {'unitName': 'PIECES', 'conversionFactor': 0.1},
            ],
          },
        },
    ]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  testWidgets('Existing sale opens directly in the prefilled sale form', (
    t,
  ) async {
    await t.runAsync(() => db.savePosSettings({'saleEntryMode': 'mobile'}));
    await t.pumpWidget(
      const MaterialApp(
        home: SellScreen(
          embedded: false,
          editSale: {
            'id': 'sale-1',
            'invoiceNumber': 'INV-01',
            'customerId': 'c1',
            'customerName': 'Sample customer',
            'invoiceDetails':{'billingName':'Dispatch office','billingNumber':'03001234567'},
            'createdAt': '2026-12-27T12:00:00Z',
            'items': [
              {
                'productId': 'Tea',
                'productName': 'Tea',
                'quantity': 2,
                'unitPrice': 90,
              },
            ],
            'payments': [
              {'paymentMethod': 'Cash', 'amount': 180},
            ],
          },
        ),
      ),
    );
    await t.runAsync(() async {
      for (var i = 0; i < 60; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 6));
        await t.pump(const Duration(milliseconds: 50));
        if (find.text('Edit Sale').evaluate().isNotEmpty) break;
      }
    });
    expect(find.text('Edit Sale'), findsOneWidget);
    expect(find.text('Sample customer'), findsOneWidget);
    expect(find.text('Dispatch office'),findsOneWidget);
    expect(find.text('03001234567'),findsOneWidget);
    expect(find.text('#1  Tea'), findsOneWidget);
    expect(find.text('Subtotal  Rs 180.00'), findsOneWidget);
    expect(find.text('Add Items'), findsOneWidget);
    expect(find.text('Update Sale'), findsOneWidget);
    expect(find.text('Save & New'), findsNothing);
  });

  for (final w in [320.0, 800.0]) {
    testWidgets(
      'Start sale and switch modes with customer, item entry and totals at $w',
      (t) async {
        t.view.devicePixelRatio = 1;
        t.view.physicalSize = Size(w, 800);
        addTearDown(t.view.reset);
        Future<void> wait(String label) async {
          for (var i = 0; i < 60 && find.text(label).evaluate().isEmpty; i++) {
            await t.runAsync(
              () => Future<void>.delayed(const Duration(milliseconds: 6)),
            );
            await t.pump(const Duration(milliseconds: 50));
          }
          expect(find.text(label), findsOneWidget);
          await t.pumpAndSettle();
        }

        await t.runAsync(
          () => db.savePosSettings({
            'salePrintMode': 'report',
            'postSalePrintFlow': 'receipt',
          }),
        );
        await t.pumpWidget(
          const MaterialApp(
            home: SellScreen(
              embedded: false,
              initialCustomer: {
                'name': 'Sample customer',
                'id': 'c1',
                'accountBalance': 51.0,
              },
            ),
          ),
        );
        await wait('Browse');
        await t.tap(find.byTooltip('Settings'));
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(PopupMenuItem<String>, 'Full Sale'));
        await wait('Add Items');
        expect(find.text('Sample customer'), findsNWidgets(2));
        await t.enterText(find.byKey(const ValueKey('billing-name-Sample customer')),'Dispatch desk');
        await t.testTextInput.receiveAction(TextInputAction.done);
        await t.pumpAndSettle();
        expect(find.text('Rs 51.00'), findsOneWidget);
        await t.tap(find.text('Add Items'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField).first, 'tea');
        await wait('Tea');
        await t.tap(find.text('Tea'));
        await t.pumpAndSettle();
        final unitPicker = find.byType(DropdownButtonFormField<PosProduct>);
        await t.tap(unitPicker);
        await t.pumpAndSettle();
        expect(find.text('PIECES').hitTestable(), findsOneWidget);
        await t.tap(find.text('PACKS').hitTestable().last);
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextFormField).first, '2');
        await t.enterText(find.byType(TextFormField).at(1), '90');
        await t.enterText(find.byType(TextFormField).last, '5');
        await t.pump();
        expect(find.text('Rs 180.00'), findsOneWidget);
        await t.tap(find.text('Save & New').last);
        await wait('Cake');
        await t.tap(find.text('Cake'));
        await t.pumpAndSettle();
        await t.tap(find.text('Save').last);
        await t.pumpAndSettle();
        expect(find.text('#1  Tea'), findsOneWidget);
        expect(find.text('Dispatch desk'),findsOneWidget);
        expect(find.text('#2  Cake'), findsOneWidget);
        expect(find.text('Subtotal  Rs 280.00'), findsOneWidget);
        expect(find.text('Total Count'), findsOneWidget);
        await t.tap(find.byTooltip('Edit quantity and price').first);
        await t.pumpAndSettle();
        expect(find.text('Edit sale item'), findsOneWidget);
        expect(find.text('90'), findsOneWidget);
        await t.enterText(find.byType(TextFormField).first, '11');
        await t.tap(find.text('Save').last);
        await t.pumpAndSettle();
        expect(find.textContaining('Not enough stock'), findsOneWidget);
        await t.enterText(find.byType(TextFormField).first, '3');
        await t.tap(find.text('Save').last);
        await t.pumpAndSettle();
        expect(find.text('Subtotal  Rs 370.00'), findsOneWidget);
        await t.tap(find.byTooltip('Remove item').first);
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('Remove item').first);
        await t.pumpAndSettle();
        expect(find.text('Sample customer'), findsOneWidget);
        final saved = await t.runAsync(db.getPosSettings);
        expect(saved?['saleEntryMode'], 'full');
        await t.tap(find.byTooltip('Sale settings'));
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(PopupMenuItem<String>, 'Mobile POS'));
        await wait('Browse');
        expect(
          (await t.runAsync(db.getPosSettings))?['saleEntryMode'],
          'mobile',
        );
      },
    );
  }
}
