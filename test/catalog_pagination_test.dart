import 'dart:convert';
import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('catalog sync restores configured pack and piece sale units', () {
    final item = mapLiveProduct({
      'id': 'pen',
      'stockUnitName': 'Pcs',
      'salesUnitName': 'Pcs',
      'productUnits': [
        {
          'unitName': 'PACKS',
          'conversionFactor': 1,
          'isBase': true,
          'isDefaultSale': true,
        },
        {'unitName': 'PIECES', 'conversionFactor': 0.1},
      ],
    })!;
    expect(item['salesUnitName'], 'PACKS');
    expect(item['stockUnitName'], 'PACKS');
    expect(alternateSaleUnits(item).single['salesUnitName'], 'PIECES');
  });

  test('inactive catalog items keep their status without becoming deleted', () {
    final inactive = mapLiveProduct({
      'id': 'tea',
      'name': 'Tea',
      'isActive': false,
    })!;
    expect(inactive['isActive'], isFalse);
    expect(inactive['isDeleted'], isFalse);
    final deleted = mapLiveProduct({
      'id': 'tea',
      'name': 'Tea',
      'isActive': false,
      'isDeleted': true,
    })!;
    expect(deleted['isDeleted'], isTrue);
  });

  test('full catalog verifies IDs and rejects incomplete downloads', () async {
    var mode = 'normal';
    final client = MockClient((request) async {
      final q = request.url.queryParameters;
      expect(q['sortBy'], 'id');
      expect(q['sortOrder'], 'asc');
      expect(q['includeInactiveIds'], 'true');
      final page = int.parse(q['page']!);
      final size = int.parse(q['limit']!);
      final start = (page - 1) * size;
      if (page == 2 && mode == 'failure') return http.Response('{}', 503);
      final total = mode == 'changed' && page > 1 ? 5302 : 5301;
      return http.Response(
        jsonEncode({
          'data': [
            for (var i = start; i < start + size && i < 5301; i++)
              {'id': mode == 'duplicate' && i == size ? '0' : '$i'},
          ],
          'pagination': {
            'page': page,
            'total': total,
            'hasNext': start + size < total,
          },
          if (page == 1)
            'inactiveProducts': [
              {'id': 'archived'},
            ],
        }),
        200,
      );
    });
    await http.runWithClient(() async {
      final api = PosApiService.instance;
      final result = await api.fetchAllProducts('test');
      expect(result.data?.active.length, 5301);
      expect(result.data?.inactive.single['id'], 'archived');
      for (final failure in ['duplicate', 'changed', 'failure']) {
        mode = failure;
        final partial = await api.fetchAllProducts('test');
        expect(partial.success, isFalse);
        expect(partial.data, isNull);
      }
    }, () => client);
  });
}
