String compactSearch(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'\s+'), '');

bool matchesCatalog(String text, String query) {
  final value = compactSearch(text);
  return query.toLowerCase().split(RegExp(r'\s+')).every(value.contains);
}

// Filter before LIMIT/OFFSET so matches beyond the first page are included.
String productSearchClause(String query, List<Object?> args) {
  const fields = ['name', 'sku', 'barcode', 'qr_code'];
  final terms = query.trim().toLowerCase().split(RegExp(r'\s+')).toSet();
  return terms
      .map((term) {
        final alternatives = fields.map((field) {
          var expression = 'lower($field)';
          for (final space in [32, 9, 10, 13, 160]) {
            expression = "replace($expression, char($space), '')";
          }
          args.add(term);
          return 'instr($expression, ?) > 0';
        });
        return '(${alternatives.join(" OR ")})';
      })
      .join(' AND ');
}
