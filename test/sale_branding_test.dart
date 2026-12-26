import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_branding.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'New Sale and sales list embed company branding in every invoice layout',
    () async {
      final dir = await Directory.systemTemp.createTemp('sale-layouts');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      final db = LocalDb.instance;
      await db.setCompanyScope('sample');
      await db.saveReceiptSettings({
        'storeName': 'Sample Trading Company',
        'storeLogo': File('assets/images/bisonstechs_logo.png').absolute.path,
      });
      expect((await SaleBranding.load()).name, 'Sample Trading Company');
      final printer = SalePrintService.instance;
      final sale = printer.saleFromMap({
        'invoiceNumber': 'INV-201',
        'customerName': 'Sample Customer',
        'customerPhone': '03001234567',
        'invoiceDetails': {
          'previousBalance': 110,
          'transport': {'Rider Name': 'Ali', 'Delivery Location': 'Karachi'},
          'availablePoints': 42,
          'earnedPoints': 4,
        },
        'items': [
          {
            'name': 'Green Tea',
            'quantity': 2,
            'unitPrice': 100,
            'unitName': 'Box',
          },
        ],
        'subtotal': 200,
        'total': 240,
        'amountPaid': 100,
        'additionalCharges': {'shipping': 40},
      });
      for (final layout in SalePrintService.layouts) {
        await db.savePosSettings({'salesPrintLayout': layout.$1});
        expect(await printer.salesLayout(), layout.$1);
        final bytes = await printer.buildNewSaleInvoice(sale);
        expect(String.fromCharCodes(bytes), contains('/Image'));
        const output = String.fromEnvironment('SALE_LAYOUT_DIR');
        if (output.isNotEmpty) {
          await File('$output/${layout.$1}.pdf').writeAsBytes(bytes);
        }
      }
      final batch = await printer.buildInvoices([sale, sale]);
      expect(
        RegExp(
          r'/Type\s*/Page\b',
        ).allMatches(String.fromCharCodes(batch)).length,
        2,
      );
      await db.saveReceiptSettings({
        'storeName': 'Sample Trading Company',
        'storeLogo': 'data:image/png;base64,AA==',
      });
      expect((await SaleBranding.load()).logo, isNull);
    },
  );
}
