import 'dart:io';

import 'package:bisonstechs_pos_mobile/models/order_document_kind.dart';
import 'package:bisonstechs_pos_mobile/screens/order_documents_screen.dart';
import 'package:bisonstechs_pos_mobile/services/invoice_share_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Delivery note renders all pages of a large dispatch', () async {
    final bytes = await buildOrderDocumentPdf(OrderDocumentKind.deliveryNote, {
      'number': 'DN-000012',
      'document': {
        'customer': {'name': 'North Market'},
        'business': {'name': 'Central Distribution'},
        'date': '2027-01-01',
        'validUntil': '2027-01-02',
        'currency': 'PKR',
        'terms': 'Inspect all cartons on arrival.',
        'transport': {
          'transportName': 'City Freight',
          'rider': 'Ali Khan',
          'location': 'Gate seven',
        },
        'total': 120,
        'items': List.generate(
          60,
          (index) => {
            'productName': 'Carton ${index + 1}',
            'quantity': 1,
            'unitName': 'Box',
            'unitPrice': 2,
            'discountPct': 0,
            'taxRate': 0,
            'lineTotal': 2,
          },
        ),
      },
    });
    final contents = String.fromCharCodes(bytes);
    expect(contents, startsWith('%PDF'));
    expect(
      RegExp(r'/Type\s*/Page\b').allMatches(contents).length,
      greaterThan(1),
    );
    const output = String.fromEnvironment('DELIVERY_PDF_TEST_OUTPUT');
    if (output.isNotEmpty) await File(output).writeAsBytes(bytes);
  });

  test(
    'estimate includes the saved description for each line format',
    () async {
      final items = [
        {'productName': 'Notebook', 'description': 'Blue ruled pages'},
        {'productName': 'Binder', 'notes': 'Metal rings'},
      ];
      expect(items.map(orderItemDescription), [
        'Blue ruled pages',
        'Metal rings',
      ]);
      final bytes = await buildOrderDocumentPdf(OrderDocumentKind.estimate, {
        'number': 'EST-12',
        'document': {'items': items},
      });
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      const output = String.fromEnvironment('ESTIMATE_PDF_TEST_OUTPUT');
      if (output.isNotEmpty) await File(output).writeAsBytes(bytes);
    },
  );

  test('Party filenames preserve Urdu and cannot include a directory', () {
    expect(
      InvoiceShareService.partyFilename('علی / رضا'),
      'علی _ رضا - Sale.pdf',
    );
    expect(InvoiceShareService.partyFilename(' .. '), 'Customer - Sale.pdf');
  });
}
