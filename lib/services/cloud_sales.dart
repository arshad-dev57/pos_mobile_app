import '../models/auth_models.dart';
import 'pos_api_service.dart';

class CloudSales {
  CloudSales(this.api, this.token) : company = api.activeCompanyId;
  final PosApiService api;
  final String token;
  final String company;

  bool get active =>
      token.isNotEmpty && company.isNotEmpty && company == api.activeCompanyId;
  static const signIn = 'Sign in and select a company to access sales.';

  Future<ApiResponse<dynamic>> create(Map<String, dynamic> payload) async {
    if (!active) return const ApiResponse(success: false, message: signIn);
    final terminal = payload['terminalId']?.toString() ?? '';
    if (terminal.isEmpty ||
        terminal.startsWith('local-term-') ||
        terminal == 'default-terminal' ||
        '${payload['shiftId']}'.startsWith('local-shift-')) {
      return const ApiResponse(
        success: false,
        message: 'Open a shift online before saving a sale.',
      );
    }
    final localCustomer = '${payload['customerId']}'.startsWith('local-');
    if (localCustomer && payload['isCredit'] == true) {
      return const ApiResponse(
        success: false,
        message: 'Sync this customer before making a credit sale.',
      );
    }
    // Device-only products have no cloud foreign key. Keep their sale details.
    final result = await api.completeSale(token, {
      ...payload,
      if (localCustomer) 'customerId': null,
      'items': [
        for (final item in payload['items'] as List)
          if ('${item['productId']}'.startsWith('local-prod-'))
            {
              ...item as Map,
              'productId': null,
              'productUnitId': null,
              'isCustom': true,
            }
          else
            item,
      ],
      'isOffline': false,
    });
    if (!result.success) return result;
    final data = result.data;
    final sale = data is Map ? data['sale'] : null;
    if (!active ||
        sale is! Map ||
        sale['id'] == null ||
        sale['companyId'] != company) {
      return const ApiResponse(
        success: false,
        message: 'Sale could not be confirmed. Check Sales before retrying.',
      );
    }
    return ApiResponse(success: true, data: Map<String, dynamic>.from(sale));
  }

  Future<List<Map<String, dynamic>>> list() async {
    const limit = 200;
    final rows = <String, Map<String, dynamic>>{};
    for (var page = 1; ; page++) {
      if (!active) throw StateError(signIn);
      final result = await api.listSales(
        token,
        query: {'page': page, 'limit': limit},
      );
      if (!active) throw StateError(signIn);
      if (!result.success) throw StateError(result.message);
      final batch = result.data;
      if (batch is! List) throw StateError('Invalid sales response.');
      final before = rows.length;
      for (final sale in batch) {
        if (sale is! Map ||
            sale['companyId'] != company ||
            sale['id'] == null) {
          throw StateError('Could not verify sales for this company.');
        }
        rows[sale['id'].toString()] = {
          ...Map<String, dynamic>.from(sale),
          'syncStatus': 'synced',
        };
      }
      if (batch.length < limit) return rows.values.toList();
      if (before == rows.length) {
        throw StateError('Could not load the next sales page.');
      }
    }
  }
}
