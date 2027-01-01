import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:bisonstechs_pos_mobile/services/classic_sale_invoice.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_pdf_document.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('A5 invoice renders with item descriptions', () async {
    final sale = SalePrintService.instance.saleFromMap({
      'customerName': 'M A BOOK STALL',
      'customerPhone': '03001234567',
      'invoiceNumber': 'INV-101',
      'createdAt': '2027-01-01T14:05:00',
      'paymentMethod': 'Cash',
      'subtotal': 2220, 'grandTotal': 2220, 'paidAmount': 2220,
      'items': [
        {'name': 'Pad Ink (loose)', 'unitPrice': 60, 'quantity': 4, 'description': 'Blue gel refill, 0.5mm tip\nPack of 10'},
        {'name': 'Unics A5 Size Imported Rough Pad', 'unitPrice': 90, 'quantity': 6},
        {'name': 'Unics Tape Clear (2 x 50YD)', 'unitPrice': 120, 'quantity': 12, 'description': 'Crystal clear'},
      ],
    });
    final a5 = await ((await salePdfDocument())
          ..addPage(classicSaleInvoice(sale, paperSize: 'A5'))).save();
    final a4 = await ((await salePdfDocument())
          ..addPage(classicSaleInvoice(sale))).save();
    await File('/tmp/inv-a5.pdf').writeAsBytes(a5);
    await File('/tmp/inv-a4.pdf').writeAsBytes(a4);
    expect(a5.length, greaterThan(1000));
    expect(a4.length, greaterThan(1000));
  });
}
