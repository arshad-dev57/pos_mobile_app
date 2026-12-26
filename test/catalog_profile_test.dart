import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/permissions/pos_page_permissions.dart';
import 'package:bisonstechs_pos_mobile/core/utils/catalog_search.dart';
import 'package:bisonstechs_pos_mobile/widgets/supplier_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('compact and any-order partial searches', () {
    expect(matchesCatalog('Green Tea Large', 'greentea'), isTrue);
    expect(matchesCatalog('Green Tea Large', 'larg gre'), isTrue);
    expect(matchesCatalog('Green Tea Large', 'red'), isFalse);
    final args = <Object?>[];
    final sql = productSearchClause('GreenTea  50%', args);
    expect(sql, contains(' AND '));
    expect(args, [...List.filled(4, 'greentea'), ...List.filled(4, '50%')]);
  });
  test('profile requires explicit access for staff', () {
    for (final role in ['cashier', 'manager']) {
      for (final value in [true, false, null]) {
        expect(
          AuthController.instance.canViewPosPage(PosPagePermissions.profile, {
            'role': role,
            'permissions': [
              {'page': 'pos-profile', 'canView': value},
            ],
          }),
          value == true,
        );
      }
    }
    expect(
      PosPagePermissions.defaultCashierPages(),
      isNot(contains('pos-profile')),
    );
  });
  testWidgets('supplier search sorts and returns the selected ID', (
    tester,
  ) async {
    SupplierChoice? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await pickSupplier(context, [
                  {'name': 'Zen Co', 'id': '2'},
                  {'name': 'Alpha Co', 'id': '1'},
                ], '');
              },
              child: const Text('Choose'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Choose'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('A–Z'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Zen Co')).dy,
      lessThan(tester.getTopLeft(find.text('Alpha Co')).dy),
    );
    await tester.enterText(find.byType(TextField), 'alphaco');
    await tester.pumpAndSettle();
    expect(find.text('Zen Co'), findsNothing);
    await tester.tap(find.text('Alpha Co'));
    await tester.pumpAndSettle();
    expect(selected?['id'], '1');
  });
}
