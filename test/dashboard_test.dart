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
  for (final width in [320.0, 1280.0]) {
    testWidgets(
      'Dashboard preserves local sales, chart controls and inventory at $width',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 820);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(const MaterialApp(home: PosHomePage()));
        for (
          int i = 0;
          i < 80 && find.text('PKR 2,300').evaluate().isEmpty;
          i++
        ) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 30));
        }
        await tester.pumpAndSettle();
        expect(find.text('PKR 2,300'), findsWidgets);
        expect(find.text('Inventory'), findsOneWidget);
        expect(find.text('Push to Cloud'), findsOneWidget);
        expect(find.text('Get from Cloud'), findsOneWidget);
        await tester.tap(find.text('Month'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel(RegExp('Week 1 PKR')), findsOneWidget);
        await tester.ensureVisible(find.text('Top Items'));
        await tester.pumpAndSettle();
        expect(find.text('Tea'), findsOneWidget);
      },
    );
  }
}
