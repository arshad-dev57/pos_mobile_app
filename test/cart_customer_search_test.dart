import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/cart_customer_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Offline customer search filters name, formatted phone and email',
    () async {
      final dir = await Directory.systemTemp.createTemp('cart-search-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      await LocalDb.instance.setCompanyScope('test-store');
      await LocalDb.instance.saveCustomersCache([
        {
          'id': 'a',
          'name': 'Ayesha',
          'phone': '0300-1234567',
          'email': 'ay@example.com',
        },
        {'id': 'b', 'name': 'Usman'},
      ]);
      for (final query in ['AYES', '0300123', 'ay@ex']) {
        final rows = await PosDataService.instance.loadCustomers(query: query);
        expect(rows.single['id'], 'a');
      }
      expect(
        await PosDataService.instance.loadCustomers(query: 'unknown'),
        isEmpty,
      );
    },
  );
  testWidgets('Cart selects a specific saved customer and clears suggestions', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartCustomerSearch(
            controller: controller,
            decoration: const InputDecoration(),
            search: (q) async => [
              {'name': 'Ali', 'id': '1', 'phone': '123'},
              {'name': 'Ali', 'id': '2', 'phone': '456'},
            ],
            onSelected: (name, id) => selected = id,
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Ali');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('456'));
    await tester.pumpAndSettle();
    expect(selected, '2');
    expect(controller.text, isEmpty);
    expect(find.byType(ListTile), findsNothing);
  });
  testWidgets('Add customer validates phone and selects saved record', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    addTearDown(tester.view.reset);
    final ctrl = TextEditingController();
    addTearDown(ctrl.dispose);
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartCustomerSearch(
            controller: ctrl,
            decoration: const InputDecoration(),
            search: (_) async => [],
            createCustomer: (name, phone) async => {
              'id': 'cust1',
              'name': name,
              'phone': phone,
            },
            onSelected: (name, id) => selected = '$name/$id',
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'Sara');
    await tester.tap(find.text('Add Customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & Select'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid phone number'), findsOneWidget);
    expect(selected, isNull);
    await tester.enterText(find.byType(TextFormField).last, '0300-1234567');
    await tester.tap(find.text('Save & Select'));
    await tester.pumpAndSettle();
    expect(selected, 'Sara/cust1');
    expect(ctrl.text, isEmpty);
  });
}
