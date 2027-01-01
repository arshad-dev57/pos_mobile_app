enum OrderDocumentKind {
  estimate('Estimate', 'estimates'),
  salesOrder('Sales order', 'sales-orders'),
  deliveryNote('Delivery note', 'delivery-notes');

  const OrderDocumentKind(this.title, this.path);
  final String title;
  final String path;
  String get endpoint => '/api/pos/$path';
}
