import 'package:bisonstechs_pos_mobile/services/whatsapp_share_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('normalizes Pakistani WhatsApp numbers', () {
    final svc = WhatsAppShareService.instance;
    expect(svc.normalizeNumber('03001234567'), '923001234567');
    expect(svc.normalizeNumber('+92 300 1234567'), '923001234567');
    expect(svc.isValidNumber('923001234567'), isTrue);
    expect(svc.isValidNumber('123'), isFalse);
  });

  test('builds a single sale WhatsApp message', () {
    final msg = WhatsAppShareService.instance.saleMessage([
      {
        'invoiceNumber': 'INV000010',
        'customerName': 'ABDUL WAHEED',
        'total': 1275,
        'items': [
          {'productName': 'ZIP POUCH', 'quantity': 1, 'unitPrice': 100},
        ],
      }
    ]);
    expect(msg.contains('INV000010'), isTrue);
    expect(msg.contains('ZIP POUCH'), isTrue);
    expect(msg.contains('1275.00'), isTrue);
  });
}
