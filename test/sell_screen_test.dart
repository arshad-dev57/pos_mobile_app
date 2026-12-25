import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 360.0, 1024.0]) {
    testWidgets('New sale clears focused price at width $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.reset);
      HeldStore.pendingRecall = HeldSale(
        id: 'sale',
        label: 'held',
        customerName: 'Saved customer',
        customerId: 'c1',
        createdAt: DateTime(2026),
        items: const [
          HeldItem(
            name: '1 ZIP POUCH (PLAIN)',
            sku: 'CSV-4418',
            qty: 1,
            unitPrice: 90,
          ),
        ],
      );
      await tester.pumpWidget(
        const MaterialApp(home: SellScreen(embedded: false)),
      );
      await tester.pump();
      expect(find.text('All'), findsOneWidget);
      if (width < 800) {
        expect(find.text('Browse'), findsOneWidget);
        await tester.tap(find.text('Cart'));
        await tester.pumpAndSettle();
      }
      expect(find.text('Saved customer'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, '95');
      await tester.pump();
      await tester.tap(find.textContaining('Checkout —'));
      await tester.pumpAndSettle();
      expect(find.text('Grand total'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '96');
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      expect(find.text('1 ZIP POUCH (PLAIN)'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
