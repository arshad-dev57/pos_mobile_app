enum OrderDocumentKind {
  estimate('Estimate', 'estimates'),
  salesOrder('Sales order', 'sales-orders'),
  deliveryNote('Delivery note', 'delivery-notes');

  const OrderDocumentKind(this.title, this.path);
  final String title;
  final String path;
  String get endpoint => '/api/pos/$path';
}

String orderItemDescription(Map item) =>
    '${item['description'] ?? item['notes'] ?? ''}'.trim();

bool orderDocumentConverted(Map row) =>
    row['status'] == 'closed' ||
    row['saleId'] != null ||
    row['invoiceNumber'] != null;
