import 'package:bisonstechs_pos_mobile/screens/invoice_checkout_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/additional_charges_screen.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Invoice totals and split credit payments reconcile', () {
    final d = InvoiceDraft(credit: true, discount: 20)
      ..taxRate = 5
      ..receivePartial = true
      ..received = 200
      ..secondMethod = 'Card'
      ..secondAmount = 40;
    d.charges.addAll({'shipping': 20, 'packaging': 10, 'adjustment': -4});
    expect(d.total(400), 425);
    expect(d.due(400), 225);
    expect(d.payments(400).map((p) => p['amount']), [160, 40, 225]);
    final sale = SalePrintService.instance.saleFromMap({
      'deviceInfo': {'additionalCharges': d.charges},
      'grandTotal': 425,
      'paidAmount': 200,
    });
    expect(sale.charges, d.charges);
    expect(sale.amountPaid, 200);
  });
  testWidgets(
    'Only enabled charges appear and partial receipt updates balance',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      addTearDown(tester.view.reset);
      final draft = InvoiceDraft(credit: true, discount: 0);
      bool? saved;
      double? editedPrice;
      await tester.pumpWidget(
        MaterialApp(
          home: InvoiceCheckoutScreen(
            draft: draft,
            subtotal: 400,
            onPrice: (i, price) => editedPrice = price,
            invoiceNumber: 'INV000001',
            flags: const {'shipping': true, 'adjustment': true},
            items: const [
              {
                'name': 'Airpods',
                'quantity': 2,
                'unitPrice': 200,
                'lineTotal': 400,
              },
            ],
            taxEnabled: false,
            customer: 'Test customer',
            onCustomer: (_, _) {},
            canConfigure: true,
            onSubmit: (another) async {
              saved = another;
            },
          ),
        ),
      );
      await tester.tap(find.text('2 × Rs 200.00'));
      await tester.pumpAndSettle();
      final priceField = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(priceField, '-1');
      await tester.tap(find.text('Update price'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid price'), findsOneWidget);
      await tester.enterText(priceField, '179.50');
      await tester.tap(find.text('Update price'));
      await tester.pumpAndSettle();
      expect(editedPrice, 179.5);
      expect(find.text('Packaging'), findsNothing);
      expect(find.text('Shipping'), findsOneWidget);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '20');
      await tester.enterText(fields.at(2), '-5');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.enterText(fields.at(3), '100');
      await tester.pump();
      expect(find.text('Rs 315.00'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(saved, false);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('All three switches are saved together once', (tester) async {
    final saves = <Map<String, bool>>[];
    await tester.pumpWidget(
      MaterialApp(
        home: AdditionalChargesScreen(
          initial: const {
            'shipping': false,
            'packaging': false,
            'adjustment': false,
          },
          save: (v) async {
            saves.add(v);
          },
        ),
      ),
    );
    await tester.tap(find.text('Shipping'));
    await tester.pump();
    await tester.tap(find.text('Packaging'));
    await tester.pump();
    expect(saves, isEmpty);
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(saves.single, {
      'shipping': true,
      'packaging': true,
      'adjustment': false,
    });
  });
}
