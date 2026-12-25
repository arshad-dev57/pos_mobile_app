import 'package:bisonstechs_pos_mobile/widgets/sale_add_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final enabled in [true, false]) {
    testWidgets(
      'Quick item saves selected category and price, tax enabled $enabled',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(320, 720);
        addTearDown(tester.view.reset);
        Map<String, dynamic>? record;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SaleAddSheet(
                categories: const {'c': 'Drinks'},
                taxEnabled: Future.value(enabled),
                onSave: (v) async {
                  record = v;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final fields = find.byType(TextFormField);
        expect(fields, findsNWidgets(enabled ? 3 : 2));
        await tester.enterText(fields.first, 'Tea');
        await tester.tap(find.text('Uncategorized').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Drinks').last);
        await tester.pumpAndSettle();
        await tester.enterText(fields.at(1), '120.50');
        if (enabled) {
          await tester.enterText(fields.last, '101');
          await tester.tap(find.text('Save Item'));
          await tester.pump();
          expect(record, isNull);
          await tester.enterText(fields.last, '5');
        }
        await tester.tap(find.text('Save Item'));
        await tester.pump();
        expect(record, {
          'name': 'Tea',
          'categoryId': 'c',
          'sellingPrice': 120.5,
          if (enabled) 'taxRate': 5.0,
        });
      },
    );
  }
  testWidgets('Category form rejects duplicate names and saves description', (
    tester,
  ) async {
    Map<String, dynamic>? record;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SaleAddSheet(
            categories: const {'c': 'Drinks'},
            onSave: (v) async {
              record = v;
            },
          ),
        ),
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, ' drinks ');
    await tester.tap(find.text('Save Category'));
    await tester.pump();
    expect(record, isNull);
    await tester.enterText(fields.first, 'Desserts');
    await tester.enterText(fields.last, 'Sweet dishes');
    await tester.tap(find.text('Save Category'));
    await tester.pump();
    expect(record, {'name': 'Desserts', 'description': 'Sweet dishes'});
  });
}
