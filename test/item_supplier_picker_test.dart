import 'package:bisonstechs_pos_mobile/widgets/supplier_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'find an existing supplier and create one without leaving the picker',
    (tester) async {
      SupplierChoice? choice;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  choice = await pickSupplier(
                    context,
                    [
                      for (var i = 0; i < 300; i++)
                        {'id': '$i', 'name': 'Supplier $i'},
                      {
                        'id': 'known',
                        'name': 'Stationery Vendor',
                        'phone': '+92 300 1112233',
                      },
                    ],
                    '',
                    create: (name, phone) async => {
                      'id': 'new',
                      'name': name,
                      'phone': phone,
                    },
                  );
                },
                child: const Text('Pick supplier'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pick supplier'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '0300 1112233');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Stationery Vendor'));
      await tester.pumpAndSettle();
      expect(choice?['id'], 'known');

      await tester.tap(find.text('Pick supplier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New supplier'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).first,
        'New Paper Supplier',
      );
      await tester.tap(find.text('Save and select'));
      await tester.pumpAndSettle();
      expect(choice?['name'], 'New Paper Supplier');
    },
  );
}
