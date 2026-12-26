bool isFractionalUnitName(String unit) {
  final u = unit.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (u.isEmpty) return false;
  if (RegExp(
    r'^(KG|KGS|G|GS|GRAM|GRAMS|KILOGRAM|KILOGRAMS|LTR|L|LITRE|LITER|LITRES|LITERS|ML|M|MTR|METER|METRE)$',
  ).hasMatch(u)) {
    return true;
  }
  return u.contains('KILO') ||
      u.contains('GRAM') ||
      u.contains('LITR') ||
      u.contains('MILLI') ||
      u.contains('METR') ||
      u.contains('KARHAI') ||
      u.contains('KARAHI');
}

double salesConversionFactor(Map<String, dynamic> product) {
  final factor = double.tryParse(
    '${product['salesConversionFactor'] ?? product['conversionFactor'] ?? 1}',
  );
  return factor != null && factor.isFinite && factor > 0 ? factor : 1;
}

/// Convert stock-unit qty into sellable sales-UOM qty.
double sellableStockQty(Map<String, dynamic> product, double stockQty) {
  if (!stockQty.isFinite) return 0;
  final factor = salesConversionFactor(product);
  return factor > 0 ? stockQty / factor : stockQty;
}

/// A packaged product keeps stock in whole pieces. Its catalog price is for
/// the larger sale unit. Weight/volume conversions keep their normal flow.
bool hasPieceSales(Map<String, dynamic> raw) {
  final base =
      (raw['stockUnitName'] ?? raw['stockUnit'] ?? raw['unit'] ?? 'Pcs')
          .toString()
          .trim()
          .toLowerCase();
  final sale = (raw['salesUnitName'] ?? raw['salesUnit'] ?? '')
      .toString()
      .trim()
      .toLowerCase();
  final factor = salesConversionFactor(raw);
  return const {'pcs', 'pc', 'piece', 'pieces'}.contains(base) &&
      sale.isNotEmpty &&
      sale != base &&
      factor > 1 &&
      factor % 1 == 0;
}

Map<String, dynamic> pieceSaleProduct(Map<String, dynamic> raw) {
  final unit =
      (raw['stockUnitName'] ?? raw['stockUnit'] ?? raw['unit'] ?? 'Pcs')
          .toString();
  final factor = salesConversionFactor(raw);
  final price = double.tryParse('${raw['sellingPrice'] ?? raw['price']}') ?? 0;
  final rows = raw['units'] ?? raw['productUnits'];
  final base = rows is List
      ? rows
            .whereType<Map>()
            .where(
              (row) =>
                  row['isActive'] != false &&
                  row['unitName'].toString().toLowerCase() ==
                      unit.toLowerCase() &&
                  double.tryParse('${row['conversionFactor']}') == 1,
            )
            .firstOrNull
      : null;
  final explicit = base?['allowSale'] == true
      ? double.tryParse('${base?['sellingPrice']}')
      : null;
  final piecePrice = explicit ?? (price / factor * 100).round() / 100;
  return {
    ...raw,
    'salesUnitName': unit,
    'salesUnit': unit,
    'unitName': unit,
    'salesConversionFactor': 1,
    'conversionFactor': 1,
    'productUnitId': base?['id'],
    'unitId': null,
    'sellingPrice': piecePrice,
    'price': piecePrice,
    'wholesalePrice': 0,
    'minWholesaleQty': 0,
    'allowFractionalQty': false,
  };
}
