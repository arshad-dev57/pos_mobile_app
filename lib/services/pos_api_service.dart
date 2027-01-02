import 'dart:async';
import 'package:http/http.dart' as http;
import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../models/auth_models.dart';

typedef ProductCatalog = ({
  List<Map<String, dynamic>> active,
  List<Map<String, dynamic>> inactive,
});

/// Complete POS & Warehouse HTTP client mirroring `accounting-desktop/src/pos-api.cjs`
/// and `accounting-desktop/src/sales-api.cjs`.
class PosApiService {
  PosApiService._();
  static final PosApiService instance = PosApiService._();

  final ApiClient _api = ApiClient.instance;

  String setActiveCompanyId(String? companyId) =>
      _api.setActiveCompanyId(companyId);

  Future<ApiResponse<dynamic>> listPurchases(
    String token,
    Map<String, dynamic> query,
  ) => _api.authRequest(token, 'GET', '/api/pos/purchases${_qs(query)}');

  Future<ApiResponse<dynamic>> createPurchase(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'POST', '/api/pos/purchases', body: body);

  Future<ApiResponse<dynamic>> payPurchase(
    String token,
    Map<String, dynamic> body,
  ) =>
      _api.authRequest(token, 'POST', '/api/pos/purchase-payments', body: body);

  Future<ApiResponse<dynamic>> uploadProductPhoto(
    String token,
    String company,
    String id,
    String image,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/products/${Uri.encodeComponent(id)}/image',
    companyIdOverride: company,
    body: {'imageBase64': image},
  );

  String get activeCompanyId => _api.activeCompanyId;

  String _qs(Map<String, dynamic> query) {
    final params = <String, String>{};
    query.forEach((k, v) {
      if (v != null && v.toString().trim().isNotEmpty) {
        params[k] = v.toString().trim();
      }
    });
    if (params.isEmpty) return '';
    return '?${Uri(queryParameters: params).query}';
  }

