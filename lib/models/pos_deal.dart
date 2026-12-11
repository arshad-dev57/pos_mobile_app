class DealItem {
  const DealItem({required this.productId, required this.quantity});

  final String productId;
  final double quantity;

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'quantity': quantity,
  };
}

class PosDeal {
  const PosDeal({
    required this.id,
    required this.number,
    required this.name,
    required this.priceCents,
    required this.items,
  });

  final String id;
  final String number;
  final String name;
  final int priceCents;
  final List<DealItem> items;

  double get price => priceCents / 100;
  String get label => name.isEmpty ? 'Deal $number' : 'Deal $number · $name';

  static PosDeal? fromJson(Map row) {
    final id = (row['id'] ?? '').toString().trim();
    final number = (row['number'] ?? '').toString().trim();
    final price = row['priceCents'];
    final rawItems = row['items'];
    if (id.isEmpty ||
        number.isEmpty ||
        price is! int ||
        price <= 0 ||
        rawItems is! List) {
      return null;
    }
    final items = <DealItem>[];
    final seen = <String>{};
    for (final item in rawItems.whereType<Map>()) {
      final productId = (item['productId'] ?? '').toString().trim();
      final qty = item['quantity'];
      if (productId.isEmpty ||
          qty is! num ||
          !qty.isFinite ||
          qty <= 0 ||
          !seen.add(productId)) {
        return null;
      }
      items.add(DealItem(productId: productId, quantity: qty.toDouble()));
    }
    if (items.isEmpty || items.length != rawItems.length) return null;
    return PosDeal(
      id: id,
      number: number,
      name: (row['name'] ?? '').toString(),
      priceCents: price,
      items: items,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'number': number,
    'name': name,
    'priceCents': priceCents,
    'items': items.map((item) => item.toJson()).toList(),
  };

  /// Allocate the fixed price across product lines using regular line values.
  /// Cumulative rounding keeps the component totals equal to the deal price.
  List<int> allocatePrice(List<double> regularLineTotals) {
    final total = regularLineTotals.fold(0.0, (sum, value) => sum + value);
    var cumulative = 0.0;
    var allocated = 0;
    return List.generate(items.length, (index) {
      cumulative += total > 0 ? regularLineTotals[index] : 1;
      final next = index == items.length - 1
          ? priceCents
          : (priceCents * (cumulative / (total > 0 ? total : items.length)))
                .round();
      final cents = next - allocated;
      allocated = next;
      return cents;
    });
  }
}

class DealSaleReference {
  const DealSaleReference({
    required this.groupId,
    required this.dealId,
    required this.number,
    required this.name,
  });

  final String groupId;
  final String dealId;
  final String number;
  final String name;

  String get label => name.isEmpty ? 'Deal $number' : 'Deal $number · $name';

  static DealSaleReference? fromJson(Object? value) {
    if (value is! Map) return null;
    final groupId = (value['groupId'] ?? '').toString();
    final dealId = (value['dealId'] ?? '').toString();
    final number = (value['number'] ?? '').toString();
    if (groupId.isEmpty || dealId.isEmpty || number.isEmpty) return null;
    return DealSaleReference(
      groupId: groupId,
      dealId: dealId,
      number: number,
      name: (value['name'] ?? '').toString(),
    );
  }

  Map<String, String> toJson() => {
    'groupId': groupId,
    'dealId': dealId,
    'number': number,
    'name': name,
  };
}
