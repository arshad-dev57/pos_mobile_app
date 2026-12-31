typedef CreditRow = Map<String, dynamic>;

double _amount(dynamic value) => double.tryParse('$value') ?? 0;

List<CreditRow> withCustomerCredit(
  List<CreditRow> customers,
  List<CreditRow> invoices, {
  Map bases = const {},
}) {
  final byCustomer = <String, List<CreditRow>>{};
  for (final row in invoices) {
    (byCustomer['${row['customerId']}'] ??= []).add(row);
  }
  return customers.map((row) {
    final entries =
        byCustomer['${row['id'] ?? row['_id']}'] ?? const <CreditRow>[];
    final opening = _amount(
      bases[row['id'] ?? row['_id']] ??
          row['outstandingBalance'] ??
          row['accountBalance'] ??
          row['receivableAmount'] ??
          row['openingReceivable'],
    );
    final cents = entries.fold<int>(
      0,
      (sum, e) =>
          sum +
          (_amount(e['charge']) * 100).round() -
          (_amount(e['refunded']) * 100).round(),
    );
    return <String, dynamic>{
      ...row,
      'accountBalance': ((opening * 100).round() + cents) / 100,
      'posCreditInvoices': entries,
    };
  }).toList();
}

// Replace by sale ID so retries and edits never add a second charge.
List<CreditRow> creditAfterSale(
  List<CreditRow> invoices,
  CreditRow sale,
  CreditRow payload,
) {
  final id = sale['id'];
  if (id == null) return invoices;
  final rows = invoices.where((e) => e['id'] != id).toList();
  final customerId = payload['customerId'];
  if (customerId == null) return rows;
  final payments = (payload['payments'] as List? ?? const []).whereType<Map>();
  final cents = payments
      .where(
        (p) => const {
          'credit',
          'on account',
          'credit to account',
        }.contains(p['paymentMethod'].toString().trim().toLowerCase()),
      )
      .fold<int>(0, (sum, p) => sum + (_amount(p['amount']) * 100).round());
  if (cents > 0) {
    rows.add({
      'id': id,
      'customerId': customerId,
      'charge': cents / 100,
      'refunded': 0,
      'reference': sale['invoiceNumber'] ?? id,
      'createdAt': sale['createdAt'] ?? DateTime.now().toIso8601String(),
    });
  }
  return rows;
}