  // ─── Terminals ─────────────────────────────────────────────────────────────
  Future<ApiResponse<dynamic>> listTerminals(
    String token, {
    String? locationId,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/terminals${_qs({'locationId': locationId})}',
  );

  Future<ApiResponse<dynamic>> createTerminal(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'POST', '/api/pos/terminals', body: body);

  Future<ApiResponse<dynamic>> updateTerminal(
    String token,
    String id,
    Map<String, dynamic> body,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/terminals/${Uri.encodeComponent(id)}',
    body: body,
  );

  Future<ApiResponse<dynamic>> deleteTerminal(String token, String id) =>
      _api.authRequest(
        token,
        'DELETE',
        '/api/pos/terminals/${Uri.encodeComponent(id)}',
      );

  // ─── Shifts & Cash Flow ────────────────────────────────────────────────────
  Future<ApiResponse<dynamic>> getCurrentShift(String token) =>
      _api.authRequest(token, 'GET', '/api/pos/shifts/current');

  Future<ApiResponse<dynamic>> getShiftHistory(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/pos/shifts${_qs(query)}');

  Future<ApiResponse<dynamic>> openShift(
    String token, {
    required String terminalId,
    required double openingCash,
    String notes = '',
  }) => _api.authRequest(
    token,
    'POST',
    '/api/pos/shifts/open',
    body: {
      'terminalId': terminalId,
      'openingCash': openingCash,
      'notes': notes,
    },
  );

  Future<ApiResponse<dynamic>> closeShift(
    String token,
    String shiftId,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/pos/shifts/${Uri.encodeComponent(shiftId)}/close',
    body: payload,
  );

  Future<ApiResponse<dynamic>> suspendShift(String token, String shiftId) =>
      _api.authRequest(
        token,
        'POST',
        '/api/pos/shifts/${Uri.encodeComponent(shiftId)}/suspend',
      );

  Future<ApiResponse<dynamic>> resumeShift(String token, String shiftId) =>
      _api.authRequest(
        token,
        'POST',
        '/api/pos/shifts/${Uri.encodeComponent(shiftId)}/resume',
      );

  Future<ApiResponse<dynamic>> reopenShift(String token, String shiftId) =>
      _api.authRequest(
        token,
        'POST',
        '/api/pos/shifts/${Uri.encodeComponent(shiftId)}/reopen',
      );

  Future<ApiResponse<dynamic>> recordCashFlow(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(token, 'POST', '/api/pos/cash-flow', body: payload);

  // ─── Products & Categories & Stock ─────────────────────────────────────────
  Future<ApiResponse<dynamic>> searchProducts(
    String token, {
    String q = '',
    String? categoryId,
    String? locationId,
    int limit = 100,
    bool includeZeroStock = true,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/products/search${_qs({'q': q, 'categoryId': categoryId, 'locationId': locationId, 'limit': limit, 'includeZeroStock': includeZeroStock})}',
  );

  Future<ApiResponse<dynamic>> byBarcode(
    String token,
    String code, {
    String? locationId,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/products/barcode/${Uri.encodeComponent(code)}${_qs({'locationId': locationId})}',
  );

  /// Fetches warehouse products. When [locationId] is set, uses `scope=company`
  /// so the full catalog is returned with **location stock** overlaid onto
  /// `currentStock` / `availableStock` (same as web warehouse location view).
  Future<ApiResponse<ProductCatalog>> fetchAllProducts(
    String token, {
    String? locationId,
  }) async {
    final all = <Map<String, dynamic>>[];
    final loc = (locationId ?? '').trim();
    const pageLimit = 200;
    final inactive = <Map<String, dynamic>>[];
    final ids = <String>{};
    int? expected;
    const incomplete = ApiResponse<ProductCatalog>(
      success: false,
      retryable: true,
      message: 'Product download incomplete. Retry Get from Cloud.',
    );
    for (var page = 1; ; page++) {
      final res = await _api.authRequest(
        token,
        'GET',
        '/api/warehouse/products${_qs({
          // Bulk imports share timestamps. Page by a unique key on both clients.
          'includeInactiveIds': true,
          'sortBy': 'id',
          'sortOrder': 'asc',
          'limit': pageLimit,
          'page': page,
          if (loc.isNotEmpty) 'locationId': loc,
          if (loc.isNotEmpty) 'scope': 'company',
        })}',
        unwrapData: false,
      );
      if (!res.success) {
        return ApiResponse(
          success: false,
          status: res.status,
          message: 'Product page $page failed: ${res.message}',
        );
      }
      final body = res.data;
      if (body is! Map || body['data'] is! List) return incomplete;
      if (page == 1) inactive.addAll(_extractList(body['inactiveProducts']));
      final meta = body['pagination'];
      if (meta is! Map || meta['page'] != page || meta['total'] is! int) {
        return incomplete;
      }
      expected ??= meta['total'] as int;
      if (expected != meta['total'] || expected < 0) return incomplete;
      final rows = _extractList(body);
      if (rows.length != (body['data'] as List).length) return incomplete;
      for (final row in rows) {
        final id = (row['id'] ?? row['_id'] ?? '').toString().trim();
        if (id.isEmpty || !ids.add(id)) return incomplete;
        all.add(row);
      }
      if (ids.length == expected && meta['hasNext'] != true) {
        inactive.removeWhere((row) => ids.contains(row['id']));
        return ApiResponse(
          success: true,
          data: (active: all, inactive: inactive),
        );
      }
      if (rows.isEmpty || ids.length >= expected || meta['hasNext'] == false) {
        return incomplete;
      }
    }
  }

  /// Full company category catalog. Flat list includes every parent and child
  /// with `parentId`; the tree payload is merged so nested children are kept.
  Future<ApiResponse<dynamic>> fetchAllCategories(String token) async {
    final flat = await _api.authRequest(
      token,
      'GET',
      '/api/warehouse/categories',
    );
    final tree = await _api.authRequest(
      token,
      'GET',
      '/api/warehouse/categories?tree=true',
    );
    final merged = <String, Map<String, dynamic>>{};
    void absorb(dynamic raw) {
      for (final row in _extractList(raw)) {
        final id = (row['id'] ?? row['_id'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        final existing = merged[id];
        if (existing == null) {
          merged[id] = row;
          continue;
        }
        // Keep nested children if either payload has them.
        final kids = row['children'] ?? row['subCategories'];
        if (kids is List &&
            kids.isNotEmpty &&
            existing['children'] is! List &&
            existing['subCategories'] is! List) {
          merged[id] = {...existing, ...row};
        }
      }
    }

    if (flat.success) absorb(flat.data);
    if (tree.success) absorb(tree.data);
    if (flat.success || tree.success) {
      return ApiResponse(
        success: true,
        status: flat.success ? flat.status : tree.status,
        message: flat.success ? flat.message : tree.message,
        data: merged.values.toList(),
      );
    }
    return flat;
  }

  Future<ApiResponse<dynamic>> stockIn(
    String token,
    Map<String, dynamic> payload,
  ) =>
      _api.authRequest(token, 'POST', '/api/warehouse/stock/in', body: payload);

  // ─── Sales, Held Sales & Returns ───────────────────────────────────────────
  Future<ApiResponse<dynamic>> completeSale(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(token, 'POST', '/api/pos/sales', body: payload);

  Future<ApiResponse<dynamic>> listSales(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/pos/sales${_qs(query)}');

  Future<ApiResponse<dynamic>> getSale(String token, String id) => _api
      .authRequest(token, 'GET', '/api/pos/sales/${Uri.encodeComponent(id)}');

  Future<ApiResponse<dynamic>> updateSale(
    String token,
    String id,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/sales/${Uri.encodeComponent(id)}',
    body: payload,
  );

  Future<ApiResponse<dynamic>> voidSale(
    String token,
    String id,
    Map<String, dynamic> body,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/pos/sales/${Uri.encodeComponent(id)}/void',
    body: body,
  );

  Future<ApiResponse<dynamic>> binRequest(
    String token, String method, String kind, {String? id, bool restore = false}
  ) => _api.authRequest(
    token, method,
    '/api/pos/bin/$kind${id == null ? '' : '/${Uri.encodeComponent(id)}'}${restore ? '/restore' : ''}',
  );

  Future<ApiResponse<dynamic>> moveItemToBin(String token, String id) =>
      _api.authRequest(token, 'DELETE', '/api/pos/items/${Uri.encodeComponent(id)}');

  Future<ApiResponse<dynamic>> deleteCustomerPayment(String token, String customerId, String source, String id) =>
      _api.authRequest(token,'DELETE','/api/pos/ledger/customer/${Uri.encodeComponent(customerId)}/payments/${Uri.encodeComponent(source)}/${Uri.encodeComponent(id)}');

  Future<ApiResponse<dynamic>> deleteSale(String token, String id) =>
      _api.authRequest(
        token,
        'DELETE',
        '/api/pos/sales/${Uri.encodeComponent(id)}',
      );

  Future<ApiResponse<dynamic>> convertSaleToInvoice(
    String token,
    String id, [
    Map<String, dynamic> body = const {},
  ]) => _api.authRequest(
    token,
    'POST',
    '/api/pos/sales/${Uri.encodeComponent(id)}/convert-to-invoice',
    body: body,
  );

  Future<ApiResponse<dynamic>> syncSales(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(token, 'POST', '/api/pos/sales/sync', body: payload);

  Future<ApiResponse<dynamic>> holdSale(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(token, 'POST', '/api/pos/sales/hold', body: payload);

  Future<ApiResponse<dynamic>> getHeldSales(String token) =>
      _api.authRequest(token, 'GET', '/api/pos/sales/held');

  Future<ApiResponse<dynamic>> deleteHeldSale(String token, String id) =>
      _api.authRequest(
        token,
        'DELETE',
        '/api/pos/sales/held/${Uri.encodeComponent(id)}',
      );

  Future<ApiResponse<dynamic>> createReturn(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(token, 'POST', '/api/pos/returns', body: payload);

  Future<ApiResponse<dynamic>> listReturns(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/pos/returns${_qs(query)}');

  // ─── Customers & Suppliers ─────────────────────────────────────────────────
  Future<ApiResponse<dynamic>> customerStats(String token) => _api.authRequest(
    token, 'GET', '/api/warehouse/customers/stats',
    timeout: const Duration(seconds: 5),
  );

  Future<ApiResponse<dynamic>> setItemStatus(String token, String id, bool active) =>
      _api.authRequest(token, 'PATCH',
        '/api/pos/items/${Uri.encodeComponent(id)}/status', body: {'isActive': active});

  Future<ApiResponse<dynamic>> customerCredit(String token) => _api.authRequest(
    token,
    'GET',
    '/api/warehouse/customers/pos-credit',
    timeout: const Duration(seconds: 5),
  );

  Future<ApiResponse<List<Map<String, dynamic>>>> fetchAllCustomers(
    String token,
  ) async {
    final all = <Map<String, dynamic>>[];
    final ids = <String>{};
    final company = activeCompanyId;
    int? expected;
    for (var page = 1; ; page++) {
      final res = await _api.authRequest(
        token,
        'GET',
        '/api/warehouse/customers?sortBy=customerNumber&sortOrder=asc&limit=250&page=$page',
        companyIdOverride: company,
        unwrapData: false,
      );
      if (company.isEmpty || company != activeCompanyId) {
        return const ApiResponse(success: false, message: 'Select the active company and retry.');
      }
      if (!res.success) {
        return ApiResponse(success: false, status: res.status, message: res.message);
      }
      final body = res.data;
      final meta = body is Map ? body['pagination'] : null;
      if (body is! Map || body['data'] is! List || meta is! Map ||
          meta['page'] != page || meta['total'] is! int || meta['hasNext'] is! bool) {
        break;
      }
      expected ??= meta['total'] as int;
      if (meta['total'] != expected) break;
      for (final row in body['data'] as List) {
        final balance = row is Map ? double.tryParse('${row['balance']}') : null;
        if (row is! Map || row['id'] is! String || !ids.add(row['id']) ||
            balance == null || !balance.isFinite ||
            (row['companyId'] != null && row['companyId'] != company)) {
          return const ApiResponse(success: false, message: 'Invalid customer or missing API balance.');
        }
        all.add({...Map<String, dynamic>.from(row), 'accountBalance': balance});
      }
      if (meta['hasNext'] == false && all.length == expected) {
        return ApiResponse(success: true, data: all);
      }
      if (meta['hasNext'] != true || all.length >= expected || (body['data'] as List).isEmpty) break;
    }
    return const ApiResponse(success: false, message: 'Incomplete customer list. Please retry.');
  }

  Future<ApiResponse<dynamic>> searchCustomers(
    String token,
    String q, {
    int limit = 20,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/warehouse/customers/search?q=${Uri.encodeQueryComponent(q)}&limit=$limit',
  );

  Future<ApiResponse<dynamic>> customerPage(String token, int page, String search,
      String filter) => _api.authRequest(token, 'GET', '/api/warehouse/customers${_qs({
        'page': page, 'limit': 20, 'search': search, 'sortBy':'name', 'sortOrder':'asc',
        'balanceSource':'pos-ledger',
        if (filter=='owes') 'balanceFilter':'receivable',
        if (filter=='points') 'pointsOnly':true,
      })}', unwrapData:false);

  Future<ApiResponse<dynamic>> createCustomer(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/warehouse/customers',
    body: payload,
  );

  Future<ApiResponse<dynamic>> updateCustomer(
    String token,
    String customerId,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/warehouse/customers/${Uri.encodeComponent(customerId)}',
    body: payload,
  );

  Future<ApiResponse<dynamic>> getNextCustomerNumber(String token) =>
      _api.authRequest(token, 'GET', '/api/warehouse/customers/next-number');

  Future<ApiResponse<dynamic>> getCustomerCreditInfo(
    String token,
    String customerId,
  ) => _api.authRequest(
    token,
    'GET',
    '/api/warehouse/customers/${Uri.encodeComponent(customerId)}/credit-info',
  );

  Future<ApiResponse<List<Map<String, dynamic>>>> fetchAllSuppliers(
    String token,
  ) async {
    final all = <Map<String, dynamic>>[];
    for (var page = 1; page <= 100; page += 1) {
      final res = await _api.authRequest(
        token,
        'GET',
        '/api/warehouse/supplier?limit=100&page=$page',
      );
      if (!res.success) {
        if (page == 1) {
          final fallback = await _api.authRequest(
            token,
            'GET',
            '/api/warehouse/supplier?limit=2000',
          );
          return ApiResponse(
            success: fallback.success,
            status: fallback.status,
            message: fallback.message,
            data: _extractList(fallback.data, key: 'suppliers'),
          );
        }
        break;
      }
      final rows = _extractList(res.data, key: 'suppliers');
      all.addAll(rows);
      if (rows.length < 100) break;
    }
    return ApiResponse(success: true, data: all);
  }

  Future<ApiResponse<dynamic>> createSupplier(
    String token,
    Map<String, dynamic> payload,
  ) =>
      _api.authRequest(token, 'POST', '/api/warehouse/supplier', body: payload);

  Future<ApiResponse<dynamic>> updateSupplier(
    String token,
    String id,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/warehouse/supplier/${Uri.encodeComponent(id)}',
    body: payload,
  );

  Future<ApiResponse<dynamic>> supplierPage(String token,int page,String search,String status) =>
      _api.authRequest(token,'GET','/api/warehouse/supplier${_qs({'page':page,'limit':20,'search':search,'status':status,'balanceSource':'pos-ledger'})}',unwrapData:false);

  Future<ApiResponse<dynamic>> recentSalePrices(String token,String id,{int limit=5}) =>
      _api.authRequest(token,'GET','/api/pos/items/${Uri.encodeComponent(id)}/sale-prices?limit=$limit');

  Future<ApiResponse<dynamic>> deleteCustomer(String token,String id) =>
      _api.authRequest(token,'DELETE','/api/warehouse/customers/${Uri.encodeComponent(id)}');

  Future<ApiResponse<dynamic>> deleteSupplier(String token, String id) =>
      _api.authRequest(
        token,
        'DELETE',
        '/api/warehouse/supplier/${Uri.encodeComponent(id)}',
      );

  // ─── Reports, Tax, Users, Audit, Settings ──────────────────────────────────
  Future<ApiResponse<dynamic>> getShiftReport(String token, String shiftId) =>
      _api.authRequest(
        token,
        'GET',
        '/api/pos/reports/shift/${Uri.encodeComponent(shiftId)}',
      );

  Future<ApiResponse<dynamic>> getDailyReport(
    String token, {
    String? date,
    String? locationId,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/reports/daily${_qs({'date': date, 'locationId': locationId})}',
  );

  Future<ApiResponse<dynamic>> verifyManager(
    String token,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/pos/auth/verify-manager',
    body: payload,
  );

  Future<ApiResponse<dynamic>> listCompanyUsers(String token) =>
      _api.authRequest(token, 'GET', '/api/admin/users');

  Future<ApiResponse<dynamic>> createCompanyUser(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'POST', '/api/admin/users', body: body);

  Future<ApiResponse<dynamic>> updateCompanyUser(
    String token,
    String userId,
    Map<String, dynamic> body,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/admin/users/${Uri.encodeComponent(userId)}',
    body: body,
  );

  Future<ApiResponse<dynamic>> listAuditLogs(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/pos/audit-logs${_qs(query)}');

  Future<ApiResponse<dynamic>> saveItemCodes(
    String token,
    String company,
    bool enabled,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/item-codes',
    companyIdOverride: company,
    body: {'itemCodesEnabled': enabled},
    timeout: const Duration(seconds: 12),
  );

  Future<ApiResponse<dynamic>> saveCharges(
    String token,
    String companyId,
    Map<String, bool> flags,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/additional-charges',
    companyIdOverride: companyId,
    body: flags,
    timeout: const Duration(seconds: 12),
  );

  Future<ApiResponse<dynamic>> documentSettings(String token,String company,[Map<String,dynamic>? change]) =>
      _api.authRequest(token,change==null?'GET':'PUT','/api/pos/document-settings',companyIdOverride:company,body:change);

  Future<ApiResponse<dynamic>> printSettings(
    String token,
    String companyId,
    String? mode,
  ) => _api.authRequest(
    token,
    mode == null ? 'GET' : 'PUT',
    '/api/pos/print-settings',
    companyIdOverride: companyId,
    body: mode == null ? null : {'salePrintMode': mode},
    timeout: Duration(seconds: mode == null ? 4 : 12),
  );

  Future<ApiResponse<dynamic>> getReceiptSettings(String token) =>
      _api.authRequest(token, 'GET', '/api/pos/receipt-settings');

  Future<ApiResponse<dynamic>> updateReceiptSettings(
    String token,
    Map<String, dynamic> body, {String? company}
  ) => _api.authRequest(token, 'PUT', '/api/pos/receipt-settings', body: body,companyIdOverride:company);

  Future<ApiResponse<dynamic>> getProfile(String token) =>
      _api.authRequest(token, 'GET', '/api/profile');

  Future<ApiResponse<dynamic>> updateProfile(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'PUT', '/api/profile', body: body);

  Future<ApiResponse<dynamic>> getCurrentCompany(String token) =>
      _api.authRequest(token, 'GET', '/api/companies/current');

  Future<ApiResponse<dynamic>> updateCurrentCompany(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'PATCH', '/api/companies/current', body: body);

  Future<ApiResponse<dynamic>> fetchSessionStatus(String token) =>
      _api.authRequest(token, 'GET', '/api/users/session-status');

  Future<ApiResponse<dynamic>> listLocations(String token) =>
      _api.authRequest(token, 'GET', '/api/warehouse/locations');

  Future<ApiResponse<dynamic>> fetchTaxContext(String token) =>
      _api.authRequest(token, 'GET', '/api/tax/context');

  Future<ApiResponse<dynamic>> setTaxEnabled(String token, bool enabled) =>
      _api.authRequest(
        token,
        'PUT',
        '/api/tax/enabled',
        body: {'enabled': enabled},
      );

  // ─── Master Data Sync ──────────────────────────────────────────────────────
  Future<ApiResponse<dynamic>> getCatalogSnapshot(
    String token, {
    String since = '',
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/catalog${_qs({'since': since})}',
  );

  Future<ApiResponse<dynamic>> partyLedger(
    String token,
    String kind,
    String id,
    String version,
    [Map<String,dynamic>? pageQuery]
  ) => _api.authRequest(
    token,
    'GET',
    '/api/pos/ledger/$kind/${Uri.encodeComponent(id)}${_qs(pageQuery ?? {'version':version})}',
  );

  Future<ApiResponse<dynamic>> checkCatalog(
    String token,
    Map<String, dynamic> body, {
    Duration timeout = const Duration(seconds: 45),
  }) => _api.authRequest(
    token,
    'POST',
    '/api/pos/sync/master-data/check',
    body: body,
    timeout: timeout,
  );

  Future<ApiResponse<dynamic>> pullMasterData(
    String token, {
    String? cursor,
    int? limit,
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/sync/master-data${_qs({'cursor': cursor, 'limit': limit})}',
  );

  Future<ApiResponse<dynamic>> pushMasterData(
    String token,
    Map<String, dynamic> records,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/pos/sync/master-data/push',
    body: {'records': records},
  );

  Future<ApiResponse<dynamic>> publishMasterData(
    String token,
    Map<String, dynamic> records,
  ) => _api.authRequest(
    token,
    'POST',
    '/api/pos/sync/master-data/sync',
    body: {'records': records},
  );

  // ─── Restaurant, Recipes & Notifications ───────────────────────────────────
  Future<ApiResponse<dynamic>> getKitchenOrders(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/restaurant/orders/kitchen${_qs(query)}',
  );

  Future<ApiResponse<dynamic>> getReadyOrders(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(
    token,
    'GET',
    '/api/pos/restaurant/orders/ready${_qs(query)}',
  );

  Future<ApiResponse<dynamic>> getKitchenStations(String token) =>
      _api.authRequest(token, 'GET', '/api/pos/restaurant/kitchen-stations');

  Future<ApiResponse<dynamic>> markOrderPreparing(
    String token,
    String orderId, [
    Map<String, dynamic> body = const {},
  ]) => _api.authRequest(
    token,
    'POST',
    '/api/pos/restaurant/orders/${Uri.encodeComponent(orderId)}/preparing',
    body: body,
  );

  Future<ApiResponse<dynamic>> markOrderReady(
    String token,
    String orderId, [
    Map<String, dynamic> body = const {},
  ]) => _api.authRequest(
    token,
    'POST',
    '/api/pos/restaurant/orders/${Uri.encodeComponent(orderId)}/ready',
    body: body,
  );

  Future<ApiResponse<dynamic>> markOrderPaid(
    String token,
    String orderId, [
    Map<String, dynamic> body = const {},
  ]) => _api.authRequest(
    token,
    'POST',
    '/api/pos/restaurant/orders/${Uri.encodeComponent(orderId)}/paid',
    body: body,
  );

  Future<ApiResponse<dynamic>> createRestaurantOrder(
    String token,
    Map<String, dynamic> body,
  ) =>
      _api.authRequest(token, 'POST', '/api/pos/restaurant/orders', body: body);

  Future<ApiResponse<dynamic>> getNotifications(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/notifications${_qs(query)}');

  Future<ApiResponse<dynamic>> getRecipe(String token, String menuProductId) =>
      _api.authRequest(
        token,
        'GET',
        '/api/pos/recipes/${Uri.encodeComponent(menuProductId)}',
      );

  Future<ApiResponse<dynamic>> saveRecipe(
    String token,
    String menuProductId,
    Map<String, dynamic> payload,
  ) => _api.authRequest(
    token,
    'PUT',
    '/api/pos/recipes/${Uri.encodeComponent(menuProductId)}',
    body: payload,
  );

  Future<ApiResponse<dynamic>> deleteRecipe(
    String token,
    String menuProductId,
  ) => _api.authRequest(
    token,
    'DELETE',
    '/api/pos/recipes/${Uri.encodeComponent(menuProductId)}',
  );

  // ─── POS Accounts Sync ─────────────────────────────────────────────────────
  Future<ApiResponse<dynamic>> syncPosAccounts(
    String token,
    Map<String, dynamic> body,
  ) => _api.authRequest(token, 'POST', '/api/pos/accounts/sync', body: body);

  Future<ApiResponse<dynamic>> getPosAccountMappings(String token) =>
      _api.authRequest(token, 'GET', '/api/pos/accounts/mappings');

  Future<ApiResponse<dynamic>> getSyncedPosAccounts(
    String token, {
    Map<String, dynamic> query = const {},
  }) => _api.authRequest(token, 'GET', '/api/pos/accounts/synced${_qs(query)}');

  // ─── Connectivity Probe ────────────────────────────────────────────────────
  /// The device can reach localhost even in airplane mode. Check the public
  /// backend without credentials and bypass any cached response.
  Future<bool> salesReachable() async {
    final uri = Uri.parse(AppConfig.defaultApiUrl).replace(
      queryParameters: {
        'probe': DateTime.now().microsecondsSinceEpoch.toString(),
      },
    );
    try {
      final response = await http.get(uri).timeout(const Duration(seconds: 4));
      return response.statusCode == 200 &&
          response.body.contains('API is running');
    } catch (_) {
      return false;
    }
  }

  Future<bool> checkConnectivity(String token) async {
    final base = AppConfig.resolveApiUrl();
    for (final path in ['/', '/api/health/prisma']) {
      try {
        final res = await http
            .get(
              Uri.parse('$base$path'),
              headers: {
                'Accept': 'application/json',
                if (token.isNotEmpty) 'Authorization': 'Bearer $token',
              },
            )
            .timeout(const Duration(seconds: 12));
        if (res.statusCode > 0) return true;
      } catch (_) {
        // try next probe
      }
    }
    return false;
  }

  List<Map<String, dynamic>> _extractList(dynamic data, {String? key}) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (data is Map) {
      final candidates = [
        if (key != null) data[key],
        data['data'],
        data['items'],
        data['products'],
        data['rows'],
      ];
      for (final c in candidates) {
        if (c is List) {
          return c
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    }
    return const [];
  }
}
