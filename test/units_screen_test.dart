import 'dart:io';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/units_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
  late Directory dir;
  final db = LocalDb.instance;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> savePack(int pieces) => db.saveProductsCache([
    {
      'id': 'pack',
      'name': 'Pack',
      'stockUnitName': 'Pack',
      'units': [
        {'unitName': 'Pack', 'conversionFactor': 1},
        {'unitName': 'Pcs', 'conversionFactor': 1 / pieces},
      ],
    },
  ]);

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('units-screen-');
    messenger.setMockMethodCallHandler(pathProvider, (_) async => dir.path);
    await db.setCompanyScope('units-test');
    await savePack(12);
  });

  tearDownAll(() async {
    messenger.setMockMethodCallHandler(pathProvider, null);
    await dir.delete(recursive: true);
  });

  testWidgets('Units loads on open and reloads after tapping Refresh', (
    tester,
  ) async {
    Future<void> waitFor(String equation) async {
      for (var i = 0; i < 50; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        expect(tester.takeException(), isNull);
        if (find.text(equation).evaluate().isNotEmpty) return;
      }
      expect(find.text(equation), findsOneWidget);
    }

    await tester.pumpWidget(const MaterialApp(home: UnitsScreen()));
    await waitFor('1 Pack = 12 Pcs');

    await tester.runAsync(() => savePack(24));
    await tester.tap(find.byTooltip('Refresh units'));
    await waitFor('1 Pack = 24 Pcs');
    expect(find.text('1 Pack = 12 Pcs'), findsNothing);
  });
}
