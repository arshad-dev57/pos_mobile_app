import 'dart:io';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/customers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/party_ledger_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = LocalDb.instance;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory directory;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('account-customers-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    await db.setCompanyScope('accounts-list');
    await db.saveCustomersCache([
      for (var i = 0; i < 205; i++)
        {'id': 'customer-$i', 'name': 'Customer $i'},
      {
        'id': 'owes',
        'name': 'Ayesha',
        'phone': '0300-1234567',
        'accountBalance': 150,
      },
      {'id': 'credit', 'name': 'Usman', 'accountBalance': -50},
    ]);
  });

  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await directory.delete(recursive: true);
  });

  Future<void> waitForList(WidgetTester tester) async {
    for (
      var i = 0;
      i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 6)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(CircularProgressIndicator), findsNothing);
  }

  testWidgets(
    'Receivables lists only positive balances and opens Party Details',
    (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: CustomersScreen.accountList(receivablesOnly: true),
        ),
      );
      await waitForList(tester);

      expect(find.textContaining('1 customer ·'), findsOneWidget);
      expect(find.text('Ayesha'), findsOneWidget);
      expect(find.text('Usman'), findsNothing);
      await tester.enterText(find.byType(TextField), '03001234567');
      await tester.pumpAndSettle();
      expect(find.text('Ayesha'), findsOneWidget);
      await tester.tap(find.text('Ayesha'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<PartyLedgerScreen>(find.byType(PartyLedgerScreen)).id,
        'owes',
      );
    },
  );

  testWidgets(
    'Account customer search includes customers beyond the first 200',
    (tester) async {
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: CustomersScreen.accountList(
            onCustomerTap: (id) async => selected = id,
          ),
        ),
      );
      await waitForList(tester);

      await tester.enterText(find.byType(TextField), '204');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customer 204'));
      await tester.pump();
      expect(selected, 'customer-204');
    },
  );
}
