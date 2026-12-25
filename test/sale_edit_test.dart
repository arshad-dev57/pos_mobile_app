import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final db = LocalDb.instance;
  final sale = <String, dynamic>{
    'id': 'local-11',
    'invoiceNumber': 'INV11',
    'createdAt': '2026-12-10T11:44:00',
    'customerName': 'Ali',
    'customerId': 'customer-1',
    'customerPhone': '03001234567',
    'grandTotal': 210,
    'discountTotal': 10,
    'taxTotal': 19,
    'additionalCharges': {'shipping': 1},
    'notes': 'Original note',
    'payments': [
      {'paymentMethod': 'Cash', 'amount': 110},
      {'paymentMethod': 'Credit', 'amount': 100},
    ],
    'balanceDue': 100,
    'paidAmount': 110,
    'items': [
      {
        'productId': 'tea',
        'productName': 'Tea',
        'quantity': 2,
        'unitPrice': 100,
        'conversionFactor': 3,
      },
    ],
  };
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('sale-edit-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    await db.setCompanyScope('edit-test');
    await db.saveSalesQueue([sale]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  test(
    'only stock difference is applied including conversions and removed lines',
    () {
      expect(
        PosDataService.stockChange(sale, {
          'items': [
            {'productId': 'tea', 'quantity': 3, 'conversionFactor': 3},
          ],
        }),
        {'tea': -3},
      );
      expect(
        PosDataService.stockChange(sale, {
          'items': [
            {'productId': 'coffee', 'quantity': 1},
          ],
        }),
        {'tea': 6, 'coffee': -1},
      );
    },
  );
  testWidgets(
    'edit saved invoice in receipt mode without creating another invoice',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SellScreen(embedded: false, editSale: sale),
                  ),
                ),
                child: const Text('Register'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Register'));
      Future<void> waitFor(String label) async {
        for (int i = 0; i < 100 && find.text(label).evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        expect(find.text(label), findsOneWidget);
        await tester.pumpAndSettle();
      }

      await waitFor('Update Sale');
      expect(find.text('Save & New'), findsNothing);
      expect(find.text('INV11'), findsOneWidget);
      await tester.tap(find.text('Add Items'));
      await waitFor('View Sale (1)');
      await tester.tap(find.text('View Sale (1)'));
      await waitFor('Update Sale');
      await tester.tap(find.byTooltip('Edit quantity and price'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(TextField),
            )
            .last,
        '3',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update item'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Original note'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Original note'),
        'Updated note',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update Sale'));
      await tester.pump();
      await waitFor('Register');
      final rows = await tester.runAsync(db.getSalesQueue);
      final updated = rows!.single;
      for (final key in [
        'id',
        'invoiceNumber',
        'createdAt',
        'customerName',
        'customerPhone',

        'discountTotal',

        'paidAmount',
      ]) {
        expect(updated[key], sale[key], reason: key);
      }
      expect(updated['items'].single['quantity'], 3);
      expect(updated['taxTotal'], 29);
      expect(updated['grandTotal'], 320);
      expect(updated['balanceDue'], 210);
      expect(updated['notes'], 'Updated note');
      expect(updated['additionalCharges']['shipping'], 1);
    },
  );
  test('reject stale edits', () async {
    final result = await PosDataService.instance.updateSale(
      {...sale, 'editedAt': 'obsolete'},
      sale,
      stockPolicy: const PosStockPolicy(),
    );
    expect(result.success, false);
  });
}
