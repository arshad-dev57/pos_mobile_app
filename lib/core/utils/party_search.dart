// Keep matching consistent with desktop's renderer/party-search.js.
class PartySearch {
  static final _digits = RegExp(r'[٠-٩۰-۹]');
  static final _separators = RegExp(r'[^\p{L}\p{N}]', unicode: true);
  static final _phone = RegExp(r'^(?:0092|92|0)?(\d{9,10})$');
  static final _numeric = RegExp(r'^\d+$');

  static String _normalize(Object? value) => (value ?? '')
      .toString()
      .toLowerCase()
      .replaceAllMapped(_digits, (m) => (m[0]!.codeUnitAt(0) & 15).toString())
      .replaceAll(_separators, '');

  PartySearch(String query)
    : terms = query
          .split(RegExp(r'\s+'))
          .map(_normalize)
          .where((s) => s.isNotEmpty)
          .toList();

  final List<String> terms;
  late final String compact = terms.join();
  late final bool numeric = _numeric.hasMatch(compact);

  bool matches(Iterable<Object?> fields, {required Iterable<Object?> phones}) {
    if (compact.isEmpty) return true;
    final values = fields
        .where((v) => v != null && v != '')
        .map(_normalize)
        .toList();
    for (final phone in phones) {
      if (phone == null || phone == '') continue;
      final number = _normalize(phone);
      values.add(number);
      final national = _phone.firstMatch(number)?[1];
      if (national != null) {
        values.addAll(['0$national', '92$national', '0092$national']);
      }
    }
    if (values.any((v) => v.contains(compact))) return true;
    return !numeric &&
        terms.length > 1 &&
        terms.every((term) => values.any((v) => v.contains(term)));
  }
}
