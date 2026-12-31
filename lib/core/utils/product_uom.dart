Iterable<Map> configuredProductUnits(Map<String, dynamic> product) {
  final units = product['units'];
  final rows = units is List && units.isNotEmpty
      ? units
      : product['productUnits'];
  if (rows is! List) return const [];
  return rows.whereType<Map>().where((row) => row['isActive'] != false);
}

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

/// Alternate configured sale units retain their shared stock unit and prices.
List<Map<String, dynamic>> alternateSaleUnits(Map<String, dynamic> product) {
  final defaultUnit =
      (product['salesUnitName'] ??
              product['salesUnit'] ??
              product['stockUnitName'] ??
              'Pcs')
          .toString()
          .trim()
          .toLowerCase();
  final options = <String, Map<String, dynamic>>{};
  if (hasPieceSales(product)) {
    final piece = pieceSaleProduct(product);
    options[piece['salesUnitName'].toString().toLowerCase()] = piece;
  }
  final units = configuredProductUnits(product);
  final retail =
      double.tryParse('${product['sellingPrice'] ?? product['price']}') ?? 0;
  final primaryFactor = salesConversionFactor(product);
  for (final row in units) {
    final name = (row['unitName'] ?? '').toString().trim();
    final key = name.toLowerCase();
    final factor = double.tryParse('${row['conversionFactor']}');
    if (name.isEmpty ||
        key == defaultUnit ||
        options.containsKey(key) ||
        row['isActive'] == false ||
        row['allowSale'] == false ||
        factor == null ||
        !factor.isFinite ||
        factor <= 0) {
      continue;
    }
    final price =
        double.tryParse('${row['sellingPrice']}') ??
        (retail * factor / primaryFactor * 100).round() / 100;
    options[key] = {
      ...product,
      'salesUnitName': name,
      'salesUnit': name,
      'unitName': name,
      'salesConversionFactor': factor,
      'conversionFactor': factor,
      'productUnitId': row['id'],
      'unitId': null,
      'sellingPrice': price,
      'price': price,
      'wholesalePrice': row['wholesalePrice'] ?? 0,
      'minWholesaleQty': row['minWholesaleQty'] ?? 0,
      'allowFractionalQty': isFractionalUnitName(name),
    };
  }
  return options.values.toList();
}

/// Unique unit definitions and conversions present in the catalog.
List<String> catalogUnitEquations(Iterable<Map<String, dynamic>> products) {
  final equations = <String>{};
  String quantity(double value) =>
      value.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');

  for (final product in products) {
    final base = (product['stockUnitName'] ?? product['stockUnit'] ?? 'Pcs')
        .toString()
        .trim();
    if (base.isEmpty) continue;
    equations.add('1 $base');
    void add(String name, double? factor) {
      final unit = name.trim();
      if (unit.isEmpty ||
          unit.toLowerCase() == base.toLowerCase() ||
          factor == null ||
          !factor.isFinite ||
          factor <= 0) {
        return;
      }
      equations.add(
        factor < 1
            ? '1 $base = ${quantity(1 / factor)} $unit'
            : '1 $unit = ${quantity(factor)} $base',
      );
    }

    for (final row in configuredProductUnits(product)) {
      add(
        (row['unitName'] ?? '').toString(),
        double.tryParse('${row['conversionFactor']}'),
      );
    }
    add(
      (product['salesUnitName'] ?? product['salesUnit'] ?? '').toString(),
      salesConversionFactor(product),
    );
    add(
      (product['purchaseUnitName'] ?? product['purchaseUnit'] ?? '').toString(),
      double.tryParse('${product['purchaseConversionFactor']}'),
    );
  }
  return equations.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
}
