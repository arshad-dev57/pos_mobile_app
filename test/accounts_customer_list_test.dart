import 'dart:io';
import 'dart:convert';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/storage/auth_store.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:bisonstechs_pos_mobile/screens/customers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/suppliers_screen.dart';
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
  var legacyList = false;
  final deleteRequests=<String>[];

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
        {'id': 'customer-$i', 'name': 'Customer $i', 'ledgerClosingCents': 0},
      {
        'id': 'owes',
        'name': 'Ayesha',
        'phone': '0300-1234567',
        'balance': '250000.00',
        'ledgerClosingCents': 36522500,
        'outstandingBalance': 250000,
      },
      {'id': 'credit', 'name': 'Usman', 'ledgerClosingCents': -5000},
    ];
    await http.runWithClient(
      () async {
        PosApiService.instance.setActiveCompanyId('accounts-list');
      },
      () => MockClient((req) async {
        if(req.method=='DELETE'){
          deleteRequests.add(req.url.path);
          return http.Response(jsonEncode({'success':false,'message':'Existing orders'}),409);
        }
        if (req.url.path == '/api/warehouse/supplier') {
          return http.Response(jsonEncode({
            'success':true,'pagination':{'page':1,'hasNext':false},
            'data':[{'id':'sup','name':'Paper Mills','phone':'12345','companyId':'accounts-list','ledgerClosingCents':250050}],
          }),200);
        }
        if (req.url.path == '/api/pos/ledger/customer/owes') {
          final page = int.parse(req.url.queryParameters['page']!);
          return http.Response(
            jsonEncode({
              'success': true,
              'data': {
                'party': {'id': 'owes', 'name': 'Ayesha'},
                'kind': 'customer',
                'currency': 'PKR',
                'opening': 0,
                'rows': [
                  for (
                    var i = page == 1 ? 2 : 1;
                    i <= (page == 1 ? 21 : 1);
                    i++
                  )
                    {
                      'id': 'entry-$i',
                      'reference': 'TX-$i',
                      'date': '2026-12-01',
                      'label': i.isEven ? 'Sale' : 'Payment',
                      'debit': 100,
                      'credit': 0,
                      'balance': i * 100,
                    },
                ],
                'summary': {'opening': 36520400, 'debit': 2100, 'credit': 0},
                'pagination': {
                  'page': page,
                  'pages': 2,
                  'hasNext': page == 1,
                  'total': 21,
                },
              },
            }),
            200,
          );
        }
        if (req.url.path != '/api/warehouse/customers')
          return http.Response('{}', 404);
        expect(req.headers['X-Company-Id'], 'accounts-list');
        expect(req.url.queryParameters['balanceSource'], 'pos-ledger');
        final page = int.parse(req.url.queryParameters['page']!);
        expect(req.url.queryParameters['limit'], '20');
        final term = req.url.queryParameters['search'] ?? '';
        if (legacyList) {
          final found = req.url.queryParameters['balanceFilter'] == 'receivable' ? [] :
              [{'id':'owes','name':'Mansoor','balance':0,'outstandingBalance':250000}];
          return http.Response(jsonEncode({'data':found,
            'pagination':{'page':page,'total':found.length,'hasNext':false}}),200);
        }
        final filtered = rows
            .where(
              (row) =>
                  (req.url.queryParameters['balanceFilter'] != 'receivable' ||
                      (row['ledgerClosingCents'] as int) > 0) &&
                  (row['name'].toString().contains(term) ||
                      row['phone']
                          .toString()
                          .replaceAll('-', '')
                          .contains(term)),
            )
            .toList();
        if (page == 2 && failPageTwo) return http.Response('{}', 503);
        return http.Response(
          jsonEncode({
            'data': filtered.skip((page - 1) * 20).take(20).toList(),
            'pagination': {
              'page': page,
              'total': filtered.length,
              'hasNext': page * 20 < filtered.length,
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

  final listScroller = find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable && widget.axisDirection == AxisDirection.down,
  );

  test('older API: search and owes both show the live ledger, not the warehouse balance', () async {
    legacyList=true;
    addTearDown(()=>legacyList=false);
    for (final filter in ['all','owes']) {
      final page=await PosDataService.instance.liveCustomerPage(1,'man',filter);
      expect(page['data'].single['accountBalance'],365225.0);
    }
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

  testWidgets('supplier row shows a payable and opens its ledger directly', (tester) async {
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(360,740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home:SuppliersScreen()));
    await waitForList(tester);
    expect(find.text('Search Suppliers'),findsOneWidget);
    expect(find.text('PKR 2,500.50'),findsOneWidget);
    expect(find.text("You'll Pay"),findsOneWidget);
    await tester.longPress(find.text('Paper Mills'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete selected'),findsOneWidget);
    await tester.tap(find.text('Paper Mills'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paper Mills'));
    await tester.pumpAndSettle();
    final page=tester.widget<PartyLedgerScreen>(find.byType(PartyLedgerScreen));
    expect([page.kind,page.id],['supplier','sup']);
  });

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
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      expect(find.text('Ayesha'), findsOneWidget);
      await tester.tap(find.text('Ayesha'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(
        tester.widget<PartyLedgerScreen>(find.byType(PartyLedgerScreen)).id,
        'owes',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Receivable: Rs 365,225.00'), findsOneWidget);
    },
  );

  testWidgets('long press selects a party; cancelled or refused delete preserves it', (tester) async {
    await tester.pumpWidget(const MaterialApp(home:CustomersScreen.accountList()));
    await waitForList(tester);
    await tester.longPress(find.text('Customer 0'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'),findsOneWidget);
    await tester.tap(find.byTooltip('Delete selected'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(deleteRequests,isEmpty);
    await tester.tap(find.byTooltip('Delete selected'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(deleteRequests,['/api/warehouse/customers/customer-0']);
    expect(find.text('Customer 0'),findsOneWidget);
    expect(find.text('1 selected'),findsOneWidget);
  });

  testWidgets('Ledger scroll loads older sales and payments', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: PartyLedgerScreen(kind: 'customer', id: 'owes'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('#TX-21'), findsOneWidget);
    expect(find.byTooltip('Next page'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('#TX-1'),
      500,
      scrollable: listScroller,
    );
    expect(find.text('#TX-2'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('#TX-21'),
      -500,
      scrollable: listScroller,
    );
    expect(find.text('#TX-21'), findsOneWidget);
  });

  testWidgets(
    'Failed append keeps loaded customers and retries the same page',
    (tester) async {
      failPageTwo = true;
      addTearDown(() => failPageTwo = false);
      await tester.pumpWidget(
        const MaterialApp(home: CustomersScreen.accountList()),
      );
      await waitForList(tester);
      await tester.scrollUntilVisible(
        find.text('Could not load more. Retry'),
        400,
        scrollable: listScroller,
      );
      expect(find.text('Customer 19'), findsOneWidget);
      failPageTwo = false;
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Could not load more. Retry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Could not load more. Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Customer 20'), findsOneWidget);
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

      expect(find.byTooltip('Next page'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Customer 20'),
        400,
        scrollable: listScroller,
      );
      expect(find.text('Customer 19'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '204');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Customer 204'));
      await tester.pump();
      expect(selected, 'customer-204');
    },
  );
}
