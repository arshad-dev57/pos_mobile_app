import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/settings_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/expiry_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/notifications_screen.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_section_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory dir;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  final db = LocalDb.instance;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    dir = await Directory.systemTemp.createTemp('sections-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => dir.path);
    await db.setCompanyScope('test');
    await db.saveProductsCache([
      for (final days in [-4, 8, 75])
        {
          'id': 'id-$days',
          'name': 'Product $days',
          'sku': 'TEST-123456',
          'expiryDate': DateTime.now()
              .add(Duration(days: days))
              .toIso8601String(),
          'stockQuantity': 1250,
        },
    ]);
  });
  tearDownAll(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await dir.delete(recursive: true);
  });
  for (final width in [320.0, 1024.0]) {
    testWidgets('Expiry filters, alerts and settings at $width', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 740);
      addTearDown(tester.view.reset);
      Future<void> open(Widget page) async {
        await tester.pumpWidget(MaterialApp(home: page));
        for (var i = 0; i < 40; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 8)),
          );
          await tester.pump(const Duration(milliseconds: 50));
          if (!tester.binding.hasScheduledFrame && i > 3) break;
        }
        expect(find.byType(PosSectionPage), findsOneWidget);
      }

      await open(const ExpiryScreen());
      expect(find.text('Product 8'), findsOneWidget);
      await tester.tap(find.text('Expired'));
      await tester.pumpAndSettle();
      expect(find.text('Product -4'), findsOneWidget);
      await tester.tap(find.text('All Tracked'));
      await tester.pumpAndSettle();
      expect(find.text('Product 75'), findsOneWidget);
      await open(const NotificationsScreen());
      expect(find.text('No notifications right now'), findsOneWidget);
      await tester.tap(find.text('Low Stock (0)'));
      await tester.pumpAndSettle();
      await open(const SettingsScreen());
      expect(find.text('Sale print format'), findsOneWidget);
      for (final title in [
        'Stock',
        'Invoice numbers',
        'Reports',
        'Cloud sync',
        'WhatsApp',
        'Backup',
      ]) {
        final tab = find.text(title).first;
        if (width < 800) {
          await tester.scrollUntilVisible(
            tab,
            100,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(tab);
        await tester.pumpAndSettle();
        await tester.tap(tab);
        await tester.pumpAndSettle();
      }
    });
  }
}
