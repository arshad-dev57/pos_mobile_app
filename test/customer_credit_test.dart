import 'package:bisonstechs_pos_mobile/core/utils/customer_credit.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cloud ledger replaces stale openings by customer ID, including zero', () {
    final rows = withCustomerCredit([
      {'id': 'uni', 'name': 'Same name', 'outstandingBalance': 0},
      {'id': 'other', 'name': 'Same name', 'outstandingBalance': 2000},
    ], [
      {'customerId': 'uni', 'refunded': 50},
    ], bases: {'uni': 2000, 'other': 0});
    expect(rows.map((r) => r['accountBalance']), [1950, 0]);
  });
  test('partial credit, repeated confirmation, edit, refund and void', () {
    final customers = <CreditRow>[
      {'id': 'a', 'outstandingBalance': 50},
      {'id': 'b'},
    ];
    final sale = <String, dynamic>{'id': 's', 'invoiceNumber': 'INV1'};
    final payload = <String, dynamic>{
      'customerId': 'a',
      'payments': [
        {'paymentMethod': 'Cash', 'amount': 300},
        {'paymentMethod': 'Credit', 'amount': 190},
        {'paymentMethod': 'Store Credit', 'amount': 100},
      ],
    };
    var rows = creditAfterSale([], sale, payload);
    rows = creditAfterSale(rows, sale, payload);
    expect(rows, hasLength(1));
    expect(withCustomerCredit(customers, rows).first['accountBalance'], 240);
    rows = creditAfterSale(rows, sale, {...payload, 'customerId': 'b'});
    rows.single['refunded'] = 10;
    final updated = withCustomerCredit(customers, rows);
    expect(updated.first['accountBalance'], 50);
    expect(updated.last['accountBalance'], 180);
    expect(withCustomerCredit(customers, []).last['accountBalance'], 0);
    expect(creditAfterSale(rows, sale, {...payload, 'payments': []}), isEmpty);
  });
}
