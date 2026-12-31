import 'dart:io';
import 'dart:convert';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/storage/auth_store.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  var failPageTwo = false;

  setUpAll(() async {
    directory = await Directory.systemTemp.createTemp('account-customers-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => directory.path);
    await db.setCompanyScope('accounts-list');
    await db.saveCustomersCache([
      {'id': 'owes', 'name': 'Stale customer', 'accountBalance': 250000},
    ]);
    SharedPreferences.setMockInitialValues({});
    await AuthStore.instance.writeSession(
      const AuthSession(
        accessToken: 'test',
        activeCompanyId: 'accounts-list',
        savedAtMs: 1,
      ),
    );
    final rows = [
      for (var i = 0; i < 205; i++)
        {'id': 'customer-$i', 'name': 'Customer $i', 'balance': 0},
      {
        'id': 'owes',
        'name': 'Ayesha',
        'phone': '0300-1234567',
        'balance': '365225.00',
        'outstandingBalance': 250000,
      },
      {'id': 'credit', 'name': 'Usman', 'balance': -50},
    ];
    await http.runWithClient(
      () async {
        PosApiService.instance.setActiveCompanyId('accounts-list');
      },
      () => MockClient((req) async {
        if (req.url.path != '/api/warehouse/customers')
          return http.Response('{}', 404);
        expect(req.headers['X-Company-Id'], 'accounts-list');
        final page = int.parse(req.url.queryParameters['page']!);
        expect(req.url.queryParameters['limit'],'20');
        final term=req.url.queryParameters['search'] ?? '';
        final filtered=rows.where((row)=>(req.url.queryParameters['balanceFilter']!='receivable' ||
            double.parse('${row['balance']}')>0) && (row['name'].toString().contains(term) ||
            row['phone'].toString().replaceAll('-','').contains(term))).toList();
        if (page == 2 && failPageTwo) return http.Response('{}', 503);
        return http.Response(
          jsonEncode({
            'data': filtered.skip((page - 1) * 20).take(20).toList(),
            'pagination': {
              'page': page,
              'total': filtered.length,
              'hasNext': page*20 < filtered.length,
            },
          }),
          200,
        );
      }),
    );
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
      expect(find.textContaining('365,225'), findsWidgets);
      expect(find.textContaining('250,000'), findsNothing);
      expect(find.text('Usman'), findsNothing);
      await tester.enterText(find.byType(TextField), '03001234567');
      await tester.pump(const Duration(milliseconds:250));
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
    'failed page never publishes partial customers or cached balances',
    (tester) async {
      failPageTwo = true;
      addTearDown(() => failPageTwo = false);
      await tester.pumpWidget(
        const MaterialApp(home: CustomersScreen.accountList()),
      );
      await waitForList(tester);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Live customer balances unavailable'),
        findsOneWidget,
      );
      expect(find.text('Customer 0'), findsNothing);
      expect(find.text('Stale customer'), findsNothing);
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

      expect(find.textContaining('Page 1 of 11'), findsOneWidget);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('Customer 20'), findsOneWidget);
      expect(find.text('Customer 0'), findsNothing);
      await tester.enterText(find.byType(TextField), '204');
      await tester.pump(const Duration(milliseconds:250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customer 204'));
      await tester.pump();
      expect(selected, 'customer-204');
    },
  );
}
