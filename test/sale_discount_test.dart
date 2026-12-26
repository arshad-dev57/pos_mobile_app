import 'package:bisonstechs_pos_mobile/screens/invoice_checkout_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:bisonstechs_pos_mobile/widgets/sale_discount_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('fixed discounts stay per line and percent follows quantity', () {
    final line = CartLine(
      id: 'a',
      productId: 'a',
      name: 'Pen',
      qty: 2,
      unitPrice: 100,
    );
    line.discount = const SaleDiscount(25, percent: false);
    expect(line.lineTotal, 175);
    expect(line.discountPct, 12.5);
    line.applyQtyPricing(4);
    expect(line.lineTotal, 375);
    expect(line.discountPct, 6.25);
    line.discount = const SaleDiscount(10);
    expect(line.lineTotal, 360);
    line.applyQtyPricing(2);
    expect(line.lineTotal, 180);
  });

  testWidgets('report item and total discounts stack, validate and clear', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    final line = CartLine(
      id: 'a',
      productId: 'a',
      name: 'Pen',
      qty: 2,
      unitPrice: 100,
    );
    final draft = InvoiceDraft(credit: false, discount: 0);
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (_, update) {
            return InvoiceCheckoutScreen(
              draft: draft,
              flags: const {},
              taxEnabled: false,
              customer: null,
              canConfigure: false,
              invoiceNumber: '1',
              onCustomer: (_, _) {},
              onSubmit: (_) async {},
              subtotal: line.lineTotal,
              items: [
                {
                  'name': line.name,
                  'unitPrice': line.unitPrice,
                  'quantity': line.qty,
                  'lineTotal': line.lineTotal,
                },
              ],
              lineDiscounts: [line.discount],
              onDiscount: (_, value) => update(() => line.discount = value),
            );
          },
        ),
      ),
    );
    Future<void> tap(String text) async {
      final target = text == 'Total discount'
          ? find.ancestor(
              of: find.text(text),
              matching: find.byType(TextFormField),
            )
          : find.text(text).first;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    Future<void> enter(String text) async {
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(TextField),
        ),
        text,
      );
      await tester.pumpAndSettle();
    }

    await tap('Add discount');
    await tap('Amount');
    await enter('201');
    expect(find.text('Enter 0 to Rs 200.00'), findsOneWidget);
    await enter('25');
    await tap('Apply discount');
    expect(line.lineTotal, 175);
    await tap('Total discount');
    await enter('101');
    expect(find.text('Enter 0 to 100%'), findsOneWidget);
    await enter('10');
    await tap('Apply discount');
    expect(draft.total(line.lineTotal), 157.5);
    await tap('Discount · Rs 25.00');
    await tap('Percentage');
    await enter('20');
    await tap('Apply discount');
    expect(draft.total(line.lineTotal), 144);
    await tap('Total discount');
    await tap('Amount');
    await enter('12.50');
    await tap('Apply discount');
    expect(draft.total(line.lineTotal), 147.5);
    await tap('Discount · 20%');
    await tap('Remove discount');
    expect(draft.total(line.lineTotal), 187.5);
    await tap('Total discount');
    await tap('Remove discount');
    expect(draft.total(line.lineTotal), 200);
    expect(tester.takeException(), isNull);
  });
}
