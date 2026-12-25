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
    ]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  testWidgets('Sale list totals follow status, date and search at 320px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: SalesScreen()));
    for (int i = 0; i < 60 && find.text('INV0').evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.pumpAndSettle();
    expect(find.text('Rs 800.00'), findsOneWidget);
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
  });
}
