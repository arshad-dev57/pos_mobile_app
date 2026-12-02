import 'dart:async';
import 'package:flutter/foundation.dart';
import '../controllers/auth_controller.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/storage/auth_store.dart';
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

  Future<String> _token() async {
    final s = _auth.session ?? await _authStore.getValidSession();
    return s?.accessToken ?? '';
  }

  // ─── Products & Categories ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> loadProducts({
    String query = '',
    String? categoryId,
    bool forceRefresh = false,
  }) async {
    final token = await _token();
    if (forceRefresh && token.isNotEmpty) {
      final res = await _api.fetchAllProducts(token);
      if (res.success && res.data != null && res.data!.isNotEmpty) {
        await _sqlite.upsertProducts(res.data!);
        await _localDb.saveProductsCache(res.data!);
      }
    }

    final local = await _sqlite.getProducts(query: query, categoryId: categoryId);
    if (local.isNotEmpty) return local;

    if (token.isNotEmpty) {
      final res = await _api.searchProducts(
        token,
        q: query,
        categoryId: categoryId,
        limit: 200,
      );
      if (res.success) {
        final list = _asMapList(res.data, keys: ['products', 'data', 'items']);
        if (list.isNotEmpty && query.isEmpty && categoryId == null) {
          await _sqlite.upsertProducts(list);
          await _localDb.saveProductsCache(list);
        }
        return list;
      }
    }

    return _localDb.getProductsCache();
  }

  Future<Map<String, dynamic>?> findProductByBarcode(String code) async {
    final local = await _sqlite.getProductByBarcode(code);
    if (local != null) return local;
    final token = await _token();
    if (token.isEmpty) return null;
    final res = await _api.byBarcode(token, code);
    if (res.success && res.data is Map) {
      return Map<String, dynamic>.from(res.data as Map);
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> loadCategories({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      final local = await _sqlite.getCategories();
      if (local.isNotEmpty) return local;
    }
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.fetchAllCategories(token);
      if (res.success) {
        final list = _asMapList(res.data, keys: ['categories', 'data']);
        if (list.isNotEmpty) {
          await _sqlite.upsertCategories(list);
          await _localDb.saveCategoriesCache(list);
        }
        return list;
      }
    }
    return _localDb.getCategoriesCache();
  }

  // ─── Customers & Suppliers ─────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> loadCustomers({
    String query = '',
    bool forceRefresh = false,
  }) async {
    final token = await _token();
    if (forceRefresh && token.isNotEmpty) {
      final res = await _api.fetchAllCustomers(token);
      if (res.success && res.data != null) {
        await _sqlite.upsertCustomers(res.data!);
        await _localDb.saveCustomersCache(res.data!);
        return res.data!;
      }
    }
    final local = await _sqlite.getCustomers(query: query);
    if (local.isNotEmpty) return local;

    if (token.isNotEmpty) {
      final res = await _api.fetchAllCustomers(token);
      if (res.success && res.data != null) {
        await _sqlite.upsertCustomers(res.data!);
        await _localDb.saveCustomersCache(res.data!);
        return res.data!;
      }
    }
    return _localDb.getCustomersCache();
  }

  Future<ApiResponse<dynamic>> createCustomer(Map<String, dynamic> payload) async {
    final id = (payload['id'] ?? 'local-cust-${DateTime.now().millisecondsSinceEpoch}').toString();
    final record = {...payload, 'id': id};
    await _sqlite.upsertCustomers([record]);
    final cached = await _localDb.getCustomersCache();
    final idx = cached.indexWhere((c) => c['id'].toString() == id);
    if (idx >= 0) {
      cached[idx] = record;
    } else {
      cached.insert(0, record);
    }
    await _localDb.saveCustomersCache(cached);

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.createCustomer(token, payload);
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

  Future<ApiResponse<dynamic>> saveProduct(Map<String, dynamic> product) async {
    final id = (product['id'] ?? 'local-prod-${DateTime.now().millisecondsSinceEpoch}').toString();
    final syncId = (product['syncId'] ?? id).toString();
    final record = {
      ...product,
      'id': id,
      'syncId': syncId,
      'syncStatus': 'PENDING',
      'updatedAt': DateTime.now().toIso8601String(),
    };
    await _sqlite.upsertProducts([record]);
    unawaited(StockAlertService.instance.checkAndNotify());
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.publishMasterData(token, {
        'products': [record],
      });
      if (res.success) {
        await _sqlite.upsertProducts([{...record, 'syncStatus': 'SYNCED'}]);
        return res;
      }
    }
    return ApiResponse(success: true, data: record, message: 'Product saved locally');
  }

  Future<void> deleteProduct(String id) async {
    await _sqlite.markProductDeleted(id);
    final token = await _token();
    if (token.isNotEmpty) {
      await _api.publishMasterData(token, {
        'products': [
          {'id': id, 'isDeleted': true}
        ],
      });
    }
  }

  Future<ApiResponse<dynamic>> saveCategory(Map<String, dynamic> category) async {
    final id = (category['id'] ?? 'local-cat-${DateTime.now().millisecondsSinceEpoch}').toString();
    final record = {
      ...category,
      'id': id,
      'syncId': (category['syncId'] ?? id).toString(),
      'updatedAt': DateTime.now().toIso8601String(),
    };
    await _sqlite.upsertCategories([record]);
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.publishMasterData(token, {
        'categories': [record],
      });
      if (res.success) return res;
    }
    return ApiResponse(success: true, data: record, message: 'Category saved locally');
  }

  Future<void> deleteCategory(String id) async {
    await _sqlite.markCategoryDeleted(id);
    final token = await _token();
    if (token.isNotEmpty) {
      await _api.publishMasterData(token, {
        'categories': [
          {'id': id, 'isDeleted': true}
        ],
      });
    }
  }

  Future<ApiResponse<dynamic>> submitStockIn(Map<String, dynamic> payload) async {
    final productId = (payload['productId'] ?? '').toString();
    final qty = double.tryParse('${payload['quantity'] ?? 0}') ?? 0;
    if (productId.isNotEmpty && qty > 0) {
      await _sqlite.adjustProductStock(productId, qty);
    }
    final movements = await _localDb.getStockMovements();
    movements.insert(0, {
      ...payload,
      'id': 'stk-${DateTime.now().millisecondsSinceEpoch}',
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _localDb.saveStockMovements(movements);

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.stockIn(token, payload);
      if (res.success) return res;
      if (res.status != null && !res.retryable) return res;
    }
    await _localDb.addStockActionToQueue(payload);
    return const ApiResponse(success: true, message: 'Stock updated locally (queued for sync)');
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
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.fetchAllSuppliers(token);
      if (res.success && res.data != null) {
        await _localDb.saveSuppliersCache(res.data!);
        return res.data!;
      }
    }
    return _localDb.getSuppliersCache();
  }

  // ─── Sales, Held Sales & Returns ───────────────────────────────────────────
  Future<ApiResponse<dynamic>> completeSale(Map<String, dynamic> payload) async {
    // Deduct stock locally in SQLite so offline POS stays accurate
    final rawItems = payload['items'];
    if (rawItems is List) {
      for (final item in rawItems.whereType<Map>()) {
        final pid = (item['productId'] ?? '').toString();
        final qty = double.tryParse('${item['quantity'] ?? item['qty'] ?? 0}') ?? 0;
        if (pid.isNotEmpty && qty > 0) {
          await _sqlite.adjustProductStock(pid, -qty);
        }
      }
      unawaited(StockAlertService.instance.checkAndNotify());
    }

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.completeSale(token, payload);
      if (res.success) return res;
      if (res.status != null && !res.retryable) return res;
    }
    // Offline fallback: queue sale locally
    final localSale = {
      ...payload,
      'id': 'local-sale-${DateTime.now().millisecondsSinceEpoch}',
      'invoiceNumber': 'POS-L-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'offline': true,
      'createdAt': DateTime.now().toIso8601String(),
    };
    await _localDb.addSaleToQueue(localSale);
    return ApiResponse(
      success: true,
      data: localSale,
      message: 'Saved offline — will sync when online',
    );
  }

  Future<ApiResponse<dynamic>> holdSale(Map<String, dynamic> payload) async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.holdSale(token, payload);
      if (res.success) return res;
    }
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

  Future<List<Map<String, dynamic>>> loadHeldSales() async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.getHeldSales(token);
      if (res.success) {
        final list = _asMapList(res.data, keys: ['heldSales', 'sales', 'data']);
        await _localDb.saveHeldQueue(list);
        return list;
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

  Future<List<Map<String, dynamic>>> loadSales({
    Map<String, dynamic> query = const {},
  }) async {
    final token = await _token();
    final remote = <Map<String, dynamic>>[];
    if (token.isNotEmpty) {
      final res = await _api.listSales(token, query: query);
      if (res.success) {
        remote.addAll(_asMapList(res.data, keys: ['sales', 'data', 'items']));
      }
    }
    final queued = await _localDb.getSalesQueue();
    return [...queued, ...remote];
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
    final localRet = {
      ...payload,
      'id': 'RET-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      'createdAt': DateTime.now().toIso8601String(),
    };
    await _localDb.addReturnToQueue(localRet);

    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.createReturn(token, payload);
      if (res.success) return res;
      if (res.status != null && !res.retryable) return res;
    }
    return ApiResponse(
      success: true,
      data: localRet,
      message: 'Return saved locally',
    );
  }

  Future<List<Map<String, dynamic>>> loadReturns() =>
      _localDb.getReturnsQueue();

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

  Future<Map<String, dynamic>?> getReceiptSettings() async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.getReceiptSettings(token);
      if (res.success && res.data is Map) {
        final map = Map<String, dynamic>.from(res.data as Map);
        await _localDb.saveReceiptSettings(map);
        return map;
      }
    }
    return _localDb.getReceiptSettings();
  }

  Future<ApiResponse<dynamic>> saveReceiptSettings(
    Map<String, dynamic> body,
  ) async {
    await _localDb.saveReceiptSettings(body);
    final token = await _token();
    if (token.isEmpty) {
      return const ApiResponse(success: true, message: 'Saved locally');
    }
    return _api.updateReceiptSettings(token, body);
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

  Future<int> getPendingSyncCount() => _localDb.getPendingSyncCount();

  Future<bool> checkOnline() async {
    final token = await _token();
    return _api.checkConnectivity(token);
  }

  Future<String?> exportLocalBackup() => _localDb.exportLocalBackup();

  Future<void> syncAllPending() async {
    final token = await _token();
    if (token.isEmpty) return;
    final online = await _api.checkConnectivity(token);
    if (!online) return;

    // 1. Sync queued offline sales
    final salesQueue = await _localDb.getSalesQueue();
    if (salesQueue.isNotEmpty) {
      final res = await _api.syncSales(token, {'sales': salesQueue});
      if (res.success) {
        await _localDb.saveSalesQueue(const []);
        debugPrint('[Sync] synced ${salesQueue.length} offline sales');
      }
    }

    await MasterSyncService.instance.refreshCatalog(token);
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
