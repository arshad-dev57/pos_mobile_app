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
