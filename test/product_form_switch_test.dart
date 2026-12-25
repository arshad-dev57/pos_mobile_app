import 'package:bisonstechs_pos_mobile/screens/products_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Item switches render and toggle inside decorated panels', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: ProductFormPage()));
    await tester.pumpAndSettle();
    final tile = find.byType(SwitchListTile).first;
    final before = tester.widget<SwitchListTile>(tile).value;
    await tester.ensureVisible(tile);
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, !before);
    expect(tester.takeException(), isNull);
  });
}
