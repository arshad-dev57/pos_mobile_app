import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/cloud_sales.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter_test/flutter_test.dart';

class SalesApi extends Fake implements PosApiService {
  @override
  String activeCompanyId = 'store';
  int pages = 0;
  bool fail = false;
  Map<String, dynamic>? posted;

  @override
  Future<ApiResponse<dynamic>> completeSale(
    String token,
    Map<String, dynamic> payload,
  ) async {
    expect(token, 'session');
    posted = payload;
    if (fail) return const ApiResponse(success: false, message: 'Offline');
    return const ApiResponse(
      success: true,
      data: {
        'sale': {'id': 'sale', 'companyId': 'store', 'invoiceNumber': 'INV7'},
      },
    );
  }

  @override
  Future<ApiResponse<dynamic>> listSales(
    String token, {
    Map<String, dynamic> query = const {},
  }) async {
    expect(token, 'session');
    expect(query['page'], ++pages);
    if (fail) return const ApiResponse(success: false, message: 'Offline');
    return ApiResponse(
      success: true,
      data: List.generate(
        pages == 1 ? query['limit'] as int : 1,
        (i) => {'id': '$pages-$i', 'companyId': 'store'},
      ),
    );
  }
}

void main() {
  final payload = {
    'id': 'sale',
    'terminalId': 'terminal',
    'items': [
      {'productId': 'local-prod-1', 'unitPrice': 95},
    ],
  };
  test(
    'Uses confirmed server invoice and preserves local item price',
    () async {
      final api = SalesApi();
      final cloud = CloudSales(api, 'session');
      final result = await cloud.create(payload);
      expect(result.data['invoiceNumber'], 'INV7');
      expect(api.posted!['isOffline'], false);
      expect(api.posted!['items'][0]['unitPrice'], 95);
      expect(api.posted!['items'][0]['productId'], isNull);
      api.fail = true;
      expect((await cloud.create(payload)).success, false);
    },
  );
  test('Cloud list loads all pages and marks rows as server sales', () async {
    final rows = await CloudSales(SalesApi(), 'session').list();
    expect(rows.length, 201);
    expect(rows.last['syncStatus'], 'synced');
  });
  test('Network failure and wrong company never return local rows', () async {
    final api = SalesApi()..fail = true;
    await expectLater(CloudSales(api, 'session').list(), throwsStateError);
    api
      ..pages = 0
      ..fail = false
      ..activeCompanyId = 'other';
    final cloud = CloudSales(api, 'session');
    await expectLater(cloud.list(), throwsStateError);
    expect((await cloud.create(payload)).success, false);
  });
}
