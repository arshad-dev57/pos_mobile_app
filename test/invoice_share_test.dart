import 'dart:io';
import 'package:bisonstechs_pos_mobile/services/classic_sale_invoice.dart';
import 'package:bisonstechs_pos_mobile/services/invoice_share_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/sale_done_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bisonstechs_pos_mobile/services/sale_pdf_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final sale = SalePrintService.instance.saleFromMap({
    'customerName': 'Sample Customer',
    'customerPhone': '03001234567',
    'invoiceNumber': 'INV-101',
    'createdAt': '2026-12-23T14:05:00',
    'paymentMethod': 'Cash',
    'subtotal': 2220,
    'grandTotal': 2220,
    'paidAmount': 2220,
    'invoiceDetails': {
      'previousBalance': 0,
      'availablePoints': 63.08,
      'earnedPoints': 4.44,
    },
    'items': [
      {'name': 'Pad Ink (loose)', 'unitPrice': 60, 'quantity': 4},
      {
        'name': 'Unics A5 Size Imported Rough Pad',
        'unitPrice': 90,
        'quantity': 6,
      },
      {'name': 'Unics Tape Clear (2 x 50YD)', 'unitPrice': 120, 'quantity': 12},
    ],
  });
  test('Classic layout includes invoice values and renders a PDF', () async {
    expect(
      invoiceAmountWords(2220),
      'Two Thousand Two Hundred Twenty Rupees only',
    );
    expect(invoiceAmountWords(1.5), 'One Rupee and Fifty Paisa only');
    final pdf = await SalePrintService.instance.buildNewSaleInvoice(sale);
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    const output = String.fromEnvironment('INVOICE_TEST_OUTPUT');
    if (output.isNotEmpty) await File(output).writeAsBytes(pdf);
  });
  test(
    'New Sale report spans pages with delivery details and charges',
    () async {
      final invoice = SalePrintService.instance.saleFromMap({
        'invoiceNumber': 'LONG-22',
        'subtotal': 6500,
        'grandTotal': 6550,
        'paidAmount': 6000,
        'deviceInfo': {
          'additionalCharges': {'shipping': 50},
          'invoiceDetails': {
            'transport': {
              'Rider Name': 'Sample Rider',
              'Delivery Location': 'Main Road',
            },
            'previousBalance': 100,
            'earnedPoints': 12,
            'availablePoints': 28,
          },
        },
        'items': List.generate(
          65,
          (i) => {
            'name': 'Product number ${i + 1}',
            'quantity': 2,
            'unitPrice': 50,
          },
        ),
      });
      final pdf = await SalePrintService.instance.buildNewSaleInvoice(invoice);
      expect(
        RegExp(r'/Type\s*/Page\b').allMatches(String.fromCharCodes(pdf)).length,
        greaterThan(1),
      );
      const output = String.fromEnvironment('LONG_INVOICE_TEST_OUTPUT');
      if (output.isNotEmpty) await File(output).writeAsBytes(pdf);
    },
  );
  test('WhatsApp gets a normalized number and the exact PDF', () async {
    final dir = await Directory.systemTemp.createTemp('invoice-share-');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const paths = MethodChannel('plugins.flutter.io/path_provider');
    const share = MethodChannel('pos/invoice');
    const chooser = MethodChannel('dev.fluttercommunity.plus/share');
    final systemCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(chooser, (call) async {
      systemCalls.add(call);
      return 'selected';
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(paths, null);
      messenger.setMockMethodCallHandler(share, null);
      messenger.setMockMethodCallHandler(chooser, null);
      await dir.delete(recursive: true);
    });
    messenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(share, (call) async {
      calls.add(call);
      return true;
    });
    final pdf =
        await ((await salePdfDocument())..addPage(classicSaleInvoice(sale)))
            .save();
    await InvoiceShareService.share(
      pdf,
      'INV/101',
      Rect.zero,
      whatsappPhone: sale.customerPhone,
    );
    expect(calls.single.arguments['phone'], '923001234567');
    final file = File(calls.single.arguments['path']);
    expect(file.path, endsWith('Invoice-INV_101.pdf'));
    expect(await file.readAsBytes(), pdf);
    await InvoiceShareService.share(
      pdf,
      'INV/102',
      Rect.zero,
      whatsappPhone: '',
    );
    expect(calls.last.arguments['phone'], '');
    await InvoiceShareService.share(pdf, 'INV/103', Rect.zero);
    expect(systemCalls.single.arguments['mimeTypes'], ['application/pdf']);
    expect(
      await File(systemCalls.single.arguments['paths'].single).readAsBytes(),
      pdf,
    );
    messenger.setMockMethodCallHandler(share, (_) async => false);
    await InvoiceShareService.share(
      pdf,
      'INV/104',
      Rect.zero,
      whatsappPhone: sale.customerPhone,
    );
    expect(systemCalls, hasLength(2));
  });
  testWidgets('Sale done shows contact and PDF actions on narrow phones', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SaleDoneSheet(
            sale: sale,
            pdf: Future.value(Uint8List(0)),
            onPrint: () async {},
          ),
        ),
      ),
    );
    await tester.pump();
    for (final label in [
      'Sale Done',
      'Share PDF',
      'WhatsApp',
      'Print',
      'New Sale',
      sale.customerPhone,
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
