import 'package:bisonstechs_pos_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _email = String.fromEnvironment('POS_EMAIL');
const _password = String.fromEnvironment('POS_PASSWORD');

void _dumpTexts(WidgetTester tester, String label) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
      .where((t) => t.trim().isNotEmpty)
      .take(80)
      .toList();
  // ignore: avoid_print
  print('[$label] $texts');
}

Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 30),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 250));
    if (finder.evaluate().isNotEmpty) return;
  }
  _dumpTexts(tester, 'timeout');
  fail('Timed out waiting for $finder');
}

Future<void> _settle(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> _loginIfNeeded(WidgetTester tester) async {
  await _pumpUntil(tester, find.byType(MaterialApp));
  await _settle(tester, 16);

  final onSignIn = find.byKey(const Key('signin-submit')).evaluate().isNotEmpty ||
      find.text('Sign in').evaluate().isNotEmpty;
  if (onSignIn) {
    expect(_email, isNotEmpty, reason: 'POS_EMAIL dart-define is required');
    expect(_password, isNotEmpty, reason: 'POS_PASSWORD dart-define is required');
    await tester.enterText(find.byKey(const Key('signin-email')), _email);
    await tester.enterText(find.byKey(const Key('signin-password')), _password);
    await tester.tap(find.byKey(const Key('signin-submit')));
    await _settle(tester, 24);
  }

  if (find.text('Select Company').evaluate().isNotEmpty) {
    await tester.tap(find.text('Continue'));
    await _settle(tester, 16);
  }

  if (find.text('Resume shift').evaluate().isNotEmpty) {
    await tester.tap(find.text('Resume shift'));
    await _settle(tester, 16);
  } else if (find.text('Start selling').evaluate().isNotEmpty) {
    await tester.tap(find.text('Start selling'));
    await _settle(tester, 16);
  }
}

Future<void> _leaveNewSaleIfOpen(WidgetTester tester) async {
  await _settle(tester, 10);
  final back = find.byIcon(Icons.arrow_back_rounded);
  if (back.evaluate().isNotEmpty) {
    await tester.tap(back.first);
    await _settle(tester, 10);
  }
}

Future<void> _openDrawer(WidgetTester tester) async {
  if (find.byType(Drawer).evaluate().isNotEmpty) return;
  if (find.text('More').evaluate().isNotEmpty) {
    await tester.tap(find.text('More'));
  } else if (find.byIcon(Icons.menu_rounded).evaluate().isNotEmpty) {
    await tester.tap(find.byIcon(Icons.menu_rounded).first);
  } else if (find.byIcon(Icons.grid_view_rounded).evaluate().isNotEmpty) {
    await tester.tap(find.byIcon(Icons.grid_view_rounded).first);
  }
  await _settle(tester, 8);
}

Future<void> _openDrawerItem(WidgetTester tester, String label) async {
  await _openDrawer(tester);
  var item = find.text(label);
  if (item.evaluate().isEmpty) {
    final drawerList = find.descendant(
      of: find.byType(Drawer),
      matching: find.byType(Scrollable),
    );
    if (drawerList.evaluate().isNotEmpty) {
      await tester.dragUntilVisible(
        find.text(label),
        drawerList.first,
        const Offset(0, -180),
      );
    }
    item = find.text(label);
  }
  if (item.evaluate().isEmpty) {
    _dumpTexts(tester, 'missing $label');
    fail('Could not find $label');
  }
  await tester.ensureVisible(item.last);
  await tester.tap(item.last);
  await _settle(tester, 12);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('price list, sales print/WhatsApp, and settings print options',
      (tester) async {
    await tester.pumpWidget(const MyApp());
    await _loginIfNeeded(tester);
    await _leaveNewSaleIfOpen(tester);
    _dumpTexts(tester, 'after-login');

    await _openDrawerItem(tester, 'Prices');
    await _pumpUntil(tester, find.textContaining('Price list'));
    expect(find.byKey(const Key('price-list-print')), findsOneWidget);
    expect(find.byKey(const Key('price-list-excel')), findsOneWidget);
    expect(find.byKey(const Key('price-list-select-all')), findsOneWidget);

    await tester.tap(find.byKey(const Key('price-list-print')));
    await _settle(tester, 6);
    expect(find.text('Select items first'), findsOneWidget);

    await _openDrawerItem(tester, 'Settings');
    await _pumpUntil(tester, find.text('Printing & slips'));
    expect(find.text('Sale print type'), findsOneWidget);

    final reportsChip = find.widgetWithText(ChoiceChip, 'Reports');
    if (reportsChip.evaluate().isEmpty) {
      await tester.dragUntilVisible(
        find.text('Reports'),
        find.byType(ListView).first,
        const Offset(-80, 0),
      );
    }
    await tester.tap(find.widgetWithText(ChoiceChip, 'Reports'));
    await _settle(tester, 6);
    expect(find.text('Sales Tax Invoice'), findsOneWidget);
    expect(find.text('Procurement'), findsOneWidget);
    expect(find.text('Confirmation'), findsOneWidget);
    expect(find.text('Grid Report'), findsOneWidget);

    await tester.dragUntilVisible(
      find.widgetWithText(ChoiceChip, 'WhatsApp'),
      find.byType(ListView).first,
      const Offset(-80, 0),
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'WhatsApp'));
    await _settle(tester, 6);
    expect(find.byKey(const Key('settings-enable-whatsapp')), findsOneWidget);

    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('settings-enable-whatsapp')),
    );
    if (toggle.value != true) {
      await tester.tap(find.byKey(const Key('settings-enable-whatsapp')));
      await _settle(tester, 6);
    }

    if (find.text('Sales').evaluate().isNotEmpty) {
      await tester.tap(find.text('Sales').first);
    } else {
      await _openDrawerItem(tester, 'Sales');
    }
    await _pumpUntil(tester, find.text('Sales register'));
    expect(find.byKey(const Key('sales-print')), findsOneWidget);
    expect(find.byKey(const Key('sales-whatsapp')), findsOneWidget);

    await _openDrawerItem(tester, 'Prices');
    await _pumpUntil(tester, find.textContaining('Price list'));
    expect(find.byKey(const Key('price-list-whatsapp')), findsOneWidget);
  });
}
