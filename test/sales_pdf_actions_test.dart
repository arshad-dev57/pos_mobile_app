import 'dart:io';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/sales_screen.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/sale_done_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const printing = MethodChannel('net.nfet.printing');
  Uint8List? preview;
  var rasterPages = 0;
  const paths = MethodChannel('plugins.flutter.io/path_provider');
  const whatsapp = MethodChannel('pos/invoice');
  const chooser = MethodChannel('dev.fluttercommunity.plus/share');
  late Directory dir;
  final calls = <MethodCall>[];
  final rows = [
    for (var i = 1; i <= 2; i++)
      {
        'id': 's$i',
        'invoiceNumber': 'TEST-$i',
        'customer': {'phone': '03001234567'},
        'grandTotal': 100,
        'createdAt': DateTime.now().toIso8601String(),
        'items': [
          {'name': 'Tea', 'quantity': 1, 'unitPrice': 100},
        ],
      },
  ];
  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('pos-pdf-actions-');
    messenger.setMockMethodCallHandler(printing, (call) async {
      preview = call.arguments['doc'] as Uint8List;
      for (var i = 0; i < rasterPages; i++) {
        await messenger.handlePlatformMessage(
          printing.name,
          printing.codec.encodeMethodCall(
            MethodCall('onPageRasterized', {
              'job': call.arguments['job'],
              'width': 2,
              'height': 3,
              'image': Uint8List.fromList(List.filled(24, 255)),
            }),
          ),
          null,
        );
      }
      await messenger.handlePlatformMessage(
        printing.name,
        printing.codec.encodeMethodCall(
          MethodCall('onPageRasterEnd', {'job': call.arguments['job']}),
        ),
        null,
      );
      return null;
    });
    messenger.setMockMethodCallHandler(paths, (_) async => dir.path);
    await LocalDb.instance.setCompanyScope('pdf-test');
    await LocalDb.instance.savePosSettings({'enableWhatsApp': true});
    messenger.setMockMethodCallHandler(whatsapp, (call) async {
      calls.add(call);
      return true;
    });
    messenger.setMockMethodCallHandler(chooser, (call) async {
      calls.add(call);
      return 'selected';
    });
  });
  tearDownAll(() async {
    for (final channel in [paths, whatsapp, chooser, printing]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
    await dir.delete(recursive: true);
  });
  setUp(() {
    calls.clear();
  });
  Future<void> wait(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 120 && !ready(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(ready(), isTrue);
  }

  Future<void> choosePdf(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Send as image'), findsOneWidget);
    await tester.tap(find.text('Send as PDF'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<Uint8List> attachment(
    WidgetTester tester,
    int index, {
    String? phone,
  }) async {
    await wait(tester, () => calls.length > index);
    final call = calls[index];
    final args = call.arguments;
    if (phone != null && defaultTargetPlatform == TargetPlatform.android) {
      expect(call.method, 'whatsapp');
      expect(args['phone'], phone);
    } else {
      expect(args['mimeTypes'], ['application/pdf']);
    }
    final path = (args['path'] ?? args['paths'].single) as String;
    expect(path, endsWith('.pdf'));
    final bytes = File(path).readAsBytesSync();
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    await tester.pump();
    return bytes;
  }

  testWidgets('Sales row opens a zoomable image and navigates invoice pages', (
    tester,
  ) async {
    rasterPages = 2;
    addTearDown(() => rasterPages = 0);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SalesScreen(
          checkOnline: () async => true,
          loadCloudSales: () async => rows,
        ),
      ),
    );
    await wait(tester, () => find.text('TEST-1').evaluate().isNotEmpty);
    await tester.tap(find.byTooltip('Preview invoice').first);
    await wait(tester, () => find.text('Page 1 of 2').evaluate().isNotEmpty);
    expect(find.byType(InteractiveViewer), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('Page 2 of 2'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('TEST-1'), findsOneWidget);
    expect(calls, isEmpty);
  });

  testWidgets(
    'Sales list share, WhatsApp and combined invoices attach PDFs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 820);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: SalesScreen(
            checkOnline: () async => true,
            loadCloudSales: () async => rows,
          ),
        ),
      );
      await wait(tester, () => find.text('TEST-1').evaluate().isNotEmpty);
      await tester.tap(find.byTooltip('Share invoice').first);
      await choosePdf(tester);
      await attachment(tester, 0);
      await tester.longPress(find.text('TEST-1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('WhatsApp'));
      await choosePdf(tester);
      await attachment(tester, 1, phone: '923001234567');
      await tester.tap(find.byTooltip('Select all'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('WhatsApp'));
      await choosePdf(tester);
      final bytes = await attachment(tester, 2, phone: '');
      expect(
        RegExp(
          r'/Type\s*/Page\b',
        ).allMatches(String.fromCharCodes(bytes)).length,
        2,
      );
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );

  testWidgets(
    'New Sale buttons share the exact report shown in the preview',
    (tester) async {
      final svc = SalePrintService.instance;
      final invoice = svc.saleFromMap(rows.first);
      final pdf = await tester.runAsync(() => svc.buildNewSaleInvoice(invoice));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaleDoneSheet(
              sale: invoice,
              pdf: Future.value(pdf!),
              onPrint: () async {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(preview, pdf);
      await tester.tap(find.text('WhatsApp'));
      await choosePdf(tester);
      expect(await attachment(tester, 0, phone: '923001234567'), pdf);
      await tester.tap(find.text('Share invoice'));
      await choosePdf(tester);
      expect(await attachment(tester, 1), pdf);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.android,
      TargetPlatform.iOS,
    }),
  );
}
