import 'package:bisonstechs_pos_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Splash shows the logo and fades in the POS title', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SplashScreen()));
    expect(
      tester.widget<Image>(find.byType(Image)).image,
      const AssetImage('assets/images/bisonstechs_logo.png'),
    );
    final title = find.text('Bisonstechs POS');
    final fade = find.ancestor(of: title, matching: find.byType(Opacity));
    double opacity() => tester.widget<Opacity>(fade).opacity;

    expect(opacity(), 0);
    await tester.pump(const Duration(milliseconds: 450));
    expect(opacity(), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
  });
}
