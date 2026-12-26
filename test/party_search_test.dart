import 'package:bisonstechs_pos_mobile/core/utils/party_search.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('customers and suppliers match across fields and phone formats', () {
    const fields = [
      'Ali Noor',
      'Al-Huda Traders',
      'SUP-007',
      'A.Noor@example.pk',
      'کراچی',
    ];
    for (final phone in [
      '0300-1234567',
      '+92 (300) 123 4567',
      '00923001234567',
      '3001234567',
    ]) {
      for (final query in [
        '',
        'alinoor',
        'ALI   noor',
        'noor ali',
        'alhudatraders',
        'SUP 007',
        'anoor@EXAMPLE.pk',
        '0300 123 4567',
        '+92-3001234567',
        '0092 300 1234567',
        '۰۳۰۰۱۲۳۴۵۶۷',
        '١٢٣٤٥٦٧',
        '4567',
        'ali 4567',
        'کرا چی',
      ]) {
        expect(
          PartySearch(query).matches(fields, phones: [phone]),
          isTrue,
          reason: '$query / $phone',
        );
      }
      for (final query in ['ali 8888', '4567 123', 'sup009', 'unknown']) {
        expect(
          PartySearch(query).matches(fields, phones: [phone]),
          isFalse,
          reason: query,
        );
      }
    }
  });
}
