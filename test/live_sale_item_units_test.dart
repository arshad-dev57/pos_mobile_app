import 'dart:convert';
import 'package:bisonstechs_pos_mobile/core/storage/auth_store.dart';
import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'selection uses live units and prices while preserving device stock',
    () async {
      SharedPreferences.setMockInitialValues({});
      await AuthStore.instance.writeSession(
        const AuthSession(accessToken: 'test', savedAtMs: 1),
      );
      final local = {
        'id': 'pen',
        'salesUnitName': 'Pcs',
        'stockQuantity': 17,
        'sellingPrice': 5,
      };
      var mode = 'online';
      final client = MockClient((request) async {
        expect(request.url.path, '/api/pos/sync/master-data/check');
        expect(jsonDecode(request.body)['ids'], ['pen']);
        if (mode == 'offline') throw http.ClientException('Offline');
        return http.Response(
          jsonEncode({
            'data': [
              if (mode == 'online')
                {
                  'id': 'pen',
                  'stockUnitName': 'Pcs',
                  'currentStock': 100,
                  'units': [
                    {
                      'id': 'pack',
                      'unitName': 'PACKS',
                      'isBase': true,
                      'isDefaultSale': true,
                      'conversionFactor': 1,
                      'sellingPrice': 120,
                    },
                    {
                      'id': 'piece',
                      'unitName': 'PIECES',
                      'conversionFactor': 0.1,
                      'sellingPrice': 15,
                    },
                  ],
                },
            ],
          }),
          200,
        );
      });
      await http.runWithClient(() async {
        final service = PosDataService.instance;
        final result = await service.saleItemUnits(local);
        expect(result.offline, isFalse);
        expect(result.product['salesUnitName'], 'PACKS');
        expect(result.product['productUnitId'], 'pack');
        expect(result.product['sellingPrice'], 120);
        expect(result.product['stockQuantity'], 17);
        final piece = alternateSaleUnits(result.product).single;
        expect(piece['productUnitId'], 'piece');
        expect(piece['sellingPrice'], 15);
        expect(piece['salesConversionFactor'], 0.1);
        mode = 'removed';
        await expectLater(service.saleItemUnits(local), throwsStateError);
        mode = 'offline';
        final fallback = await service.saleItemUnits(local);
        expect(fallback.offline, isTrue);
        expect(fallback.product, local);
      }, () => client);
    },
  );
}
