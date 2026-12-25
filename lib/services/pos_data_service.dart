import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../controllers/auth_controller.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/storage/auth_store.dart';
import '../core/utils/business_day.dart';
import '../models/auth_models.dart';
import 'master_sync_service.dart';
import 'pos_api_service.dart';
import 'stock_alert_service.dart';

/// Unified POS data service combining API calls with local SQLite & JSON caches/queues.
/// Mirrors the IPC handlers in `accounting-desktop/src/main.cjs`.
class PosDataService {
  PosDataService._();
  static final PosDataService instance = PosDataService._();

  final AuthController _auth = AuthController.instance;
  final AuthStore _authStore = AuthStore.instance;
  final PosApiService _api = PosApiService.instance;
  final LocalDb _localDb = LocalDb.instance;
  final MasterSqliteDb _sqlite = MasterSqliteDb.instance;
  String _lastPushDetail = '';

  /// Why the last push left sales pending, if it did.
  String get lastPushDetail => _lastPushDetail;

  Future<String> _token() async {
    final s = _auth.session ?? await _authStore.getValidSession();
    return s?.accessToken ?? '';
  }

  // ─── Products & Categories ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> loadProducts({
    String query = '',
    String? categoryId,
    List<String>? categoryIds,
    String stockFilter = 'all',
    int limit = 200,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    // Retail pages are local-only. forceRefresh is used by Get from Cloud only.
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        String? locId;
        try {
          final shift = await _localDb.getActiveShift();
          locId = (shift?['locationId'] ??
                  (shift?['terminal'] is Map
                      ? (shift!['terminal'] as Map)['locationId']
                      : '') ??
                  '')
              .toString()
              .trim();
          if (locId.isEmpty) locId = null;
        } catch (_) {
          locId = null;
        }
        await MasterSyncService.instance.refreshCatalog(
          token,
          forceFull: true,
          locationId: locId,
        );
      }
    }

    // One-shot repair per DB: location overlay left stock_quantity=0 while
    // companyStock in raw_json still has qty.
    if (offset == 0 && query.trim().isEmpty && stockFilter == 'all') {
      try {
        final done =
            await _sqlite.getSyncMeta('stock_company_repair_v1') ?? '';
        if (done != '1') {
          await _sqlite.repairStockFromCompanyField();
          await _sqlite.setSyncMeta('stock_company_repair_v1', '1');
        }
      } catch (_) {/* ignore */}
    }

    final local = await _sqlite.getProducts(
      query: query,
      categoryId: categoryId,
      categoryIds: categoryIds,
      stockFilter: stockFilter,
      limit: limit,
      offset: offset,
    );
    // Filtered / empty SQLite results are valid — do not replace with the
    // unfiltered JSON cache (that made product search look broken).
    final hasFilter = query.trim().isNotEmpty ||
        stockFilter != 'all' ||
        (categoryId != null && categoryId.isNotEmpty) ||
        (categoryIds != null && categoryIds.isNotEmpty);
    if (local.isNotEmpty || hasFilter || _sqlite.isOpen) return local;
    return _localDb.getProductsCache();
  }

  Future<Map<String, int>> getProductStats() => _sqlite.getProductStats();

  Future<Map<String, dynamic>?> findProductByBarcode(String code) async {
    // Local catalog only — Get from Cloud seeds barcodes into SQLite.
    return _sqlite.getProductByBarcode(code);
  }

  Future<List<Map<String, dynamic>>> loadCategories({
    bool forceRefresh = false,
  }) async {
    // forceRefresh = Get from Cloud only. Pages always read local.
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        await _pullCategoriesFromCloud(token);
      }
    }
    final local = await _sqlite.getCategories();
    if (local.isNotEmpty) return local;
    return _localDb.getCategoriesCache();
  }

  /// Pull every cloud category + subcategory and store them locally.
  /// Unsynced local rows (PENDING / FAILED / LOCAL) are left untouched.
  Future<int> _pullCategoriesFromCloud(String token) async {
    final res = await _api.fetchAllCategories(token);
    if (!res.success) {
      debugPrint('[GetCloud] categories fetch failed: ${res.message}');
      return 0;
    }
    final raw = _asMapList(res.data, keys: ['categories', 'data', 'items']);
    final split = _splitCategoryCatalog(raw);
    if (split.categories.isEmpty && split.subcategories.isEmpty) {
      debugPrint('[GetCloud] categories fetch returned 0 rows');
      return 0;
    }

    final pending = await _sqlite.getPendingMasterData();
    final lockedIds = <String>{
      for (final row in [
        ...(pending['categories'] ?? const []),
        ...(pending['subcategories'] ?? const []),
      ])
        (row['id'] ?? '').toString().trim(),
    }..removeWhere((id) => id.isEmpty);

    final cats = split.categories
        .where((c) => !lockedIds.contains((c['id'] ?? '').toString()))
        .toList();
    final subs = split.subcategories
        .where((s) => !lockedIds.contains((s['id'] ?? '').toString()))
        .toList();

    if (cats.isNotEmpty) await _sqlite.upsertCategories(cats);
    if (subs.isNotEmpty) await _sqlite.upsertSubcategories(subs);

    final stored = await _sqlite.getCategories();
    if (stored.isNotEmpty) {
      await _localDb.saveCategoriesCache(stored);
    }
    debugPrint(
      '[GetCloud] categories pulled cats=${split.categories.length} '
      'subs=${split.subcategories.length} stored=${stored.length}',
    );
    return stored.length;
  }

  ({List<Map<String, dynamic>> categories, List<Map<String, dynamic>> subcategories})
      _splitCategoryCatalog(List<Map<String, dynamic>> rows) {
    final categories = <Map<String, dynamic>>[];
    final subcategories = <Map<String, dynamic>>[];
    final seen = <String>{};

    void walk(List<dynamic> nodes, String inheritedParent) {
      for (final node in nodes) {
        if (node is! Map) continue;
        final map = Map<String, dynamic>.from(node);
        final id = (map['id'] ?? map['_id'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        if (!seen.contains(id)) {
          seen.add(id);

          final rawParent =
              (map['parentId'] ?? map['parent_id'] ?? map['categoryId'] ?? '')
                  .toString()
                  .trim();
          final parentId =
              (rawParent.isNotEmpty && rawParent.toLowerCase() != 'null')
                  ? rawParent
                  : inheritedParent;
          final image = (map['mainImage'] ??
                  map['image'] ??
                  map['imageUrl'] ??
                  '')
              .toString();
          final record = {
            ...map,
            'id': id,
            'name': (map['name'] ?? '').toString(),
            'code': (map['code'] ?? '').toString(),
            'description': (map['description'] ?? '').toString(),
            'image': image,
            'imageUrl': image,
            'isActive': map['isActive'] != false,
            'isDeleted': map['isDeleted'] == true,
            'updatedAt': map['updatedAt'],
            'syncId': (map['syncId'] ?? id).toString(),
            'syncStatus': 'SYNCED',
          };
          record.remove('children');
          record.remove('subCategories');
          record.remove('_count');

          if (parentId.isEmpty) {
            categories.add(record);
          } else {
            subcategories.add({
              ...record,
              'parentId': parentId,
              'categoryId': parentId,
            });
          }
        }

        final kids = map['children'] ?? map['subCategories'];
        if (kids is List && kids.isNotEmpty) {
          walk(kids, id);
        }
      }
    }

    walk(rows, '');
    return (categories: categories, subcategories: subcategories);
  }

  // ─── Customers & Suppliers ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> loadCustomers({
    String query = '',
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        final res = await _api.fetchAllCustomers(token);
        if (res.success && res.data != null) {
          final merged = await _mergePendingCustomers(res.data!);
          await _sqlite.upsertCustomers(merged);
          await _localDb.saveCustomersCache(merged);
        }
      }
    }
    final local = await _sqlite.getCustomers(query: query);
    if (local.isNotEmpty) return local;
    final term = query.trim().toLowerCase();
    if (term.isNotEmpty && _sqlite.isOpen &&
        (await _sqlite.getCustomers(limit: 1)).isNotEmpty) {
      return const [];
    }
    final cached = await _localDb.getCustomersCache();
    if (term.isEmpty) return cached;
    final separators = RegExp(r'[+()\s-]');
    final digits = term.replaceAll(separators, '');
    final phoneQuery = RegExp(r'^\d+$').hasMatch(digits);
    return cached.where((row) {
      final phone = (row['phone'] ?? '').toString();
      return (phoneQuery && phone.replaceAll(separators, '').contains(digits)) ||
          ['name', 'phone', 'email'].any((field) =>
              (row[field] ?? '').toString().toLowerCase().contains(term));
    }).toList();
  }

  Map<String, dynamic> _customerCloudPayload(Map<String, dynamic> payload) {
    final company = (payload['company'] ?? payload['companyName'] ?? '').toString();
    return {
      ...payload,
      if (company.isNotEmpty) 'company': company,
      if (payload['companyName'] != null) 'companyName': payload['companyName'],
    };
  }

  Future<String> nextCustomerNumber() async {
    final token = await _token();
    if (token.isEmpty) return '';
    final res = await _api.getNextCustomerNumber(token);
    if (!res.success || res.data is! Map) return '';
    return (res.data['customerNumber'] ?? '').toString();
  }

  Future<ApiResponse<dynamic>> createCustomer(Map<String, dynamic> payload) async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.createCustomer(token, _customerCloudPayload(payload));
      if (res.success && res.data is Map) {
        final serverMap = Map<String, dynamic>.from(res.data as Map);
        await _storeCustomer(serverMap);
        return res;
      }
      if (res.status != null && !res.retryable) return res;
    }
    final id = payload['id'] ?? 'local-cust-${DateTime.now().millisecondsSinceEpoch}';
    final record = {...payload, 'id': id};
    await _storeCustomer(record);
    await _localDb.addCustomerActionToQueue({'action': 'upsert', 'payload': record});
    return ApiResponse(success: true, data: record, message: 'Customer saved locally');
  }

  Future<void> _storeCustomer(Map<String, dynamic> record) async {
    final id = (record['id'] ?? record['_id']).toString();
    await _sqlite.upsertCustomers([record]);
    final cached = await _localDb.getCustomersCache();
    final idx = cached.indexWhere((c) => c['id'].toString() == id);
    if (idx >= 0) {
      cached[idx] = record;
    } else {
      cached.insert(0, record);
    }
    await _localDb.saveCustomersCache(cached);
  }

  Future<ApiResponse<dynamic>> updateCustomer(
    String customerId,
    Map<String, dynamic> payload,
  ) async {
    final id = customerId.trim();
    if (id.isEmpty) {
      return const ApiResponse(success: false, message: 'Customer id is required');
    }
    final record = {...payload, 'id': id};
    await _sqlite.upsertCustomers([record]);
    final cached = await _localDb.getCustomersCache();
    final idx = cached.indexWhere((c) => c['id'].toString() == id);
    if (idx >= 0) {
      cached[idx] = {...cached[idx], ...record};
    } else {
      cached.insert(0, record);
    }
    await _localDb.saveCustomersCache(cached);

    final token = await _token();
    final localOnly = id.startsWith('local-cust-') || RegExp(r'^c\d+$').hasMatch(id);
    if (token.isNotEmpty && !localOnly) {
      final res = await _api.updateCustomer(token, id, _customerCloudPayload(payload));
      if (res.success && res.data is Map) {
        final serverMap = Map<String, dynamic>.from(res.data as Map);
        await _sqlite.upsertCustomers([serverMap]);
        return res;
      }
      if (res.status != null && !res.retryable) return res;
    }
    await _localDb.addCustomerActionToQueue({'action': 'upsert', 'payload': record});
    return ApiResponse(success: true, data: record, message: 'Customer saved locally');
  }

  /// Local-first product save — never waits on API.
  /// Cloud upload happens later via Settings → Push / [pushAllPendingLocalData].
  Future<ApiResponse<dynamic>> saveProduct(Map<String, dynamic> product) async {
    final id = (product['id'] ??
            'local-prod-${DateTime.now().millisecondsSinceEpoch}')
        .toString();
    final syncId = (product['syncId'] ?? id).toString();
    final record = {
      ...product,
      'id': id,
      'syncId': syncId,
      'syncStatus': 'PENDING',
      'updatedAt': DateTime.now().toIso8601String(),
      // Explicit local image edit — may clear; cloud sync must not wipe otherwise.
      '_localImageUpdate': true,
    };
    await _sqlite.upsertProducts([record]);
    unawaited(StockAlertService.instance.checkAndNotify());
    return ApiResponse(
      success: true,
      data: record,
      message: 'Product saved locally — push to sync',
    );
  }

  Future<void> deleteProduct(String id) async {
    await _sqlite.markProductDeleted(id);
    // Deletion stays PENDING locally; Push to Cloud uploads it.
  }

  /// Local-first category save — never waits on API.
  Future<ApiResponse<dynamic>> saveCategory(Map<String, dynamic> category) async {
    final id = (category['id'] ??
            'local-cat-${DateTime.now().millisecondsSinceEpoch}')
        .toString();
    final parentId = (category['parentId'] ?? category['categoryId'] ?? '')
        .toString()
        .trim();
    final record = {
      ...category,
      'id': id,
      'syncId': (category['syncId'] ?? id).toString(),
      'syncStatus': 'PENDING',
      'updatedAt': DateTime.now().toIso8601String(),
      // Category images stay POS-local; flag allows clear on local edit.
      '_localImageUpdate': true,
    };
    if (parentId.isNotEmpty) {
      // Subcategories live in their own table (Sell sidebar + master sync).
      await _sqlite.upsertSubcategories([
        {
          ...record,
          'categoryId': parentId,
          'parentId': parentId,
        },
      ]);
    } else {
      await _sqlite.upsertCategories([record]);
    }
    return ApiResponse(
      success: true,
      data: record,
      message: 'Category saved locally — push to sync',
    );
  }

  Future<void> deleteCategory(String id) async {
    await _sqlite.markCategoryDeleted(id);
    // Deletion stays PENDING locally; Push to Cloud uploads it.
  }

  Future<ApiResponse<dynamic>> submitStockIn(Map<String, dynamic> payload) async {
    final productId = (payload['productId'] ?? '').toString();
    final qty = double.tryParse('${payload['quantity'] ?? 0}') ?? 0;
    final localPayload = {
      ...payload,
      'reference': (payload['reference'] ?? '').toString(),
      'idempotencyKey': (payload['idempotencyKey'] ??
              'stockin-$productId-${DateTime.now().millisecondsSinceEpoch}')
          .toString(),
    };

    if (productId.isNotEmpty && qty > 0) {
      await _sqlite.adjustProductStock(productId, qty);
    }
    final movements = await _localDb.getStockMovements();
    movements.insert(0, {
      ...localPayload,
      'id': 'stk-${DateTime.now().millisecondsSinceEpoch}',
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _localDb.saveStockMovements(movements);
    await _localDb.addStockActionToQueue(localPayload);
    return const ApiResponse(
      success: true,
      message: 'Stock updated locally (queued for sync)',
    );
  }

  Future<List<Map<String, dynamic>>> loadStockMovements() =>
      _localDb.getStockMovements();

  Future<ApiResponse<dynamic>> saveSupplier(
    Map<String, dynamic> supplier, {
    bool isEdit = false,
  }) async {
    final id = (supplier['id'] ?? 'local-sup-${DateTime.now().millisecondsSinceEpoch}').toString();
    final record = {...supplier, 'id': id};
    final cached = await _localDb.getSuppliersCache();
    final idx = cached.indexWhere((s) => s['id'].toString() == id);
    if (idx >= 0) {
      cached[idx] = record;
    } else {
      cached.insert(0, record);
    }
    await _localDb.saveSuppliersCache(cached);

    final token = await _token();
    if (token.isNotEmpty) {
      final res = isEdit && !id.startsWith('local-sup-')
          ? await _api.updateSupplier(token, id, supplier)
          : await _api.createSupplier(token, supplier);
      if (res.success) return res;
      if (res.status != null && !res.retryable) return res;
    }
    await _localDb.addSupplierActionToQueue({
      'action': isEdit ? 'update' : 'create',
      'id': id,
      'payload': record,
    });
    return ApiResponse(success: true, data: record, message: 'Supplier saved locally');
  }

  Future<void> deleteSupplier(String id) async {
    final cached = await _localDb.getSuppliersCache();
    cached.removeWhere((s) => s['id'].toString() == id);
    await _localDb.saveSuppliersCache(cached);
    final token = await _token();
    if (token.isNotEmpty && !id.startsWith('local-sup-')) {
      await _api.deleteSupplier(token, id);
    } else {
      await _localDb.addSupplierActionToQueue({'action': 'delete', 'id': id});
    }
  }

  Future<List<Map<String, dynamic>>> loadSuppliers({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        final res = await _api.fetchAllSuppliers(token);
        if (res.success && res.data != null) {
          final merged = await _mergePendingSuppliers(res.data!);
          await _localDb.saveSuppliersCache(merged);
        }
      }
    }
    return _localDb.getSuppliersCache();
  }

  // ─── Sales, Held Sales & Returns ───────────────────────────────────────────
  Future<Map<String, dynamic>?> versionedSale(Map<String, dynamic> sale) async {
    if (sale['syncStatus'] != 'synced' || sale['updatedAt'] != null) {
      return sale;
    }
    final result = await _api.getSale(await _token(), sale['id'].toString());
    if (!result.success || result.data is! Map) return null;
    final server = Map<String, dynamic>.from(result.data as Map);
    if (server['updatedAt'] == null ||
        server['status'] != 'Completed' ||
        server['invoiceId'] != null ||
        server['orderId'] != null) {
      return null;
    }
    return {...server, 'syncStatus': 'synced'};
  }

  bool _changingSales = false;

  static Map<String, double> stockChange(Map original, Map edited) {
    final delta = <String, double>{};
    void add(Map sale, int sign) {
      for (final item in (sale['items'] as List).whereType<Map>()) {
        final id = (item['productId'] ?? '').toString();
        if (id.isEmpty || item['isCustom'] == true) continue;
        final qty = double.parse('${item['quantity'] ?? item['qty']}');
        final factor =
            double.tryParse(
              '${item['conversionFactor'] ?? item['salesConversionFactor']}',
            ) ??
            1;
        final base =
            double.tryParse('${item['baseQuantity']}') ??
            qty * (factor > 0 ? factor : 1);
        delta[id] = (delta[id] ?? 0) + sign * base;
      }
    }

    add(original, 1);
    add(edited, -1);
    return delta..removeWhere((_, v) => v.abs() < 1e-9);
  }

  Future<ApiResponse<dynamic>> updateSale(
    Map<String, dynamic> original,
    Map<String, dynamic> payload, {
    required PosStockPolicy stockPolicy,
  }) async {
    ApiResponse<dynamic> fail(String message) =>
        ApiResponse(success: false, message: message);
    if (_changingSales) return fail('Sales are syncing. Try again shortly.');
    _changingSales = true;
    try {
      final id = original['id'];
      if (id == null || (payload['items'] as List).isEmpty) {
        return fail('Invalid sale.');
      }
      if ((await loadReturns()).any(
        (r) => r['saleId'] == id || r['originalSaleId'] == id,
      )) {
        return fail('A sale with returns cannot be edited.');
      }
      final queue = await _localDb.getSalesQueue();
      final index = queue.indexWhere((s) => s['id'] == id);
      final pending = index >= 0;
      if (pending &&
              (original['syncStatus'] == 'synced' ||
                  queue[index]['editedAt'] != original['editedAt']) ||
          !pending && original['syncStatus'] != 'synced') {
        return fail('This sale changed. Refresh the register and reopen it.');
      }
      final existing = pending ? queue[index] : original;
      final edited = <String, dynamic>{
        ...existing,
        'customerId': null,
        'customerPhone': null,
        'deals': [],
        ...payload,
        for (final key in [
          'shiftId',
          'terminalId',
          'locationId',
          'id',
          'invoiceNumber',
          'createdAt',
        ])
          key: existing[key],
        'editedAt': DateTime.now().toUtc().toIso8601String(),
        'syncStatus': pending ? 'pending' : 'synced',
      };
      for (final key in [
        'customer',
        'totalAmount',
        'discountAmount',
        'taxAmount',
        'customerEmail',
        'invoiceTaxRate',
      ]) {
        edited.remove(key);
      }
      final delta = stockChange(existing, edited);
      if (pending) {
        final next = [...queue]..[index] = edited;
        await _localDb.saveSalesQueue(next);
      } else {
        final token = await _token();
        if (token.isEmpty) return fail('Sign in to update synced sales.');
        final response = await _api.updateSale(token, id.toString(), {
          ..._salePayloadForCloud(payload),
          'expectedUpdatedAt': existing['updatedAt'],
        });
        if (!response.success) return response;
        final saved = response.data as Map;
        edited['updatedAt'] = saved['updatedAt'];
      }
      try {
        await _sqlite.replaceSaleAndStock(edited, delta, stockPolicy);
      } catch (_) {
        if (pending) {
          await _localDb.saveSalesQueue(queue);
          rethrow;
        }
        return fail(
          'Updated on server. Get from Cloud to refresh this device.',
        );
      }
      if (delta.isNotEmpty) {
        unawaited(StockAlertService.instance.checkAndNotify());
      }
      return ApiResponse(success: true, data: edited, message: 'Sale updated');
    } finally {
      _changingSales = false;
    }
  }

  /// Offline-first sale completion — mirrors accounting-desktop `pos:completeSale`.
  /// Always queues locally + deducts local stock, then syncs later via
  /// `/api/pos/sales/sync` (server skips location stock checks for offline sales).
  Future<ApiResponse<dynamic>> completeSale(
    Map<String, dynamic> payload, {
    required PosStockPolicy stockPolicy,
  }) async {
    if (_changingSales) {
      return const ApiResponse(
        success: false,
        message: 'Sales are syncing. Try again shortly.',
      );
    }
    _changingSales = true;
    try {
      return await _saveNewSale(payload, stockPolicy);
    } finally {
      _changingSales = false;
    }
  }

  Future<ApiResponse<dynamic>> _saveNewSale(
    Map<String, dynamic> payload,
    PosStockPolicy stockPolicy,
  ) async {
    final localSale = await _localDb.addSaleToQueue({
      ...payload,
      'id': (payload['id'] ?? '').toString().trim().isNotEmpty
          ? payload['id']
          : 'local-sale-${DateTime.now().millisecondsSinceEpoch}',
      'createdAt': (payload['createdAt'] ?? DateTime.now().toIso8601String())
          .toString(),
    });
    // Persist to local_sales history so Sales/Reports/Dashboard stay local-only.
    try {
      await _sqlite.addLocalSale({...localSale, 'syncStatus': 'pending'});
    } catch (err) {
      debugPrint('[Sale] local_sales persist failed: $err');
    }
    await _deductLocalStock(localSale, stockPolicy);
    debugPrint(
      '[Sale] saved locally id=${localSale['id']} inv=${localSale['invoiceNumber']} loc=${localSale['locationId']}',
    );
    // No background API — Push to Cloud uploads the queue.
    return ApiResponse(
      success: true,
      data: localSale,
      message: 'Sale saved locally — push to sync',
    );
  }

  /// Deducts sold quantities from local SQLite so offline POS stays accurate.
  Future<void> _deductLocalStock(
    Map<String, dynamic> payload,
    PosStockPolicy policy,
  ) async {
    final rawItems = payload['items'];
    if (rawItems is! List) return;
    for (final item in rawItems.whereType<Map>()) {
      final pid = (item['productId'] ?? '').toString();
      final qty = double.tryParse('${item['quantity'] ?? item['qty'] ?? 0}') ?? 0;
      final factor = double.tryParse(
            '${item['conversionFactor'] ?? item['salesConversionFactor'] ?? 1}',
          ) ??
          1;
      final baseQty = item['baseQuantity'] != null
          ? (double.tryParse('${item['baseQuantity']}') ?? qty * factor)
          : qty * (factor <= 0 ? 1 : factor);
      if (pid.isNotEmpty && baseQty > 0) {
        await _sqlite.adjustProductStock(pid, -baseQty, policy: policy, sale: true);
      }
    }
    unawaited(StockAlertService.instance.checkAndNotify());
  }

  Future<ApiResponse<dynamic>> holdSale(Map<String, dynamic> payload) async {
    // Local-only hold — Push/Get handles cloud sync of other entities.
    final queue = await _localDb.getHeldQueue();
    final item = {
      ...payload,
      'id': 'local-held-${DateTime.now().millisecondsSinceEpoch}',
      'heldAt': DateTime.now().toIso8601String(),
    };
    queue.add(item);
    await _localDb.saveHeldQueue(queue);
    return ApiResponse(success: true, data: item);
  }

  Future<List<Map<String, dynamic>>> loadHeldSales({
    bool forceRefresh = false,
  }) async {
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        final res = await _api.getHeldSales(token);
        if (res.success) {
          final list =
              _asMapList(res.data, keys: ['heldSales', 'sales', 'data']);
          await _localDb.saveHeldQueue(list);
        }
      }
    }
    return _localDb.getHeldQueue();
  }

  Future<ApiResponse<dynamic>> deleteHeldSale(String id) async {
    final token = await _token();
    if (token.isNotEmpty && !id.startsWith('local-held-')) {
      return _api.deleteHeldSale(token, id);
    }
    final queue = await _localDb.getHeldQueue();
    queue.removeWhere((e) => e['id'].toString() == id);
    await _localDb.saveHeldQueue(queue);
    return const ApiResponse(success: true);
  }

  /// LOCAL-ONLY sales list for Sales / Reports / Dashboard.
  /// Cloud sales enter `local_sales` only via [pullSalesFromCloud] (Get).
  Future<List<Map<String, dynamic>>> loadSales({
    Map<String, dynamic> query = const {},
    bool syncRemote = false,
  }) async {
    if (syncRemote) {
      try {
        await pullSalesFromCloud();
      } catch (err) {
        debugPrint('[Sales] syncRemote pull failed: $err');
      }
    }

    final localHistory = await _sqlite.listAllLocalSales();
    final queued = await _localDb.getSalesQueue();
    var merged = _mergeSales(queued, localHistory);

    // Optional client-side filters (returns search).
    final q = (query['q'] ?? '').toString().trim().toLowerCase();
    if (q.isNotEmpty) {
      merged = merged.where((s) {
        final hay =
            '${s['invoiceNumber'] ?? ''} ${s['orderNumber'] ?? ''} ${s['customerName'] ?? ''} ${s['id'] ?? ''}'
                .toLowerCase();
        return hay.contains(q);
      }).toList();
    }
    return merged;
  }

  /// Company shift history from cloud (paginated).
  Future<List<Map<String, dynamic>>> loadShiftHistory({
    int limit = 100,
  }) async {
    final token = await _token();
    if (token.isEmpty) return const [];
    final out = <Map<String, dynamic>>[];
    for (var page = 1; page <= 20; page += 1) {
      final res = await _api.getShiftHistory(token, query: {
        'page': '$page',
        'limit': '$limit',
      });
      if (!res.success) break;
      List rows = const [];
      if (res.data is List) {
        rows = res.data as List;
      } else if (res.data is Map) {
        final m = res.data as Map;
        final nested = m['shifts'] ?? m['data'] ?? m['items'];
        if (nested is List) rows = nested;
      }
      final maps = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (maps.isEmpty) break;
      out.addAll(maps);
      if (maps.length < limit) break;
    }
    return out;
  }

  /// Pull cloud sales into local_sales — used by Get from Cloud only.
  Future<Map<String, int>> pullSalesFromCloud() async {
    final token = await _token();
    if (token.isEmpty) return const {'imported': 0, 'total': 0};

    final remote = <Map<String, dynamic>>[];
    const pageSize = 200;
    for (var page = 1; page <= 50; page += 1) {
      final res = await _api.listSales(token, query: {
        'page': '$page',
        'limit': '$pageSize',
      });
      if (!res.success) break;
      final chunk = _asMapList(res.data, keys: ['sales', 'data', 'items']);
      if (chunk.isEmpty) break;
      remote.addAll(chunk);
      if (chunk.length < pageSize) break;
    }

    var imported = 0;
    for (final sale in remote) {
      try {
        await _sqlite.upsertLocalSaleFromCloud(sale);
        imported += 1;
      } catch (err) {
        debugPrint('[Sales] upsert cloud sale failed: $err');
      }
    }

    // Prune queue rows that already exist in cloud (by id/invoice).
    final queued = await _localDb.getSalesQueue();
    if (queued.isNotEmpty && remote.isNotEmpty) {
      final remoteIds = <String>{};
      final remoteInvs = <String>{};
      for (final s in remote) {
        final id = (s['id'] ?? s['_id'] ?? '').toString().trim();
        final inv = (s['invoiceNumber'] ?? s['orderNumber'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        if (id.isNotEmpty) remoteIds.add(id);
        if (inv.isNotEmpty) remoteInvs.add(inv);
      }
      final staleIds = <String>[];
      for (final s in queued) {
        final id = (s['id'] ?? '').toString().trim();
        final inv = (s['invoiceNumber'] ?? s['orderNumber'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        if ((id.isNotEmpty && remoteIds.contains(id)) ||
            (inv.isNotEmpty && remoteInvs.contains(inv))) {
          if (id.isNotEmpty) staleIds.add(id);
        }
      }
      if (staleIds.isNotEmpty) {
        await _localDb.removeFromSalesQueue(staleIds);
        for (final id in staleIds) {
          await _sqlite.markLocalSaleSynced(id);
        }
      }
    }

    final total = (await loadSales()).length;
    debugPrint('[Sales] pullSalesFromCloud imported=$imported total=$total');
    return {'imported': imported, 'total': total};
  }

  /// Prefer remote rows when the same sale exists locally (already synced).
  /// Dedupes by id **and** invoice so `local-sale-*` + cloud `_id` for the
  /// same invoice do not inflate the Sales tab count vs desktop.
  List<Map<String, dynamic>> _mergeSales(
    List<Map<String, dynamic>> queued,
    List<Map<String, dynamic>> remote,
  ) {
    String invOf(Map s) =>
        (s['invoiceNumber'] ?? s['orderNumber'] ?? '').toString().trim().toLowerCase();
    String idOf(Map s) => (s['id'] ?? s['_id'] ?? '').toString().trim();

    final byKey = <String, Map<String, dynamic>>{};
    final invToKey = <String, String>{};

    void put(Map<String, dynamic> s) {
      final id = idOf(s);
      final inv = invOf(s);
      if (inv.isNotEmpty && invToKey.containsKey(inv)) {
        byKey.remove(invToKey[inv]);
      }
      final key = id.isNotEmpty
          ? 'id:$id'
          : (inv.isNotEmpty ? 'inv:$inv' : 'row:${s.hashCode}');
      byKey[key] = s;
      if (inv.isNotEmpty) invToKey[inv] = key;
    }

    for (final s in queued) {
      put(s);
    }
    for (final s in remote) {
      put(s); // remote wins on same invoice/id
    }

    final merged = byKey.values.toList();
    merged.sort((a, b) {
      final da = DateTime.tryParse('${a['createdAt'] ?? a['date'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse('${b['createdAt'] ?? b['date'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return merged;
  }

  Future<ApiResponse<dynamic>> processReturn(Map<String, dynamic> payload) async {
    // Restock locally if requested
    if (payload['restock'] == true && payload['items'] is List) {
      for (final item in (payload['items'] as List).whereType<Map>()) {
        final pid = (item['productId'] ?? '').toString();
        final qty = double.tryParse('${item['quantity'] ?? 0}') ?? 0;
        if (pid.isNotEmpty && qty > 0) {
          await _sqlite.adjustProductStock(pid, qty);
        }
      }
    }
    final id = (payload['id'] ?? '').toString().trim().isNotEmpty
        ? payload['id'].toString()
        : 'RET-${DateTime.now().millisecondsSinceEpoch}';
    final items = payload['returnItems'] ?? payload['items'] ?? const [];
    final localRet = {
      ...payload,
      'id': id,
      'type': 'RETURN',
      'saleId': payload['saleId'] ?? payload['originalSaleId'],
      'originalSaleId': payload['originalSaleId'] ?? payload['saleId'],
      'returnItems': items,
      'items': items,
      'createdAt': (payload['createdAt'] ?? DateTime.now().toIso8601String())
          .toString(),
    };
    await _rememberReturn(localRet, pending: true);

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.syncSales(token, {'returns': [localRet]});
      if (res.success) {
        final synced = _returnWasAccepted(res.data, id);
        if (synced != null) {
          await _rememberReturn({...localRet, ...synced}, pending: false);
          return ApiResponse(success: true, data: {...localRet, ...synced});
        }
      }
      if (res.status != null && !res.retryable && !res.success) return res;
    }
    return ApiResponse(
      success: true,
      data: localRet,
      message: 'Return saved locally',
    );
  }

  Future<List<Map<String, dynamic>>> loadReturns() async {
    final history = await _localDb.getReturnsHistory();
    final queued = await _localDb.getReturnsQueue();
    final merged = <Map<String, dynamic>>[];
    for (final row in [...queued, ...history]) {
      if (merged.any((e) => _sameReturn(e, row))) continue;
      merged.add(Map<String, dynamic>.from(row));
    }
    return merged;
  }

  Future<void> clearLocalReturns() async {
    await _localDb.saveReturnsQueue(const []);
    await _localDb.saveReturnsHistory(const []);
  }

  // ─── Shift, Tax, Reports, Settings, Sync ───────────────────────────────────
  Future<Map<String, dynamic>?> getTaxContext() async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.fetchTaxContext(token);
      if (res.success && res.data is Map) {
        final map = Map<String, dynamic>.from(res.data as Map);
        await _localDb.saveTaxContext(map);
        return map;
      }
    }
    return _localDb.getTaxContext();
  }

  Future<ApiResponse<dynamic>> closeActiveShift(
    String shiftId,
    Map<String, dynamic> payload,
  ) async {
    final token = await _token();
    if (token.isNotEmpty && !shiftId.startsWith('local-shift-')) {
      final res = await _api.closeShift(token, shiftId, payload);
      if (res.success) {
        await _localDb.saveActiveShift(null);
      }
      return res;
    }
    await _localDb.addShiftActionToQueue({
      'action': 'close',
      'shiftId': shiftId,
      'payload': payload,
    });
    await _localDb.saveActiveShift(null);
    return const ApiResponse(success: true);
  }

  Future<ApiResponse<dynamic>> suspendActiveShift(String shiftId) async {
    final token = await _token();
    if (token.isNotEmpty && !shiftId.startsWith('local-shift-')) {
      final res = await _api.suspendShift(token, shiftId);
      if (res.success) {
        final shift = await _localDb.getActiveShift();
        if (shift != null) {
          shift['status'] = 'Suspended';
          await _localDb.saveActiveShift(shift);
        }
      }
      return res;
    }
    final shift = await _localDb.getActiveShift();
    if (shift != null) {
      shift['status'] = 'Suspended';
      await _localDb.saveActiveShift(shift);
    }
    await _localDb.addShiftActionToQueue({
      'action': 'suspend',
      'shiftId': shiftId,
    });
    return const ApiResponse(success: true);
  }

  /// Local-first receipt template — mirrors desktop `PosReceipt.loadReceiptTemplate`.
  /// Pass [forceRefresh] to pull from cloud (POS Admin sync / first load).
  Future<Map<String, dynamic>?> getReceiptSettings({
    bool forceRefresh = false,
  }) async {
    final local = await _localDb.getReceiptSettings();
    if (!forceRefresh && local != null && local.isNotEmpty) {
      return local;
    }

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.getReceiptSettings(token);
      if (res.success && res.data is Map) {
        final map = Map<String, dynamic>.from(res.data as Map);
        // Keep a local file/data-uri logo if cloud response cleared it.
        final localLogo = (local?['storeLogo'] ?? '').toString().trim();
        final cloudLogo = (map['storeLogo'] ?? '').toString().trim();
        if (cloudLogo.isEmpty && localLogo.isNotEmpty) {
          map['storeLogo'] = localLogo;
          if (local?['showLogo'] == true) map['showLogo'] = true;
        }
        await _localDb.saveReceiptSettings(map);
        return map;
      }
    }
    return local;
  }

  Future<ApiResponse<dynamic>> saveReceiptSettings(
    Map<String, dynamic> body,
  ) async {
    // Always persist locally first so sale receipts match POS Admin preview.
    await _localDb.saveReceiptSettings(body);
    final token = await _token();
    if (token.isEmpty) {
      return const ApiResponse(success: true, message: 'Saved locally');
    }
    final res = await _api.updateReceiptSettings(token, body);
    if (res.success && res.data is Map) {
      final saved = Map<String, dynamic>.from(res.data as Map);
      final localLogo = (body['storeLogo'] ?? '').toString().trim();
      final cloudLogo = (saved['storeLogo'] ?? '').toString().trim();
      if (cloudLogo.isEmpty && localLogo.isNotEmpty) {
        saved['storeLogo'] = localLogo;
        if (body['showLogo'] == true) saved['showLogo'] = true;
      }
      await _localDb.saveReceiptSettings(saved);
      return ApiResponse(
        success: true,
        data: saved,
        message: res.message.isNotEmpty
            ? res.message
            : 'Receipt template saved.',
      );
    }
    if (res.success) {
      return ApiResponse(
        success: true,
        data: body,
        message: res.message.isNotEmpty
            ? res.message
            : 'Receipt template saved.',
      );
    }
    return ApiResponse(
      success: true,
      data: body,
      message: res.message.isNotEmpty
          ? 'Saved locally (${res.message})'
          : 'Saved locally (cloud sync failed)',
    );
  }

  Future<Map<String, dynamic>> getPosSettings() => _localDb.getPosSettings();

  Future<void> savePosSettings(Map<String, dynamic> settings) async {
    final existing = await _localDb.getPosSettings();
    await _localDb.savePosSettings({...existing, ...settings});
  }

  Future<Map<String, dynamic>> getRestaurantTokenSettings() =>
      _localDb.getRestaurantTokenSettings();

  Future<void> saveRestaurantTokenSettings(Map<String, dynamic> settings) =>
      _localDb.saveRestaurantTokenSettings(settings);

  Future<String> allocateTokenNumber() => _localDb.allocateTokenNumber();

  /// `receipt` or `token` — what New Sale opens/prints after checkout.
  Future<String> getPostSalePrintFlow() async {
    final pos = await getPosSettings();
    final flow = (pos['postSalePrintFlow'] ?? '').toString().trim().toLowerCase();
    if (flow == 'token' || flow == 'receipt') return flow;
    final token = await getRestaurantTokenSettings();
    return token['enabled'] == true ? 'token' : 'receipt';
  }

  /// Wipe local sales so Sales / Dashboard show 0 again.
  /// [todayOnly] clears from current business-day start (10:00);
  /// otherwise clears all local history + queue.
  Future<Map<String, int>> wipeLocalSales({bool todayOnly = true}) async {
    var removedHistory = 0;
    var removedQueue = 0;
    if (todayOnly) {
      final start = BusinessDay.periodStart();
      removedHistory = await _sqlite.deleteLocalSalesSince(start);
      removedQueue = await _localDb.removeSalesFromQueueSince(start);
    } else {
      removedHistory = await _sqlite.deleteAllLocalSales();
      final queued = await _localDb.getSalesQueue();
      removedQueue = queued.length;
      await _localDb.clearSalesQueue();
    }
    await savePosSettings({
      'salesWipedAt': DateTime.now().toIso8601String(),
      'salesWipeMode': todayOnly ? 'today' : 'all',
    });
    debugPrint(
      '[Sales] wipeLocalSales todayOnly=$todayOnly history=$removedHistory queue=$removedQueue',
    );
    return {'history': removedHistory, 'queue': removedQueue};
  }

  Future<int> getPendingSyncCount() => _localDb.getPendingSyncCount();

  Future<bool> checkOnline() async {
    final token = await _token();
    return _api.checkConnectivity(token);
  }

  Future<String?> exportLocalBackup() async {
    List<Map<String, dynamic>> localSales = const [];
    try {
      localSales = await _sqlite.listAllLocalSales();
    } catch (err) {
      debugPrint('[Backup] listAllLocalSales failed: $err');
    }
    return _localDb.exportLocalBackup(localSales: localSales);
  }

  /// Get from Cloud: pull sales / parties / held / categories / products.
  Future<Map<String, dynamic>> pullAllFromCloud() async {
    final token = await _token();
    if (token.isEmpty) {
      return {'ok': false, 'message': 'Not signed in'};
    }
    final online = await _api.checkConnectivity(token);
    if (!online) {
      return {'ok': false, 'message': 'Offline — cannot fetch from cloud'};
    }

    // Best-effort push of sales/shifts/stock queues first (never catalog).
    try {
      await pushAllPendingLocalData(tokenOverride: token);
    } catch (err) {
      debugPrint('[GetCloud] push-before-pull failed: $err');
    }

    var categories = 0;
    try {
      final cats = await loadCategories(forceRefresh: true);
      categories = cats.length;
    } catch (err) {
      debugPrint('[GetCloud] categories: $err');
    }

    List custs = const [];
    List sups = const [];
    try {
      custs = await loadCustomers(forceRefresh: true);
    } catch (err) {
      debugPrint('[GetCloud] customers: $err');
    }
    try {
      sups = await loadSuppliers(forceRefresh: true);
    } catch (err) {
      debugPrint('[GetCloud] suppliers: $err');
    }

    var products = 0;
    try {
      // After categories + suppliers so each item keeps cloud assignment.
      await loadProducts(forceRefresh: true, limit: 1);
      products = (await _sqlite.getCatalogCounts())['products'] ?? 0;
      debugPrint('[GetCloud] products pulled=$products');
    } catch (err) {
      debugPrint('[GetCloud] products: $err');
    }
    try {
      await loadHeldSales(forceRefresh: true);
    } catch (err) {
      debugPrint('[GetCloud] held: $err');
    }

    Map<String, int> salesPull = const {'imported': 0, 'total': 0};
    try {
      salesPull = await pullSalesFromCloud();
    } catch (err) {
      debugPrint('[GetCloud] sales: $err');
    }

    var returnsPulled = 0;
    try {
      returnsPulled = await pullReturnsFromCloud();
    } catch (err) {
      debugPrint('[GetCloud] returns: $err');
    }

    var accountsPulled = 0;
    try {
      accountsPulled = await pullAccountsFromCloud();
    } catch (err) {
      debugPrint('[GetCloud] accounts: $err');
    }

    if (products == 0) {
      products = (await _sqlite.getCatalogCounts())['products'] ?? 0;
    }
    if (categories == 0) {
      categories = (await _sqlite.getCategories()).length;
    }
    final customers = custs.length;

    final ok = customers > 0 ||
        (salesPull['total'] ?? 0) > 0 ||
        returnsPulled > 0 ||
        accountsPulled > 0 ||
        sups.isNotEmpty ||
        products > 0 ||
        categories > 0;

    return {
      'ok': ok,
      'message': ok
          ? 'Updated from cloud (sales, returns, accounts, parties, categories & products)'
          : 'Cloud returned little/no operational data',
      'products': products,
      'categories': categories,
      'customers': customers,
      'suppliers': sups.length,
      'sales': salesPull['total'] ?? 0,
      'salesImported': salesPull['imported'] ?? 0,
      'returns': returnsPulled,
      'accounts': accountsPulled,
      'pending': await getPendingSyncCount(),
    };
  }

  /// Restore a JSON backup file. Also re-imports `localSales` into SQLite.
  Future<Map<String, dynamic>> importLocalBackup(String filePath) async {
    final result = await _localDb.importLocalBackup(filePath);
    if (result['ok'] != true) return result;

    final sales = result['localSales'];
    var importedSales = 0;
    if (sales is List) {
      for (final row in sales.whereType<Map>()) {
        try {
          await _sqlite.upsertLocalSaleFromCloud(
            Map<String, dynamic>.from(row),
          );
          importedSales += 1;
        } catch (err) {
          debugPrint('[Backup] restore sale failed: $err');
        }
      }
    }

    // Refresh SQLite master tables from restored JSON caches when present.
    try {
      final products = await _localDb.getProductsCache();
      if (products.isNotEmpty) {
        await _sqlite.upsertProducts(products);
      }
      final customers = await _localDb.getCustomersCache();
      if (customers.isNotEmpty) {
        await _sqlite.upsertCustomers(customers);
      }
      final categories = await _localDb.getCategoriesCache();
      if (categories.isNotEmpty) {
        await _sqlite.upsertCategories(categories);
      }
    } catch (err) {
      debugPrint('[Backup] sqlite cache seed after restore failed: $err');
    }

    return {
      ...result,
      'importedSales': importedSales,
      'message':
          '${result['message'] ?? 'Restored'}${importedSales > 0 ? ' · $importedSales sales' : ''}',
    };
  }

  /// Pushes queued operational data (sales, returns, stock, parties, shifts,
  /// accounts). **Does not** push products/categories — inventory is local-only
  /// (MJ Load menu) so cloud catalog never conflicts.
  Future<bool> pushAllPendingLocalData({String? tokenOverride}) async {
    final token = (tokenOverride ?? await _token()).trim();
    if (token.isEmpty) return false;

    final online = await _api.checkConnectivity(token);
    if (!online) return false;

    var allOk = true;
    _lastPushDetail = '';

    // Catalog / inventory is never pushed from mobile (MJ local menu).

    // 1. Offline sales queue
    Future<bool> pushSalesQueue() async {
      var pending = await _localDb.getSalesQueue();
      if (pending.isEmpty) return true;
      String? lastReason;
      var ensuredTerminal = false;

      for (var pass = 0; pass < 8 && pending.isNotEmpty; pass++) {
        final syncRows = pending.map(_salePayloadForCloud).toList();
        final res = await _api.syncSales(token, {'sales': syncRows});
        if (!res.success) {
          lastReason = res.message;
          debugPrint('[Sync] sales push failed: $lastReason');
          _lastPushDetail = lastReason;
          return false;
        }
        final saleResults = res.data is List ? res.data as List : const [];
        final syncedIds = saleResults
            .whereType<Map>()
            .where(
              (r) => r['status'] == 'success' || r['status'] == 'skipped',
            )
            .map((r) => '${r['id']}')
            .where((id) => id.isNotEmpty)
            .toList();
        if (syncedIds.isNotEmpty) {
          final syncedSet = syncedIds.toSet();
          for (final sale in pending) {
            final id = (sale['id'] ?? '').toString();
            if (!syncedSet.contains(id)) continue;
            try {
              final result = saleResults.whereType<Map>().firstWhere((r)=>r['id']==id);
              await _sqlite.addLocalSale({...sale, 'syncStatus': 'synced','updatedAt':result['updatedAt']});
              await _sqlite.markLocalSaleSynced(id);
            } catch (_) {/* ignore */}
          }
          await _localDb.removeFromSalesQueue(syncedIds);
          pending = pending
              .where((s) => !syncedSet.contains((s['id'] ?? '').toString()))
              .toList();
        }
        final failed = saleResults
            .whereType<Map>()
            .where((r) => r['status'] == 'failed')
            .map((r) => Map<String, dynamic>.from(r))
            .toList();
        if (failed.isEmpty) {
          _lastPushDetail = '';
          debugPrint('[Sync] pushed ${syncedIds.length} offline sales');
          return true;
        }
        lastReason = failed
            .map((r) => '${r['reason'] ?? r['message'] ?? 'failed'}')
            .where((s) => s.isNotEmpty)
            .join('; ');
        debugPrint('[Sync] ${failed.length} sale(s) failed: $lastReason');

        final needsTerminal = failed.any(
          (r) => '${r['reason'] ?? ''}'.toLowerCase().contains('terminal'),
        );
        if (needsTerminal && !ensuredTerminal) {
          ensuredTerminal = true;
          final created = await _api.createTerminal(token, {
            'name': 'Mobile POS',
            'code': 'MOB-${DateTime.now().millisecondsSinceEpoch % 1000000}',
          });
          if (created.success) continue;
        }

        var rewrote = false;
        final next = <Map<String, dynamic>>[];
        for (final sale in pending) {
          final id = (sale['id'] ?? '').toString();
          final fail = failed.cast<Map>().where(
            (r) => '${r['id']}' == id,
          );
          if (fail.isEmpty) {
            next.add(sale);
            continue;
          }
          final reason = '${fail.first['reason'] ?? ''}';
          if (reason.toLowerCase().contains('product not found')) {
            final name = reason.contains(':')
                ? reason.split(':').skip(1).join(':').trim()
                : '';
            next.add(_saleWithoutMissingProduct(sale, productName: name));
            rewrote = true;
          } else {
            next.add(sale);
          }
        }
        pending = next;
        if (!rewrote) break;
      }

      _lastPushDetail = lastReason ?? 'Sale could not be uploaded';
      return pending.isEmpty;
    }

    if (_changingSales) return false;
    _changingSales = true;
    try {
      if (!await pushSalesQueue()) allOk = false;
    } finally {
      _changingSales = false;
    }

    // 3. Offline returns — same idempotent sales/sync path as desktop (type RETURN).
    final returnsQueue = await _localDb.getReturnsQueue();
    if (returnsQueue.isNotEmpty) {
      final normalized = returnsQueue.map(_normalizeReturn).toList();
      final res = await _api.syncSales(token, {'returns': normalized});
      final remaining = <Map<String, dynamic>>[];
      if (!res.success) {
        remaining.addAll(returnsQueue);
        allOk = false;
      } else {
        final results = res.data is List ? res.data as List : const [];
        final done = <String, Map<String, dynamic>>{};
        for (final row in results.whereType<Map>()) {
          final id = (row['id'] ?? '').toString();
          final status = (row['status'] ?? '').toString();
          if (id.isEmpty) continue;
          if (status == 'success' || status == 'skipped') {
            done[id] = Map<String, dynamic>.from(row);
          }
        }
        for (final ret in returnsQueue) {
          final id = (ret['id'] ?? '').toString();
          final hit = done[id];
          if (hit == null) {
            remaining.add(ret);
            allOk = false;
            continue;
          }
          await _rememberReturn({
            ...ret,
            if ((hit['returnNumber'] ?? '').toString().isNotEmpty)
              'returnNumber': hit['returnNumber'],
            'syncStatus': 'synced',
          }, pending: false);
        }
      }
      await _localDb.saveReturnsQueue(remaining);
    }

    // 4. Offline stock-in queue
    final stockQueue = await _localDb.getStockQueue();
    if (stockQueue.isNotEmpty) {
      final remaining = <Map<String, dynamic>>[];
      for (final item in stockQueue) {
        final queued = {
          ...item,
          'reference': (item['reference'] ?? '').toString(),
        };
        final res = await _api.stockIn(token, queued);
        if (!res.success) {
          remaining.add(item);
          allOk = false;
          _lastPushDetail = res.message;
        }
      }
      await _localDb.saveStockQueue(remaining);
    }

    // 5. Offline customers queue
    final customerQueue = await _localDb.getCustomerQueue();
    if (customerQueue.isNotEmpty) {
      final remaining = <Map<String, dynamic>>[];
      for (final item in customerQueue) {
        final payload = item['payload'] is Map
            ? Map<String, dynamic>.from(item['payload'] as Map)
            : item;
        final res = await _api.createCustomer(token, payload);
        if (res.success && res.data is Map) {
          final server = Map<String, dynamic>.from(res.data as Map);
          await _sqlite.upsertCustomers([server]);
          final localId = (payload['id'] ?? item['id'] ?? '').toString();
          final serverId = (server['id'] ?? server['_id'] ?? '').toString();
          if (localId.startsWith('local-cust-') &&
              serverId.isNotEmpty &&
              serverId != localId) {
            await _sqlite.deleteCustomersByIds([localId]);
          }
        } else if (!res.success && res.retryable) {
          remaining.add(item);
          allOk = false;
        }
      }
      await _localDb.saveCustomerQueue(remaining);
    }

    // 6. Offline suppliers queue
    final supplierQueue = await _localDb.getSupplierQueue();
    if (supplierQueue.isNotEmpty) {
      final remaining = <Map<String, dynamic>>[];
      for (final item in supplierQueue) {
        final action = (item['action'] ?? 'create').toString();
        final id = (item['id'] ?? '').toString();
        final payload = item['payload'] is Map
            ? Map<String, dynamic>.from(item['payload'] as Map)
            : <String, dynamic>{};
        ApiResponse<dynamic> res;
        if (action == 'delete' && id.isNotEmpty && !id.startsWith('local-sup-')) {
          res = await _api.deleteSupplier(token, id);
        } else if (action == 'update' &&
            id.isNotEmpty &&
            !id.startsWith('local-sup-')) {
          res = await _api.updateSupplier(token, id, payload);
        } else {
          res = await _api.createSupplier(token, payload);
        }
        if (!res.success && res.retryable) {
          remaining.add(item);
          allOk = false;
        }
      }
      await _localDb.saveSupplierQueue(remaining);
    }

    // 7. Offline shifts queue
    final shiftsQueue = await _localDb.getShiftsQueue();
    if (shiftsQueue.isNotEmpty) {
      final remaining = <Map<String, dynamic>>[];
      for (final item in shiftsQueue) {
        final action = (item['action'] ?? '').toString();
        final shiftId = (item['shiftId'] ?? '').toString();
        if (shiftId.isEmpty || shiftId.startsWith('local-shift-')) continue;
        final payload = item['payload'] is Map
            ? Map<String, dynamic>.from(item['payload'] as Map)
            : <String, dynamic>{};
        final res = action == 'suspend'
            ? await _api.suspendShift(token, shiftId)
            : await _api.closeShift(token, shiftId, payload);
        if (!res.success && res.retryable) {
          remaining.add(item);
          allOk = false;
        }
      }
      await _localDb.saveShiftsQueue(remaining);
    }

    // 8. POS accounts ledger — idempotent by clientId so another device can fetch it.
    await _enqueueAccountLedger();
    final accountsQueue = await _localDb.getAccountsQueue();
    if (accountsQueue.isNotEmpty) {
      final records = accountsQueue.map(_accountRecord).toList();
      final res = await _api.syncPosAccounts(token, {'records': records});
      if (!res.success) {
        allOk = false;
      } else {
        final data = res.data;
        final results = data is Map && data['results'] is List
            ? data['results'] as List
            : const [];
        final done = <String>{};
        final failed = <String>{};
        for (final row in results.whereType<Map>()) {
          final id = (row['clientId'] ?? row['id'] ?? '').toString();
          if (id.isEmpty) continue;
          if (row['status'] == 'failed') {
            failed.add(id);
          } else {
            done.add(id);
          }
        }
        final remaining = <Map<String, dynamic>>[];
        for (final item in accountsQueue) {
          final id = _accountClientId(item);
          if (failed.contains(id) || !done.contains(id)) {
            remaining.add(item);
            if (failed.contains(id)) allOk = false;
          }
        }
        await _localDb.saveAccountsQueue(remaining);
        if (done.isNotEmpty) {
          final ledger = await _localDb.getAccountsLedger();
          for (final row in ledger) {
            if (done.contains(_accountClientId(row))) {
              row['syncStatus'] = 'synced';
            }
          }
          await _localDb.saveAccountsLedger(ledger);
        }
        if (failed.isNotEmpty) allOk = false;
      }
    }

    return allOk;
  }

  /// Push to Cloud — upload pending local queues only (no catalog download).
  Future<void> syncAllPending() async {
    final token = await _token();
    if (token.isEmpty) return;
    final pushed = await pushAllPendingLocalData(tokenOverride: token);
    if (!pushed) {
      debugPrint('[Sync] some pending local items could not be pushed');
    }
  }

  Future<List<Map<String, dynamic>>> _mergePendingCustomers(
    List<Map<String, dynamic>> cloud,
  ) async {
    final names = <String>{
      for (final c in cloud)
        (c['name'] ?? '').toString().trim().toLowerCase(),
    };
    final queue = await _localDb.getCustomerQueue();
    final kept = <Map<String, dynamic>>[];
    final dropIds = <String>[];
    final extras = <Map<String, dynamic>>[];
    for (final item in queue) {
      final payload = item['payload'] is Map
          ? Map<String, dynamic>.from(item['payload'] as Map)
          : Map<String, dynamic>.from(item);
      final name = (payload['name'] ?? '').toString().trim().toLowerCase();
      final id = (payload['id'] ?? '').toString();
      if (name.isNotEmpty && names.contains(name)) {
        if (id.startsWith('local-cust-')) dropIds.add(id);
        continue;
      }
      kept.add(item);
      if (id.isNotEmpty &&
          !cloud.any((c) => (c['id'] ?? c['_id'] ?? '').toString() == id)) {
        extras.add(payload);
      }
    }
    await _localDb.saveCustomerQueue(kept);
    if (dropIds.isNotEmpty) {
      await _sqlite.deleteCustomersByIds(dropIds);
    }
    return [...extras, ...cloud];
  }

  Future<List<Map<String, dynamic>>> _mergePendingSuppliers(
    List<Map<String, dynamic>> cloud,
  ) async {
    final names = <String>{
      for (final s in cloud)
        (s['name'] ?? '').toString().trim().toLowerCase(),
    };
    final queue = await _localDb.getSupplierQueue();
    final kept = <Map<String, dynamic>>[];
    final extras = <Map<String, dynamic>>[];
    for (final item in queue) {
      final action = (item['action'] ?? 'create').toString();
      final payload = item['payload'] is Map
          ? Map<String, dynamic>.from(item['payload'] as Map)
          : Map<String, dynamic>.from(item);
      final name = (payload['name'] ?? '').toString().trim().toLowerCase();
      final id = (payload['id'] ?? item['id'] ?? '').toString();
      if (action == 'create' && name.isNotEmpty && names.contains(name)) {
        continue;
      }
      kept.add(item);
      if (action == 'create' &&
          id.isNotEmpty &&
          !cloud.any((s) => (s['id'] ?? s['_id'] ?? '').toString() == id)) {
        extras.add({...payload, 'id': id});
      }
    }
    await _localDb.saveSupplierQueue(kept);
    return [...extras, ...cloud];
  }

  Map<String, dynamic> _salePayloadForCloud(Map<String, dynamic> sale) {
    final copy = Map<String, dynamic>.from(sale);
    final customerId = (copy['customerId'] ?? '').toString();
    if (customerId.startsWith('local-')) copy['customerId'] = null;
    if (copy['items'] is List) {
      copy['items'] = (copy['items'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item)..remove('deal'))
          .toList();
    }
    copy.remove('deals');
    return copy;
  }

  /// Local menu products are not in the cloud catalog. Drop only the missing
  /// product link so the sale itself still uploads (name, qty, price stay).
  Map<String, dynamic> _saleWithoutMissingProduct(
    Map<String, dynamic> sale, {
    required String productName,
  }) {
    final target = productName.trim().toLowerCase();
    var clearedNamed = false;
    List<Map<String, dynamic>> strip(bool any) {
      final items = (sale['items'] as List? ?? const []).whereType<Map>();
      return [
        for (final item in items)
          () {
            final row = Map<String, dynamic>.from(item);
            final name =
                (row['productName'] ?? row['name'] ?? '').toString().trim().toLowerCase();
            final id = (row['productId'] ?? '').toString();
            final match = any || target.isEmpty || name == target;
            if (!match || id.isEmpty) return row;
            clearedNamed = true;
            return {
              ...row,
              'isCustom': true,
              'productId': null,
              'productUnitId': null,
            };
          }(),
      ];
    }

    final named = strip(false);
    final items = clearedNamed ? named : strip(true);
    return {...sale, 'items': items};
  }

  Map<String, dynamic> _normalizeReturn(Map<String, dynamic> ret) {
    final items = ret['returnItems'] ?? ret['items'] ?? const [];
    return {
      ...ret,
      'type': 'RETURN',
      'saleId': ret['saleId'] ?? ret['originalSaleId'],
      'originalSaleId': ret['originalSaleId'] ?? ret['saleId'],
      'returnItems': items,
      'items': items,
    };
  }

  bool _sameReturn(Map a, Map b) {
    final an = (a['returnNumber'] ?? '').toString();
    final bn = (b['returnNumber'] ?? '').toString();
    if (an.isNotEmpty && an == bn) return true;
    final ai = (a['id'] ?? '').toString();
    final bi = (b['id'] ?? '').toString();
    return ai.isNotEmpty && ai == bi;
  }

  Map<String, dynamic>? _returnWasAccepted(dynamic data, String id) {
    final results = data is List ? data : const [];
    for (final row in results.whereType<Map>()) {
      if ((row['id'] ?? '').toString() != id) continue;
      final status = (row['status'] ?? '').toString();
      if (status == 'success' || status == 'skipped') {
        return Map<String, dynamic>.from(row);
      }
    }
    return null;
  }

  Future<void> _rememberReturn(
    Map<String, dynamic> ret, {
    required bool pending,
  }) async {
    final row = {...ret, 'syncStatus': pending ? 'pending' : 'synced'};
    final history = await _localDb.getReturnsHistory();
    final idx = history.indexWhere((e) => _sameReturn(e, row));
    if (idx >= 0) {
      history[idx] = {...history[idx], ...row};
    } else {
      history.insert(0, row);
    }
    await _localDb.saveReturnsHistory(history);
    if (pending) {
      await _localDb.addReturnToQueue(row);
    } else {
      final queue = await _localDb.getReturnsQueue();
      queue.removeWhere((e) => _sameReturn(e, row));
      await _localDb.saveReturnsQueue(queue);
    }
  }

  /// Cloud returns for this company. Does not change local inventory.
  Future<int> pullReturnsFromCloud() async {
    final token = await _token();
    if (token.isEmpty) return 0;
    final remote = <Map<String, dynamic>>[];
    const pageSize = 200;
    for (var page = 1; page <= 20; page += 1) {
      final res = await _api.listReturns(token, query: {
        'page': '$page',
        'limit': '$pageSize',
      });
      if (!res.success) break;
      final chunk = _asMapList(res.data, keys: ['data', 'returns', 'items']);
      if (chunk.isEmpty) break;
      remote.addAll(chunk);
      if (chunk.length < pageSize) break;
    }
    if (remote.isEmpty) return 0;
    final history = await _localDb.getReturnsHistory();
    for (final row in remote) {
      final idx = history.indexWhere((e) => _sameReturn(e, row));
      final saved = {...row, 'syncStatus': 'synced'};
      if (idx >= 0) {
        history[idx] = {...history[idx], ...saved};
      } else {
        history.add(saved);
      }
    }
    await _localDb.saveReturnsHistory(history);
    final queue = await _localDb.getReturnsQueue();
    queue.removeWhere((q) => remote.any((r) => _sameReturn(q, r)));
    await _localDb.saveReturnsQueue(queue);
    return remote.length;
  }

  String _accountClientId(Map row) {
    final existing = (row['clientId'] ?? '').toString().trim();
    if (existing.isNotEmpty) return existing;
    final voucher = (row['voucher'] ?? '').toString();
    final date = (row['date'] ?? '').toString();
    final debit =
        (double.tryParse('${row['debit'] ?? 0}') ?? 0).toStringAsFixed(2);
    final credit =
        (double.tryParse('${row['credit'] ?? 0}') ?? 0).toStringAsFixed(2);
    final party = (row['party'] ?? '').toString().trim().toLowerCase();
    final type = (row['type'] ?? '').toString();
    return '$voucher|$date|$debit|$credit|$party|$type';
  }

  bool _isSyncableAccount(Map row) {
    final type = (row['type'] ?? '').toString().toLowerCase();
    if (type.isEmpty || type == 'sale' || type == 'sale_link' || type == 'refund') {
      return false;
    }
    final debit = double.tryParse('${row['debit'] ?? 0}') ?? 0;
    final credit = double.tryParse('${row['credit'] ?? 0}') ?? 0;
    return debit > 0 || credit > 0;
  }

  Map<String, dynamic> _accountRecord(Map row) {
    final clientId = _accountClientId(row);
    final debit = double.tryParse('${row['debit'] ?? 0}') ?? 0;
    final credit = double.tryParse('${row['credit'] ?? 0}') ?? 0;
    return {
      ...row,
      'clientId': clientId,
      'id': clientId,
      'amount': debit > 0 ? debit : credit,
      'paymentMethod': row['method'] ?? row['paymentMethod'] ?? row['account'],
      'description': row['particular'] ?? row['description'] ?? row['notes'],
      'partyName': row['party'] ?? row['partyName'],
    };
  }

  /// Persist the on-device ledger and queue anything not yet on the cloud.
  Future<void> saveAccountLedger(List<Map<String, dynamic>> rows) async {
    final stored = <Map<String, dynamic>>[];
    for (final row in rows) {
      final copy = Map<String, dynamic>.from(row);
      copy['clientId'] = _accountClientId(copy);
      stored.add(copy);
    }
    await _localDb.saveAccountsLedger(stored);
    await _enqueueAccountLedger(stored);
  }

  Future<void> _enqueueAccountLedger([List<Map<String, dynamic>>? rows]) async {
    final ledger = rows ?? await _localDb.getAccountsLedger();
    final queue = await _localDb.getAccountsQueue();
    final queued = queue.map(_accountClientId).toSet();
    var changed = false;
    for (final row in ledger) {
      if (!_isSyncableAccount(row)) continue;
      if ((row['syncStatus'] ?? '').toString() == 'synced') continue;
      final id = _accountClientId(row);
      if (id.isEmpty || queued.contains(id)) continue;
      queue.add({..._accountRecord(row), 'syncStatus': 'pending'});
      queued.add(id);
      changed = true;
    }
    if (changed) await _localDb.saveAccountsQueue(queue);
  }

  /// Other devices' POS accounts. Pending local rows are kept.
  Future<int> pullAccountsFromCloud() async {
    final token = await _token();
    if (token.isEmpty) return 0;
    final res = await _api.getSyncedPosAccounts(token);
    if (!res.success) return 0;
    final remote = _asMapList(res.data, keys: ['data', 'records', 'entries']);
    final local = await _localDb.getAccountsLedger();
    final byId = <String, Map<String, dynamic>>{};
    for (final row in local) {
      final id = _accountClientId(row);
      byId[id] = {...row, 'clientId': id};
    }
    for (final row in remote) {
      final id = (row['clientId'] ?? row['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final existing = byId[id];
      if (existing != null && existing['syncStatus'] == 'pending') continue;
      byId[id] = {...row, 'clientId': id, 'syncStatus': 'synced'};
    }
    await _localDb.saveAccountsLedger(byId.values.toList());
    final queue = await _localDb.getAccountsQueue();
    queue.removeWhere((q) {
      final id = _accountClientId(q);
      final row = byId[id];
      return row != null && row['syncStatus'] == 'synced';
    });
    await _localDb.saveAccountsQueue(queue);
    return remote.length;
  }

  List<Map<String, dynamic>> _asMapList(
    dynamic raw, {
    List<String> keys = const ['data'],
  }) {
    if (raw is List) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (raw is Map) {
      for (final k in keys) {
        if (raw[k] is List) {
          return (raw[k] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
      }
    }
    return const [];
  }
}