import 'dart:io';
import 'package:bisonstechs_pos_mobile/services/payment_reminder.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/print_preference_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Refresh caches company documents and preserves issued serials on repeat reads',
    () async {
      final dir = await Directory.systemTemp.createTemp('pos-refresh-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      final db = LocalDb.instance;
      await db.setCompanyScope('refresh');
      var offline = false;
      final service = PrintPreferenceService(
        (_, company, mode) async =>
            const ApiResponse(success: true, data: {'salePrintMode': 'report'}),
        documentsRequest: (_, company, [change]) async {
          expect(company, 'refresh');
          if (change?['field'] == 'paymentReminder' && !offline) {
            return ApiResponse(
              success: true,
              data: {'paymentReminder': change!['value']},
            );
          }
          return offline
              ? const ApiResponse(success: false, message: 'Offline')
              : const ApiResponse(
                  success: true,
                  data: {
                    'allowNegativeStock': true,
                    'salesPrintLayout': 'grid',
                    'reportFields': {'description': false},
                    'enableWhatsApp': true,
                    'invoicePrefix': 'SO',
                    'invoiceNext': 51,
                    'invoicePad': 4,
                    'receiptTemplate': {'storeName': 'Branch'},
                    'restaurantToken': {
                      'prefix': 'K',
                      'nextNumber': 9,
                      'resetMode': 'never',
                    },
                    'restaurantTokenRevision': 'version-1',
                  },
                );
        },
      );
      await service.refresh('token');
      expect((await db.getPosSettings())['salesPrintLayout'], 'grid');
      expect((await db.getPosSettings())['allowNegativeStock'], true);
      expect((await db.getReceiptSettings())?['storeName'], 'Branch');
      expect(await db.allocateInvoiceNumber(), 'SO0051');
      expect(await db.allocateTokenNumber(), 'K0009');
      await service.refresh('token');
      expect(await db.allocateInvoiceNumber(), 'SO0052');
      expect(await db.allocateTokenNumber(), 'K0010');
      await service.documents(
        'token',
        field: 'paymentReminder',
        value: {'message': 'Dear {party}, please pay {amount} to {business}.'},
      );
      offline = true;
      await expectLater(service.refresh('token'), throwsStateError);
      final saved = PaymentReminder.fromSettings(await db.getPosSettings());
      expect(
        saved.message(party: 'Buyer', amount: 'Rs 50', businessName: 'Shop'),
        'Dear Buyer, please pay Rs 50 to Shop.',
      );
      expect((await db.getPosSettings())['reportFields'], {
        'description': false,
      });
    },
  );
  test(
    'Print preference writes once, restores on login and survives offline errors',
    () async {
      final dir = await Directory.systemTemp.createTemp('pos-print-');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      final db = LocalDb.instance;
      await db.setCompanyScope('a');
      await db.savePosSettings({'allowNegativeStock': true});
      var writes = 0;
      var offline = false;
      final remote = <String, String>{};
      final service = PrintPreferenceService((token, company, mode) async {
        if (offline) {
          return const ApiResponse(success: false, message: 'Offline');
        }
        if (mode != null) {
          writes++;
          remote[company] = mode;
        }
        return ApiResponse(
          success: true,
          data: {
            'salePrintMode': remote[company],
            if (mode == null)
              'itemUnits': [
                {'code': company, 'name': 'Test unit'},
              ],
            if (mode == null) 'itemCodesEnabled': company == 'a',
            if (mode == null)
              'additionalCharges': {
                'shipping': company == 'a',
                'packaging': false,
                'adjustment': true,
              },
          },
        );
      });
      final printer = SalePrintService.instance;
      await service.sync('token', mode: 'report');
      expect(await printer.salePrintMode(), 'report');
      expect((await db.getPosSettings())['allowNegativeStock'], true);
      await db.savePosSettings({});
      await service.sync('token');
      expect(await printer.salePrintMode(), 'report');
      expect(
        (await db.getPosSettings())['itemCodesEnabled'],
        db.activeCompanyId == 'a',
      );
      expect(PrintPreferenceService.flags(await db.getPosSettings()), {
        'shipping': true,
        'packaging': false,
        'adjustment': true,
      });
      expect(
        (await db.readJson<List>('item_units.json', [])).first['code'],
        'a',
      );
      final bytes = await printer.buildInvoices([
        printer.saleFromMap({
          'invoiceNumber': 'INV01',
          'items': List.generate(
            80,
            (i) => {
              'name': 'Item $i',
              'sku': 'P$i',
              'quantity': 1,
              'unitPrice': 1,
            },
          ),
          'total': 100,
          'additionalCharges': {'shipping': 10, 'adjustment': -5},
          'notes': 'Test note',
        }),
      ]);
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      expect(
        RegExp(
          r'/Type\s*/Page\b',
        ).allMatches(String.fromCharCodes(bytes)).length,
        greaterThan(1),
      );
      expect(writes, 1);
      offline = true;
      await expectLater(service.sync('token'), throwsStateError);
      await expectLater(
        service.sync('token', mode: 'receipt'),
        throwsStateError,
      );
      expect(await printer.salePrintMode(), 'report');
      offline = false;
      expect((await db.getPosSettings())['itemCodesEnabled'], isTrue);
      await db.setCompanyScope('b');
      await service.sync('token');
      expect(await printer.salePrintMode(), 'receipt');
      expect((await db.getPosSettings())['itemCodesEnabled'], isFalse);
      expect(
        (await db.readJson<List>('item_units.json', [])).first['code'],
        'b',
      );
      expect(
        PrintPreferenceService.flags(await db.getPosSettings())['shipping'],
        false,
      );
      await db.setCompanyScope('a');
      remote['a'] = 'receipt';
      await service.sync('token');
      expect(await printer.salePrintMode(), 'receipt');
      expect(writes, 1);
    },
  );
}
