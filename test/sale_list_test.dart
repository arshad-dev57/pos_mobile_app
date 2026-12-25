import 'dart:async';
import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/sales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('sale-list-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    final db = LocalDb.instance;
    await db.setCompanyScope('test');
    await db.saveSalesQueue([
      {
        'id': 'offline',
        'invoiceNumber': 'LOCAL',
        'grandTotal': 999,
        'createdAt': DateTime.now().toIso8601String(),
      },
    ]);
  });
  Future<void> waitForSales(WidgetTester tester) async {
    for (
      var i = 0;
      i < 80 && find.text('Total Sales').evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 6)),
      );
      await tester.pump(const Duration(milliseconds: 20));
    }
    await tester.pumpAndSettle();
  }

  Future<int?> saved(WidgetTester tester) =>
      tester.runAsync<int?>(LocalDb.instance.getSalesTotalPaisa);

  Future<List<Map<String, dynamic>>> cloudRows() async => [
    for (int i = 0; i < 3; i++)
      {
        'id': 'sale$i',
        'invoiceNumber': 'INV$i',
        'grandTotal': 400,
        'customerName': i == 0
            ? 'Walk-in'
            : 'Long customer name for a narrow display',
        'balanceDue': i == 0 ? 0 : 200,
        'createdAt': DateTime.now()
            .subtract(Duration(days: i == 2 ? 1 : 0))
            .toIso8601String(),
      },
  ];
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  test(
    'Legacy invoices stay on device and do not count as pending sync',
    () async {
      final db = LocalDb.instance;
      expect(await db.getPendingSyncCount(), 0);
      await db.saveReturnsQueue([
        {'id': 'return'},
      ]);
      expect(await db.getPendingSyncCount(), 1);
      expect((await db.getSalesQueue()).single['invoiceNumber'], 'LOCAL');
      await db.saveReturnsQueue([]);
    },
  );
  testWidgets('Offline register never falls back to queued invoices', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: SalesScreen(checkOnline: () async => true)),
    );
    for (
      var i = 0;
      i < 60 && find.byType(CircularProgressIndicator).evaluate().isNotEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('LOCAL'), findsNothing);
    expect(
      find.text('Sign in and select a company to access sales.'),
      findsOneWidget,
    );
  });
  testWidgets('Disconnect hides API rows and reconnect fetches fresh rows', (
    tester,
  ) async {
    var online = true;
    var calls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SalesScreen(
          checkOnline: () async => online,
          loadCloudSales: () async {
            calls++;
            return [
              {
                'id': 'cloud',
                'invoiceNumber': 'CLOUD-$calls',
                'grandTotal': calls == 1 ? 300 : 720.25,
                'createdAt': DateTime.now().toIso8601String(),
              },
            ];
          },
        ),
      ),
    );
    await waitForSales(tester);
    expect(await saved(tester), 30000);
    expect(find.text('CLOUD-1'), findsOneWidget);
    online = false;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('CLOUD-1'), findsNothing);
    expect(find.text('Rs 300.00'), findsNothing);
    expect(find.textContaining('Offline.'), findsOneWidget);
    expect(find.text('LOCAL'), findsNothing);
    expect(await saved(tester), 30000);
    online = true;
    await tester.pump(const Duration(seconds: 5));
    await waitForSales(tester);
    expect(await saved(tester), 72025);
    await tester.runAsync(() async {
      final summary = await LocalDb.instance.getSalesOverview();
      expect(summary!.periods(DateTime.now()).today, 720.25);
      expect(summary.count, 1);
    });
    expect(find.text('CLOUD-2'), findsOneWidget);
    expect(calls, 2);
  });
  testWidgets(
    'Ignores late responses after disconnect and blocks offline refresh',
    (tester) async {
      var online = true;
      var calls = 0;
      final pending = Completer<List<Map<String, dynamic>>>();
      await tester.pumpWidget(
        MaterialApp(
          home: SalesScreen(
            checkOnline: () async => online,
            loadCloudSales: () {
              calls++;
              return pending.future;
            },
          ),
        ),
      );
      await tester.pump();
      expect(calls, 1);
      online = false;
      await tester.pump(const Duration(seconds: 5));
      pending.complete([
        {
          'id': 'stale',
          'invoiceNumber': 'STALE',
          'createdAt': DateTime.now().toIso8601String(),
        },
      ]);
      await tester.pumpAndSettle();
      expect(find.text('STALE'), findsNothing);
      expect(find.textContaining('Offline.'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.textContaining('Offline.'), findsOneWidget);
      expect(calls, 1);
    },
  );
  testWidgets('Reopening Sales replaces the saved amount only after success', (
    tester,
  ) async {
    Future<void> open(
      Future<List<Map<String, dynamic>>> Function() fetch,
    ) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        MaterialApp(
          home: SalesScreen(
            checkOnline: () async => true,
            loadCloudSales: fetch,
          ),
        ),
      );
    }

    await open(cloudRows);
    await waitForSales(tester);
    expect(await saved(tester), 120000);
    await open(() async => throw StateError('API unavailable'));
    await tester.pumpAndSettle();
    expect(find.text('API unavailable'), findsOneWidget);
    expect(await saved(tester), 120000);
    await open(() async => []);
    await waitForSales(tester);
    expect(await saved(tester), 0);
  });

  testWidgets('Sale list totals follow status, date and search at 320px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SalesScreen(
          loadCloudSales: cloudRows,
          checkOnline: () async => true,
        ),
      ),
    );
    for (int i = 0; i < 60 && find.text('INV0').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(find.text('Rs 800.00'), findsOneWidget);
    expect(find.text('LOCAL'), findsNothing);
    expect(find.text('Cash Sale'), findsOneWidget);
    expect(find.text('PAID'), findsOneWidget);
    expect(find.text('UNPAID'), findsOneWidget);
    expect(find.text('Balance: Rs 200.00'), findsOneWidget);
    for (final label in ['Status', 'Unpaid', 'Today', 'All dates']) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.text('INV0'), findsNothing);
    expect(find.text('INV2'), findsOneWidget);
    expect(find.text('Rs 800.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'INV1');
    await tester.pumpAndSettle();
    expect(find.text('INV2'), findsNothing);
    expect(find.text('Rs 400.00'), findsNWidgets(2));
    expect(find.text('Rs 1,200.00'), findsOneWidget);
    expect(await saved(tester), 120000);
  });
}
