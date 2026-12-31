import 'package:bisonstechs_pos_mobile/screens/sales_screen.dart';
import 'package:bisonstechs_pos_mobile/models/sales_overview.dart';
import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_homepage_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('dashboard-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    await LocalDb.instance.setCompanyScope('dashboard-test');
    await LocalDb.instance.saveSalesOverview(
      SalesOverview.fromSales([
        (date: DateTime.now().toUtc(), amount: 345.67, units: 2.0),
        (
          date: DateTime.now().subtract(const Duration(days: 90)),
          amount: 12000.0,
          units: 3.0,
        ),
      ]),
    );
    await LocalDb.instance.setCompanyScope('another-company');
    expect(await LocalDb.instance.getSalesTotalPaisa(), isNull);
    await LocalDb.instance.setCompanyScope('dashboard-test');
    await LocalDb.instance.saveCustomersCache([
      for (var i = 0; i < 247; i++)
        {'id': 'customer-$i', 'name': 'Customer $i', 'isActive': true},
      {'id': 'inactive', 'name': 'Inactive customer', 'isActive': false},
    ]);
    await LocalDb.instance.saveSalesQueue([
      {
        'id': 'sale-1',
        'invoiceNumber': 'INV-36',
        'createdAt': DateTime.now().toIso8601String(),
        'grandTotal': 2300,
        'customerName': 'Long customer name for small displays',
        'items': [
          {'name': 'Tea', 'quantity': 4},
        ],
      },
    ]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  test(
    'Sales overview uses local 10am days across month and week boundaries',
    () {
      final summary = SalesOverview.fromSales([
        (date: DateTime(2026, 12, 31, 11).toUtc(), amount: 45.25, units: 1.0),
        (date: DateTime(2027, 1, 1, 9, 59).toUtc(), amount: 10.75, units: 2.0),
        (date: DateTime(2027, 1, 1, 10).toUtc(), amount: 80.0, units: 3.0),
      ]);
      final before = summary.periods(DateTime(2027, 1, 1, 9, 59));
      expect(before.month.last, 56);
      final after = summary.periods(DateTime(2027, 1, 1, 10));
      expect(after.today, 80);
      expect(after.yesterday, 56);
      expect(after.week, [0, 0, 0, 56, 80, 0, 0]);
      expect(after.month, [80, 0, 0, 0, 0]);
      expect(summary.periods(DateTime(2027, 1, 4, 10)).week, everyElement(0));
    },
  );
  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Dashboard preserves local sales, chart controls and inventory at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 820);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const MaterialApp(home: PosHomePage()));
        for (int i = 0; i < 80 && find.text('Tea').evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        expect(find.text("Today's Revenue · PKR 345.67"), findsOneWidget);
        expect(find.text('247'), findsOneWidget);
        expect(find.text('PKR 12,345.67'), findsOneWidget);
        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        expect(find.text('This week · PKR 345.67'), findsOneWidget);
        expect(find.text('Rs 12,345.67'), findsOneWidget);
        expect(find.text('Inventory'), findsOneWidget);
        expect(find.text('Push to Cloud'), findsOneWidget);
        expect(find.text('Get from Cloud'), findsOneWidget);
        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('Week 1 PKR')), findsOneWidget);
        expect(find.text('This month · PKR 345.67'), findsOneWidget);
        await tester.ensureVisible(find.text('Top Items'));
        await tester.pumpAndSettle();
        expect(find.text('Tea'), findsOneWidget);
      },
    );
  }

  testWidgets('Sales list feeds the offline dashboard without local invoices', (
    tester,
  ) async {
    final db = LocalDb.instance;
    await tester.runAsync(() async {
      await db.setCompanyScope('cloud-only');
    });
    await tester.pumpWidget(
      MaterialApp(
        home: SalesScreen(
          checkOnline: () async => true,
          loadCloudSales: () async => [
            for (var i = 0; i < 7; i++)
              {
                'id': 'id-$i',
                'createdAt': DateTime.now()
                    .subtract(Duration(days: 100 + i))
                    .toUtc()
                    .toIso8601String(),
                'grandTotal': 125.5,
                'items': [
                  {'quantity': 2, 'unitPrice': 62.75},
                ],
              },
          ],
        ),
      ),
    );
    for (var i = 0; i < 80 && find.text('Rs 878.50').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 8)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('Rs 878.50'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: PosHomePage()));
    expect(find.text('7'), findsOneWidget);
    expect(find.text('14'), findsOneWidget);
    expect(find.text('PKR 878.5'), findsOneWidget);
    expect(find.text('Rs 878.50'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() async {
      expect(await db.getSalesQueue(), isEmpty);
      await db.setCompanyScope('other');
      expect(db.currentSalesOverview, isNull);
      await db.setCompanyScope('cloud-only');
      final disk = await db.getSalesOverview();
      expect(disk?.count, 7);
      expect(disk?.history.last.amount, 878.5);
      expect(disk?.periods(DateTime.now()).today, 0);
    });
  });
}
