import 'print_preference_service.dart';
import 'package:uuid/uuid.dart';
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'cloud_sales.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../controllers/auth_controller.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/storage/auth_store.dart';
import '../core/utils/business_day.dart';
import '../core/utils/customer_credit.dart';
import '../models/auth_models.dart';
import 'master_sync_service.dart';
import '../core/utils/product_uom.dart';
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

  /// Why the last push left records pending, if it did.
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
    bool activeOnly = false,
    bool inactiveOnly = false,
    int? limit = 200,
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
          locId =
              (shift?['locationId'] ??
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
          locationId: locId,
        );
      }
    }

    // One-shot repair per DB: location overlay left stock_quantity=0 while
    // companyStock in raw_json still has qty.
    if (offset == 0 && query.trim().isEmpty && stockFilter == 'all') {
      try {
        final done = await _sqlite.getSyncMeta('stock_company_repair_v1') ?? '';
        if (done != '1') {
          await _sqlite.repairStockFromCompanyField();
          await _sqlite.setSyncMeta('stock_company_repair_v1', '1');
        }
      } catch (_) {
        /* ignore */
      }
    }

    final local = await _sqlite.getProducts(
      query: query,
      categoryId: categoryId,
      categoryIds: categoryIds,
      stockFilter: stockFilter,
      activeOnly: activeOnly,
      inactiveOnly: inactiveOnly,
      limit: limit,
      offset: offset,
    );
    // Filtered / empty SQLite results are valid — do not replace with the
    // unfiltered JSON cache (that made product search look broken).
    final hasFilter =
        query.trim().isNotEmpty ||
        stockFilter != 'all' ||
        (categoryId != null && categoryId.isNotEmpty) ||
        (categoryIds != null && categoryIds.isNotEmpty);
    if (local.isNotEmpty || hasFilter || _sqlite.isOpen) return local;
    final cached = await _localDb.getProductsCache();
    if (inactiveOnly) {
      return cached.where((row) => row['isActive'] == false && row['isDeleted'] != true).toList();
    }
    return activeOnly
        ? cached
              .where(
                (row) => row['isActive'] != false && row['isDeleted'] != true,
              )
              .toList()
        : cached;
  }

  /// A sale line uses current cloud units and prices but the device's stock
  /// balance, which may already include local transactions.
  Future<({Map<String, dynamic> product, bool offline})> saleItemUnits(
    Map<String, dynamic> local,
  ) async {
    final company = _api.activeCompanyId;
    final token = await _token();
    if (company != _api.activeCompanyId) throw StateError('Company changed.');
    if (token.isEmpty ||
        local['syncStatus'] == 'LOCAL' ||
        local['id'] == 'custom') {
      return (product: local, offline: token.isEmpty);
    }
    final ids = {
      for (final key in ['id', 'syncId'])
        if (local[key] is String && local[key].isNotEmpty) local[key] as String,
    };
    final result = await _api.checkCatalog(token, {
      'table': 'products',
      'ids': ids.toList(),
      'includeSyncIds': true,
    }, timeout: const Duration(seconds: 6));
    if (company != _api.activeCompanyId) throw StateError('Company changed.');
    if (!result.success) {
      if (result.status == null) return (product: local, offline: true);
      throw StateError(result.message);
    }
    final rows = result.data;
    if (rows is! List) throw StateError('Could not read item units.');
    final cloud =
        rows
            .whereType<Map>()
            .where((r) => r['id'] == local['id'])
            .firstOrNull ??
        rows
            .whereType<Map>()
            .where((r) => r['id'] == local['syncId'])
            .firstOrNull ??
        rows
            .whereType<Map>()
            .where((r) => ids.contains(r['syncId']))
            .firstOrNull;
    if (cloud == null) {
      if (local['id'].toString().startsWith('local-prod-') &&
          local['syncStatus'] == 'PENDING') {
        return (product: local, offline: false);
      }
      throw StateError('Item is no longer in the cloud catalog.');
    }
    if (cloud['isDeleted'] == true ||
        cloud['isActive'] == false ||
        cloud['showInPos'] == false) {
      throw StateError('Item is unavailable for sale.');
    }
    final live = mapLiveProduct(Map<String, dynamic>.from(cloud))!;
    final units = configuredProductUnits(live).toList();
    final primary = units
        .where(
          (u) =>
              u['allowSale'] != false && u['unitName'] == live['salesUnitName'],
        )
        .firstOrNull;
    return (
      product: {
        ...local,
        for (final key in [
          'stockUnitName',
          'stockUnit',
          'salesUnitName',
          'salesUnit',
          'salesConversionFactor',
          'conversionFactor',
          'allowFractionalQty',
        ])
          key: live[key],
        'units': units,
        'productUnits': units,
        'sellingPrice': primary?['sellingPrice'] ?? live['sellingPrice'],
        'wholesalePrice': primary?['wholesalePrice'] ?? live['wholesalePrice'],
        'minWholesaleQty':
            primary?['minWholesaleQty'] ?? live['minWholesaleQty'],
        'productUnitId': primary?['id'],
        'unitId': null,
      },
      offline: false,
    );
  }

  Future<void> refreshProductCatalog() async {
    try {
      await MasterSyncService.instance.refreshCatalog(await _token());
    } catch (error) {
      debugPrint('[Items] catalog refresh failed: $error');
    }
  }

  Future<Map<String, int>> getProductStats() => _sqlite.getProductStats();

  Future<Map<String, dynamic>?> findProductByBarcode(String code) async {
    // Local catalog only — Get from Cloud seeds barcodes into SQLite.
    return _sqlite.getProductByBarcode(code);
  }

  Future<List<Map<String, dynamic>>> loadCategories({
    bool forceRefresh = false,
  }) async {
    // Login and Get from Cloud refresh categories. Pages read local data.
    if (forceRefresh) {
      final token = await _token();
      if (token.isNotEmpty) {
        await MasterSyncService.instance.refreshCatalog(token);
      }
    }
    final local = await _sqlite.getCategories();
    if (local.isNotEmpty) return local;
    return _localDb.getCategoriesCache();
  }

  // ─── Customers & Suppliers ─────────────────────────────────────────────────
  static const _creditKey = 'customer_pos_credit_v1';
  int _creditRevision = 0;

  Future<List<CreditRow>> _readCredit() async {
    final raw = await _sqlite.getSyncMeta(_creditKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List).cast<CreditRow>();
  }

  Future<void> _rememberCredit(CreditRow sale, CreditRow payload) async {
    try {
      final company = _api.activeCompanyId;
      if (company.isEmpty ||
          !_sqlite.isOpenForCompany(company) ||
          sale['companyId'] != company)
        return;
      _creditRevision++;
      final rows = creditAfterSale(await _readCredit(), sale, payload);
      if (_sqlite.isOpenForCompany(company)) {
        await _sqlite.setSyncMeta(_creditKey, jsonEncode(rows));
      }
    } catch (err) {
      debugPrint('[Sale] credit cache update failed: $err');
    }
  }

  Future<void> _refreshCredit() async {
    final company = _api.activeCompanyId;
    if (company.isEmpty || !_sqlite.isOpenForCompany(company)) return;
    final revision = ++_creditRevision;
    try {
      final token = await _token();
      if (token.isEmpty || company != _api.activeCompanyId) return;
      final result = await _api.customerCredit(token);
      final data = result.data;
      if (result.success &&
          revision == _creditRevision &&
          data is Map &&
          data['companyId'] == company &&
          data['invoices'] is List &&
          _sqlite.isOpenForCompany(company) &&
          company == _api.activeCompanyId) {
        await _sqlite.setSyncMeta(_creditKey, jsonEncode(data['invoices']));
        final bases = data['baseBalances'] ?? data['legacyBalances'];
        if (bases is Map) {
          await _sqlite.setSyncMeta('customer_base_balances', jsonEncode(bases));
        }
        if (data['payments'] is List && _sqlite.isOpenForCompany(company)) {
          await _sqlite.setSyncMeta(
            'pos_receipts',
            jsonEncode(data['payments']),
          );
        }
      }
    } catch (err) {
      debugPrint('[Customers] using cached credit: $err');
    }
  }

  Future<int> dashboardCustomerCount() async {
    final company = _localDb.activeCompanyId;
    try {
      final token = await _token();
      if (token.isNotEmpty && company == _localDb.activeCompanyId) {
        final result = await _api.customerStats(token);
        final stats = result.data;
        if (result.success && stats is Map && stats['posActive'] is int &&
            company == _localDb.activeCompanyId) {
          final count = stats['posActive'] as int;
          await _sqlite.setSyncMeta('dashboard_active_customers', '$count');
          return count;
        }
      }
    } catch (error) {
      debugPrint('[Dashboard] customer count unavailable: $error');
    }
    if (company != _localDb.activeCompanyId) return 0;
    final saved = int.tryParse(await _sqlite.getSyncMeta('dashboard_active_customers') ?? '');
    if (saved != null) return saved;
    final count = await _sqlite.countActiveCustomers();
    if (count > 0) return count;
    return (await _localDb.getCustomersCache()).where(
      (row) => row['isActive'] != false && row['isDeleted'] != true,
    ).length;
  }

  Future<Map<String,dynamic>> liveCustomerPage(int page,String search,String filter,
      {bool Function()? stillCurrent}) async {
    final company = _api.activeCompanyId;
    final token = await _token();
    void checkScope() {
      if (company.isEmpty || company != _api.activeCompanyId || token.isEmpty ||
          stillCurrent?.call() == false) throw StateError('Customer request no longer active.');
    }
    Future<Map> fetchPage(String mode) async {
      checkScope();
      final res = await _api.customerPage(token,page,search,mode);
      checkScope();
      if (!res.success) throw StateError(res.message);
      final body = res.data;
      if (body is! Map || body['pagination']?['page'] != page ||
          body['pagination']?['total'] is! int || body['data'] is! List ||
          (body['data'] as List).length > 20 || (body['data'] as List).any((r) =>
          r is! Map || r['id'] is! String || (r['companyId'] != null && r['companyId'] != company))) {
        throw StateError('Invalid customer page.');
      }
      return body;
    }
    var body = await fetchPage(filter);
    final initial = body['data'] as List;
    // An older API filters "owes" using warehouse balances. Start with all
    // candidates instead so POS-only debtors aren't silently left out.
    final localFilter = filter == 'owes' && body['pagination']['balanceSource'] != 'pos-ledger' &&
        (initial.isEmpty || initial.any((r) => r['ledgerClosingCents'] == null));
    if (localFilter) body = await fetchPage('all');
    final rows = List<Map<String,dynamic>>.from(body['data']);
    Future<Map<String,dynamic>> resolve(Map<String,dynamic> row) async {
      checkScope();
      var cents = row['ledgerClosingCents'];
      if (cents == null) {
        final result = await _api.partyLedger(token,'customer',row['id'],'',{'page':1,'limit':20});
        checkScope();
        if (!result.success) throw StateError(result.message);
        final ledger = result.data;
        if (ledger is! Map || ledger['party']?['id'] != row['id'] || ledger['kind'] != 'customer') {
          throw StateError('Invalid customer ledger.');
        }
        final summary = ledger['summary'];
        cents = summary?['closing'];
        if (cents == null && summary?['opening'] is int && summary?['debit'] is int && summary?['credit'] is int) {
          cents = summary['opening'] + summary['debit'] - summary['credit'];
        }
      }
      if (cents is! int) throw StateError('The API did not return a ledger closing balance.');
      return {...row,'accountBalance':cents / 100};
    }
    final data = <Map<String,dynamic>>[];
    for (var i=0; i<rows.length; i+=4) {
      data.addAll(await Future.wait(rows.skip(i).take(4).map(resolve)));
    }
    return {'pagination':body['pagination'],'filteredOnDevice':localFilter,
      'data':localFilter ? data.where((r)=>r['accountBalance']>0).toList() : data};
  }

  Future<List<Map<String, dynamic>>> loadCustomers({
    String query = '',
    int? limit = 200,
    bool refreshCredit = false,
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
    final scope = _api.activeCompanyId;
    if (forceRefresh || refreshCredit) await _refreshCredit();
    final credits = await _readCredit();
    final legacyBalances =
        jsonDecode(
              await _sqlite.getSyncMeta('customer_legacy_balances_v1') ?? '{}',
            )
            as Map;
    final base = jsonDecode(await _sqlite.getSyncMeta('customer_base_balances') ?? 'null') as Map? ?? legacyBalances;
    final receipts = <String, CreditRow>{};
    for (final r
        in jsonDecode(await _sqlite.getSyncMeta('pos_receipts') ?? '[]')
            as List) {
      receipts[r['clientId']] = r;
    }
    for (final r in await _localDb.getAccountsLedger()) {
      if (r['type'] != 'customer_payment' || r['partyId'] == null) continue;
      receipts.putIfAbsent(
        _accountClientId(r),
        () => {
          'customerId': r['partyId'],
          'date': r['date'],
          'reference': r['voucher'],
          'amount': r['amount'] ?? r['debit'],
        },
      );
    }
    for (final r in receipts.values) {
      if (r['amount'] is! num) continue;
      credits.add({
        'customerId': r['customerId'],
        'reference': r['reference'],
        'createdAt': r['date'],
        'charge': 0,
        'refunded': r['amount'],
        'payment': true,
        'type': 'customer_payment',
      });
    }
    if (scope != _api.activeCompanyId) return [];
    final local = await _sqlite.getCustomers(query: query, limit: limit);
    List<Map<String, dynamic>> addLegacy(List<Map<String, dynamic>> rows) =>
        withCustomerCredit(rows, credits, bases: base);
    if (local.isNotEmpty) return addLegacy(local);
    final term = query.trim().toLowerCase();
    if (term.isNotEmpty &&
        _sqlite.isOpen &&
        (await _sqlite.getCustomers(limit: 1)).isNotEmpty) {
      return const [];
    }
    final cached = addLegacy(await _localDb.getCustomersCache());
    if (term.isEmpty) return cached;
    final separators = RegExp(r'[+()\s-]');
    final digits = term.replaceAll(separators, '');
    final phoneQuery = RegExp(r'^\d+$').hasMatch(digits);
    return cached.where((row) {
      final phone = (row['phone'] ?? '').toString();
      return (phoneQuery &&
              phone.replaceAll(separators, '').contains(digits)) ||
          ['name', 'phone', 'email'].any(
            (field) =>
                (row[field] ?? '').toString().toLowerCase().contains(term),
          );
    }).toList();
  }

  Map<String, dynamic> _customerCloudPayload(Map<String, dynamic> payload) {
    final company = (payload['company'] ?? payload['companyName'] ?? '')
        .toString();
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

  Future<ApiResponse<dynamic>> createCustomer(
    Map<String, dynamic> payload,
  ) async {
    final token = await _token();
    if (token.isNotEmpty) {
      final res = await _api.createCustomer(
        token,
        _customerCloudPayload(payload),
      );
      if (res.success && res.data is Map) {
        final serverMap = Map<String, dynamic>.from(res.data as Map);
        await _storeCustomer(serverMap);
        return res;
      }
      if (res.status != null && !res.retryable) return res;
    }
    final id =
        payload['id'] ?? 'local-cust-${DateTime.now().millisecondsSinceEpoch}';
    final record = {...payload, 'id': id};
    await _storeCustomer(record);
    await _localDb.addCustomerActionToQueue({
      'action': 'upsert',
      'payload': record,
    });
    return ApiResponse(
      success: true,
      data: record,
      message: 'Customer saved locally',
    );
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
      return const ApiResponse(
        success: false,
        message: 'Customer id is required',
      );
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
    final localOnly =
        id.startsWith('local-cust-') || RegExp(r'^c\d+$').hasMatch(id);
    if (token.isNotEmpty && !localOnly) {
      final res = await _api.updateCustomer(
        token,
        id,
        _customerCloudPayload(payload),
      );
      if (res.success && res.data is Map) {
        final serverMap = Map<String, dynamic>.from(res.data as Map);
        await _sqlite.upsertCustomers([serverMap]);
        return res;
      }
      if (res.status != null && !res.retryable) return res;
    }
    await _localDb.addCustomerActionToQueue({
      'action': 'upsert',
      'payload': record,
    });
    return ApiResponse(
      success: true,
      data: record,
      message: 'Customer saved locally',
    );
  }

  Future<bool> _photoQueue = Future.value(true);

  Future<bool> syncProductPhotos() {
    final company = _localDb.activeCompanyId;
    bool active() =>
        company.isNotEmpty &&
        _sqlite.isOpenForCompany(company) &&
        _api.activeCompanyId == company;
    return _photoQueue = _photoQueue.then((_) async {
      try {
        if (!active()) return true;
        final jobs = await _sqlite.pendingProductPhotos();
        if (jobs.isEmpty) return true;
        final token = await _token();
        if (token.isEmpty) return false;
        final docs = await getApplicationDocumentsDirectory();
        var ok = true;
        for (final job in jobs) {
          if (!active()) return false;
          final id = job['id'] as String;
          final source = job['image'] as String;
          if (!MasterSqliteDb.isPickerPhoto(source)) return false;
          final file = File(
            path.join(
              docs.path,
              'bisonstechs_pos',
              'media',
              path.basename(source),
            ),
          );
          if (await FileSystemEntity.type(file.path, followLinks: false) !=
                  FileSystemEntityType.file ||
              await file.length() > 5 * 1024 * 1024) {
            ok = false;
            continue;
          }
          final encoded = base64Encode(await file.readAsBytes());
          if (!active()) return false;
          final res = await _api.uploadProductPhoto(
            token,
            company,
            id,
            encoded,
          );
          final data = res.data;
          if (!active()) return false;
          if (!res.success ||
              data is! Map ||
              data['companyId'] != company ||
              data['id'] != id ||
              data['url'] is! String) {
            if (res.retryable) return false;
            ok = false;
            continue;
          }
          await _sqlite.finishProductPhoto(id, source, data['url'] as String);
        }
        return ok;
      } catch (_) {
        return false; // The durable job remains available for retry.
      }
    });
  }

  /// Product saves stay local. Only attached photos upload automatically.
  Future<ApiResponse<dynamic>> saveProduct(Map<String, dynamic> product) async {
    final id =
        (product['id'] ?? 'local-prod-${DateTime.now().millisecondsSinceEpoch}')
            .toString();
    final previous = await _sqlite.productSyncState(id);
    final syncId = (product['syncId'] ?? previous?['syncId'] ?? id).toString();
    final active = (product['isActive'] ?? previous?['isActive']) != false;
    final wasInactive = previous?['isActive'] == false;
    final wasSynced = previous?['syncStatus'] == 'SYNCED';
    final version = previous?['updatedAt'];
    final pendingActivation = previous?['reactivateFrom'];
    final from = wasSynced
        ? (wasInactive && active ? version : null)
        : pendingActivation;
    final record = {
      ...?previous,
      ...product,
      'id': id,
      'syncId': syncId,
      'syncStatus': 'PENDING',
      'isActive': active,
      'reactivateFrom': active ? from : null,
      'updatedAt': DateTime.now().toIso8601String(),
      // Explicit local image edit — may clear; cloud sync must not wipe otherwise.
      '_localImageUpdate': product['_preserveImage'] != true,
    }..remove('_preserveImage');
    await _sqlite.upsertProducts([record]);
    unawaited(syncProductPhotos());
    unawaited(StockAlertService.instance.checkAndNotify());
    return ApiResponse(
      success: true,
      data: record,
      message: 'Product saved locally',
    );
  }

  Future<bool> changeProductStatus(String id, bool active) async {
    final company = _sqlite.catalogCompany;
    final product = await _sqlite.productSyncState(id);
    if (product == null || product['isDeleted'] == true) throw StateError('Item unavailable.');
    if (product['isActive'] == active) return product['syncStatus'] == 'SYNCED';
    final token = await _token();
    if (token.isNotEmpty && product['syncStatus'] == 'SYNCED') {
      var result = await _api.setItemStatus(token, id, active);
      final syncId = (product['syncId'] ?? id).toString();
      if (result.status == 404 && syncId != id && _sqlite.isOpenForCompany(company)) {
        result = await _api.setItemStatus(token, syncId, active);
      }
      if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed.');
      if (result.success && result.data is Map) {
        final latest = await _sqlite.productSyncState(id);
        if (latest == null || latest['isDeleted'] == true) throw StateError('Item unavailable.');
        await _sqlite.upsertProducts([{
          ...latest,
          'id': id,
          'isActive': active,
          'reactivateFrom': null,
          'updatedAt': latest['syncStatus'] == 'SYNCED'
              ? result.data['updatedAt'] : latest['updatedAt'],
        }]);
        return true;
      }
      final localOnly = result.status == 404 && (id.startsWith('local-') || id.startsWith('mj-'));
      if (result.status != null && !result.retryable && !localOnly) {
        throw StateError(result.message);
      }
    }
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed.');
    await saveProduct({...product, 'id': id, 'isActive': active, '_preserveImage': true});
    return false;
  }

  Future<void> deleteProduct(String id) async {
    final company = _sqlite.catalogCompany;
    final token = await _token();
    var result = await _api.moveItemToBin(token, id);
    if (result.status == 404) {
      final local = await _sqlite.productSyncState(id);
      final syncId = (local?['syncId'] ?? id).toString();
      if (syncId != id) result = await _api.moveItemToBin(token, syncId);
      if (result.status == 404 && local != null && local['syncStatus'] != 'SYNCED') {
        await MasterSyncService.instance.pushPendingMasterData(token);
        if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
        result = await _api.moveItemToBin(token, syncId);
      }
    }
    if (!result.success) throw StateError(result.message);
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
    final cloudId = result.data['id'].toString();
    await _sqlite.deleteProductsByIds({id, cloudId});
  }

  Future<List<Map<String, dynamic>>> listBin(String kind) async {
    final result = await _api.binRequest(await _token(), 'GET', kind);
    if (!result.success) throw StateError(result.message);
    return _asMapList(result.data);
  }

  Future<void> changeBin(String kind, String id, {required bool restore}) async {
    final token = await _token();
    final result = await _api.binRequest(
      token, restore ? 'POST' : 'DELETE', kind, id: id, restore: restore,
    );
    if (!result.success) throw StateError(result.message);
    if (restore) {
      try {
        await MasterSyncService.instance.refreshCatalog(token);
        if (kind == 'sales') await _refreshCredit();
      } catch (error) {
        debugPrint('[Bin] cache refresh failed: $error');
      }
    }
  }

  Future<void> deleteCustomerPayment(String customerId,String source,String id) async {
    final company=_api.activeCompanyId;
    final token=await _token();
    if(company.isEmpty || company!=_api.activeCompanyId || token.isEmpty) throw StateError('Select the active company.');
    final result=await _api.deleteCustomerPayment(token,customerId,source,id);
    if(!result.success) throw StateError(result.message);
  }

  /// Edit a Payment In record. Cloud payments are immutable, so the old record
  /// is voided (synced) or dropped locally (pending) and a fresh payment is
  /// posted with the edited values.
  Future<void> updateCustomerPayment({
    required String customerId,
    required String customerName,
    required String oldClientId,
    required bool wasSynced,
    required double amount,
    required String method,
    required String note,
    DateTime? paymentDate,
    String? billingName,
    double discount = 0,
  }) async {
    if (oldClientId.isEmpty) throw ArgumentError('Missing payment id');
    if (wasSynced) {
      await deleteCustomerPayment(customerId, 'pos', oldClientId);
    }
    final company = _localDb.activeCompanyId;
    final rows = await _localDb.getAccountsLedger();
    if (company != _localDb.activeCompanyId) {
      throw StateError('Company changed');
    }
    await _localDb.saveAccountsLedger([
      for (final row in rows)
        if (_accountClientId(row) != oldClientId) row,
    ]);
    final queue = await _localDb.getAccountsQueue();
    await _localDb.saveAccountsQueue([
      for (final row in queue)
        if (_accountClientId(row) != oldClientId) row,
    ]);
    await recordPartyPayment(
      'customer',
      customerId,
      customerName,
      amount,
      method,
      note,
      paymentDate: paymentDate,
      billingName: billingName,
      discount: discount,
    );
  }

  Future<ApiResponse<dynamic>> deleteSale(String id) async {
    final company = _sqlite.catalogCompany;
    final token = await _token();
    var result = await _api.deleteSale(token, id);
    if (result.status == 404) {
      final rows = await loadSales();
      final pending = rows.where((row) => row['id'] == id && row['syncStatus'] != 'synced');
      if (pending.isNotEmpty && _sqlite.isOpenForCompany(company)) {
        final upload = await _api.syncSales(token, {
          'sales': [{...pending.first, 'type': 'SALE'}],
        });
        final accepted = _asMapList(upload.data).where((row) => row['id'] == id).firstOrNull;
        if (!upload.success || !['success', 'skipped'].contains(accepted?['status'])) {
          return ApiResponse(success: false, message: accepted?['reason'] ?? upload.message);
        }
        result = await _api.deleteSale(token, id);
      }
    }
    if (result.success && _sqlite.isOpenForCompany(company)) {
      await _localDb.removeFromSalesQueue([id]);
      await _sqlite.deleteLocalSale(id);
      try {
        await _refreshCredit();
        await MasterSyncService.instance.refreshCatalog(token);
      } catch (error) {
        debugPrint('[Bin] cache refresh failed: $error');
      }
    }
    return result;
  }

  /// Local-first category save — never waits on API.
  Future<ApiResponse<dynamic>> saveCategory(
    Map<String, dynamic> category,
  ) async {
    final id =
        (category['id'] ?? 'local-cat-${DateTime.now().millisecondsSinceEpoch}')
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
        {...record, 'categoryId': parentId, 'parentId': parentId},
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

  Future<ApiResponse<dynamic>> submitStockIn(
    Map<String, dynamic> payload,
  ) async {
    final productId = (payload['productId'] ?? '').toString();
    final qty = double.tryParse('${payload['quantity'] ?? 0}') ?? 0;
    final localPayload = {
      ...payload,
      'reference': (payload['reference'] ?? '').toString(),
      'idempotencyKey':
          (payload['idempotencyKey'] ??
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
    final id =
        (supplier['id'] ?? 'local-sup-${DateTime.now().millisecondsSinceEpoch}')
            .toString();
    final record = {...supplier, 'id': id};
    final company = _localDb.activeCompanyId;
    final token = await _token();
    if (token.isNotEmpty) {
      final res = isEdit && !id.startsWith('local-sup-')
          ? await _api.updateSupplier(token, id, supplier)
          : await _api.createSupplier(token, supplier);
      if (company != _localDb.activeCompanyId) {
        return const ApiResponse(success: false, message: 'Company changed.');
      }
      if (res.success) {
        final saved = await _cacheSyncedSupplier(id, record, res.data);
        return ApiResponse(success: true, data: saved ?? res.data);
      }
      if (res.status != null && !res.retryable) return res;
    }
    if (company != _localDb.activeCompanyId) {
      return const ApiResponse(success: false, message: 'Company changed.');
    }
    final cached = await _localDb.getSuppliersCache();
    cached.removeWhere((row) => row['id'] == id);
    await _localDb.saveSuppliersCache([record, ...cached]);
    await _localDb.addSupplierActionToQueue({
      'action': isEdit ? 'update' : 'create',
      'id': id,
      'payload': record,
    });
    return ApiResponse(
      success: true,
      data: record,
      message: 'Supplier saved locally',
    );
  }

  Future<Map<String, dynamic>?> _cacheSyncedSupplier(
    String id,
    Map<String, dynamic> draft,
    dynamic data,
  ) async {
    final cloud = data is Map ? (data['supplier'] ?? data) : null;
    if (cloud is! Map || (cloud['id'] ?? cloud['_id']) == null) return null;
    final saved = {
      ...draft,
      ...Map<String, dynamic>.from(cloud),
      'id': (cloud['id'] ?? cloud['_id']).toString(),
    };
    final latest = await _localDb.getSuppliersCache();
    latest.removeWhere((row) => row['id'] == id || row['id'] == saved['id']);
    await _localDb.saveSuppliersCache([saved, ...latest]);
    return saved;
  }

  Future<Map<String,dynamic>> liveSupplierPage(int page,String query,String status) async {
    final company=_api.activeCompanyId,token=await _token();
    if(company.isEmpty || token.isEmpty || company!=_api.activeCompanyId) throw StateError('Select a company.');
    final res=await _api.supplierPage(token,page,query,status);
    final body=res.data;
    if(!res.success || company!=_api.activeCompanyId || body is! Map ||
        body['pagination']?['page']!=page || body['data'] is! List ||
        (body['data'] as List).any((r)=>r is! Map || r['id'] is! String || r['companyId']!=company)) {
      throw StateError('Could not load live suppliers.');
    }
    return Map<String,dynamic>.from(body);
  }

  Future<List<Map<String,dynamic>>> recentSalePrices(String id,{int limit=5}) async {
    final company=_api.activeCompanyId;
    final token=await _token();
    if(company.isEmpty || token.isEmpty || company!=_api.activeCompanyId) throw StateError('Select a company.');
    final res=await _api.recentSalePrices(token,id,limit:limit);
    if(!res.success || res.data is! List || company!=_api.activeCompanyId) throw StateError('Price history unavailable.');
    return List<Map<String,dynamic>>.from(res.data);
  }

  Future<void> deleteParty(String company,String id,{required bool supplier}) async {
    final token = await _token();
    if(company.isEmpty || company!=_api.activeCompanyId || token.isEmpty) throw StateError('Sign in to the selected company.');
    final res=supplier ? await _api.deleteSupplier(token,id) : await _api.deleteCustomer(token,id);
    if(!res.success) throw StateError(res.message.isEmpty?'Server refused deletion.':res.message);
    if(company==_localDb.activeCompanyId && company==_api.activeCompanyId) {
      final rows=supplier?await _localDb.getSuppliersCache():await _localDb.getCustomersCache();
      rows.removeWhere((r)=>r['id']==id || r['_id']==id);
      if(company!=_localDb.activeCompanyId) return;
      if(supplier) {
        await _localDb.saveSuppliersCache(rows);
      } else {
        await _localDb.saveCustomersCache(rows);
        if(_sqlite.isOpenForCompany(company)) await _sqlite.deleteCustomersByIds([id]);
      }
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

  Future<List<Map<String, dynamic>>> listPurchases({
    String? supplierId,
    bool unpaid = false,
  }) async {
    final response = await _api.listPurchases(await _token(), {
      if (supplierId != null) 'supplierId': supplierId,
      if (unpaid) 'unpaid': 'true',
    });
    if (!response.success || response.data is! List)
      throw StateError(response.message);
    return (response.data as List)
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
  }

  Future<ApiResponse<dynamic>> createPurchase(
    Map<String, dynamic> payload,
  ) async {
    final token = await _token();
    final response = await _api.createPurchase(token, payload);
    if (response.success) {
      unawaited(
        MasterSyncService.instance
            .refreshCatalog(token)
            .then<void>(
              (_) {},
              onError: (Object error) {
                debugPrint('[Purchase] catalog refresh failed: $error');
              },
            ),
      );
    }
    return response;
  }

  Future<ApiResponse<dynamic>> payPurchase(
    Map<String, dynamic> payload,
  ) async => _api.payPurchase(await _token(), payload);

  // ─── Sales, Held Sales & Returns ───────────────────────────────────────────
  Future<Map<String, dynamic>> saleForInvoice(String id) async {
    final result = await _api.getSale(await _token(), id);
    if (!result.success || result.data is! Map) {
      throw StateError('Could not load the invoice.');
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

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
        await _rememberCredit(Map<String, dynamic>.from(saved), payload);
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

  Future<List<Map<String, dynamic>>> cloudSales() async =>
      CloudSales(_api, await _token()).list();

  Future<List<Map<String, dynamic>>> registerSales() async {
    final company = _sqlite.catalogCompany;
    final remote = await cloudSales();
    final queued = await _localDb.getSalesQueue();
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
    final ids = remote.map((sale) => sale['id']).toSet();
    final local = await _sqlite.listAllLocalSales();
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
    return _mergeSales([
      ...queued.where((sale) => !ids.contains(sale['id'])),
      ...local.where((sale) => sale['syncStatus'] == 'pending' && !ids.contains(sale['id'])),
    ], remote);
  }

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
      final items = (payload['items'] as List? ?? const []).whereType<Map>();
      for (final id in {
        for (final item in items)
          if (item['isCustom'] != true && item['productId'] != null)
            item['productId'].toString(),
      }) {
        final product = await _sqlite.productSyncState(id);
        if (product?['isActive'] == false || product?['isDeleted'] == true) {
          return ApiResponse(
            success: false,
            message:
                '${product?['name'] ?? 'Item'} is inactive. Remove it before checkout.',
          );
        }
      }
      final cloud = CloudSales(_api, await _token());
      final result = await cloud.create(payload);
      if (result.success) {
        // A cache failure must never turn a committed sale into a retry.
        await _rememberCredit(result.data as CreditRow, payload);
        try {
          await _deductLocalStock(payload, stockPolicy);
        } catch (error) {
          debugPrint('[Sale] stock cache update failed: $error');
        }
      }
      return result;
    } finally {
      _changingSales = false;
    }
  }

  Future<void> _deductLocalStock(
    Map<String, dynamic> payload,
    PosStockPolicy policy,
  ) async {
    final rawItems = payload['items'];
    if (rawItems is! List) return;
    for (final item in rawItems.whereType<Map>()) {
      final pid = (item['productId'] ?? '').toString();
      final qty =
          double.tryParse('${item['quantity'] ?? item['qty'] ?? 0}') ?? 0;
      final factor =
          double.tryParse(
            '${item['conversionFactor'] ?? item['salesConversionFactor'] ?? 1}',
          ) ??
          1;
      final baseQty = item['baseQuantity'] != null
          ? (double.tryParse('${item['baseQuantity']}') ?? qty * factor)
          : qty * (factor <= 0 ? 1 : factor);
      if (pid.isNotEmpty && baseQty > 0) {
        await _sqlite.adjustProductStock(
          pid,
          -baseQty,
          policy: policy,
          sale: true,
        );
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
          final list = _asMapList(
            res.data,
            keys: ['heldSales', 'sales', 'data'],
          );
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

  /// Legacy history for local reports and pending sales.
  Future<List<Map<String, dynamic>>> loadSales({
    Map<String, dynamic> query = const {},
    bool syncRemote = false,
  }) async {
    // Accounts and admin can read live rows without importing them into SQLite.
    if (syncRemote) {
      try {
        return await cloudSales();
      } catch (error) {
        debugPrint('[Sales] Account/admin history unavailable: $error');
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
  Future<List<Map<String, dynamic>>> loadShiftHistory({int limit = 100}) async {
    final token = await _token();
    if (token.isEmpty) return const [];
    final out = <Map<String, dynamic>>[];
    for (var page = 1; page <= 20; page += 1) {
      final res = await _api.getShiftHistory(
        token,
        query: {'page': '$page', 'limit': '$limit'},
      );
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

  List<Map<String, dynamic>> _mergeSales(
    List<Map<String, dynamic>> queued,
    List<Map<String, dynamic>> remote,
  ) {
    String invOf(Map s) => (s['invoiceNumber'] ?? s['orderNumber'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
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
      final da =
          DateTime.tryParse('${a['createdAt'] ?? a['date'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db =
          DateTime.tryParse('${b['createdAt'] ?? b['date'] ?? ''}') ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return merged;
  }

  Future<ApiResponse<dynamic>> processReturn(
    Map<String, dynamic> payload,
  ) async {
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
      final res = await _api.syncSales(token, {
        'returns': [localRet],
      });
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
    final company = _localDb.activeCompanyId;
    final token = await _token();
    if (token.isEmpty || company != _localDb.activeCompanyId) {
      return const ApiResponse(
        success: false,
        message: 'Sign in to save the receipt template.',
      );
    }
    final res = await _api.updateReceiptSettings(token, body, company: company);
    if (!res.success) return res;
    if (res.data is! Map || company != _localDb.activeCompanyId) {
      return const ApiResponse(
        success: false,
        message: 'Reopen settings to refresh the receipt template.',
      );
    }
    await _localDb.saveReceiptSettings(Map<String, dynamic>.from(res.data));
    return res;
  }

  Future<Map<String, dynamic>> getPosSettings() => _localDb.getPosSettings();

  Future<void> saveCompanySettings(Map<String, dynamic> values) async {
    await PrintPreferenceService.instance.saveSettings(await _token(), values);
  }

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
    final flow = (pos['postSalePrintFlow'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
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

  Future<int> getPendingSyncCount() async =>
      await _localDb.getPendingSyncCount() +
      await _sqlite.pendingCatalogCount() +
      (await _sqlite.pendingProductPhotos()).length;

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

  /// Get from Cloud: refresh parties, catalog, returns and accounts.
  Future<Map<String, dynamic>> pullAllFromCloud() async {
    final token = await _token();
    if (token.isEmpty) {
      return {'ok': false, 'message': 'Not signed in'};
    }
    final online = await _api.checkConnectivity(token);
    if (!online) {
      return {'ok': false, 'message': 'Offline — cannot fetch from cloud'};
    }

    // Best-effort push of shifts/stock queues first (never catalog).
    try {
      await pushAllPendingLocalData(tokenOverride: token);
    } catch (err) {
      debugPrint('[GetCloud] push-before-pull failed: $err');
    }

    final sync = MasterSyncService.instance;
    await sync.refreshCatalog(token);
    final changes = Map<String, int>.from(sync.received);
    await _refreshCredit();
    var returnsPulled = 0;
    try {
      returnsPulled = await pullReturnsFromCloud();
    } catch (err) {
      debugPrint('[GetCloud] returns: $err');
    }

    var accountsPulled = 0;
    try {
      accountsPulled = await pullAccountsFromCloud();
      final scope = _sqlite.catalogCompany;
      for (final key in await _sqlite.statementKeys()) {
        if (!_sqlite.isOpenForCompany(scope)) break;
        final parts = key.split(':');
        if (parts.length != 3) continue;
        try {
          final statement = await partyStatement(parts[1], parts[2]);
          if (statement['offline'] == true) break;
        } catch (e) {
          debugPrint('[GetCloud] Statement refresh failed: $e');
        }
      }
    } catch (err) {
      debugPrint('[GetCloud] accounts: $err');
    }

    return {
      'ok': true,
      'message': 'Cloud changes checked',
      'products': changes['products'] ?? 0,
      'categories':
          (changes['categories'] ?? 0) + (changes['subcategories'] ?? 0),
      'customers': changes['customers'] ?? 0,
      'suppliers': changes['suppliers'] ?? 0,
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

  /// Login and pull only flush operational queues. Explicit pushes include items.
  Future<bool> pushAllPendingLocalData({
    String? tokenOverride,
    bool includeCatalog = false,
  }) async {
    final token = (tokenOverride ?? await _token()).trim();
    if (token.isEmpty) return false;

    final online = await _api.checkConnectivity(token);
    if (!online) return false;

    var allOk = await syncProductPhotos();
    _lastPushDetail = allOk ? '' : 'Item photos pending';

    // Completed sales use the direct API. Leave legacy invoices untouched.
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
    final supplierCompany = _localDb.activeCompanyId;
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
        if (action == 'delete' &&
            id.isNotEmpty &&
            !id.startsWith('local-sup-')) {
          res = await _api.deleteSupplier(token, id);
        } else if (action == 'update' &&
            id.isNotEmpty &&
            !id.startsWith('local-sup-')) {
          res = await _api.updateSupplier(token, id, payload);
        } else {
          res = await _api.createSupplier(token, payload);
        }
        if (supplierCompany != _localDb.activeCompanyId) return false;
        if (res.success && action != 'delete') {
          await _cacheSyncedSupplier(id, payload, res.data);
        }
        if (!res.success && res.retryable) {
          remaining.add(item);
          allOk = false;
        }
      }
      await _localDb.saveSupplierQueue(remaining);
    }

    if (includeCatalog &&
        !await MasterSyncService.instance.pushPendingMasterData(token)) {
      allOk = false;
      _lastPushDetail = 'Items or categories pending';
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
  Future<bool>? _pushInFlight;

  Future<bool> syncAllPending() {
    return _pushInFlight ??= _pushChanges().whenComplete(
      () => _pushInFlight = null,
    );
  }

  Future<bool> _pushChanges() async {
    _lastPushDetail = '';
    final token = await _token();
    if (token.isEmpty) return false;
    return pushAllPendingLocalData(tokenOverride: token, includeCatalog: true);
  }

  Future<List<Map<String, dynamic>>> _mergePendingCustomers(
    List<Map<String, dynamic>> cloud,
  ) async {
    final names = <String>{
      for (final c in cloud) (c['name'] ?? '').toString().trim().toLowerCase(),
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
      for (final s in cloud) (s['name'] ?? '').toString().trim().toLowerCase(),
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
      final res = await _api.listReturns(
        token,
        query: {'page': '$page', 'limit': '$pageSize'},
      );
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
    final debit = (double.tryParse('${row['debit'] ?? 0}') ?? 0)
        .toStringAsFixed(2);
    final credit = (double.tryParse('${row['credit'] ?? 0}') ?? 0)
        .toStringAsFixed(2);
    final party = (row['party'] ?? '').toString().trim().toLowerCase();
    final type = (row['type'] ?? '').toString();
    return '$voucher|$date|$debit|$credit|$party|$type';
  }

  bool _isSyncableAccount(Map row) {
    final type = (row['type'] ?? '').toString().toLowerCase();
    if (type.isEmpty ||
        type == 'sale' ||
        type == 'sale_link' ||
        type == 'refund') {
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

  Future<Map<String, dynamic>> partyStatement(String kind, String id) async {
    final company = _sqlite.catalogCompany;
    final key = 'statement:$kind:$id';
    final cached = jsonDecode(await _sqlite.getSyncMeta(key) ?? 'null') as Map?;
    final res = await _api.partyLedger(
      await _token(),
      kind,
      id,
      cached?['version'] ?? '',
    );
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
    if (!res.success &&
        (cached == null || [401, 403, 404].contains(res.status))) {
      throw StateError(res.message);
    }
    final source = res.success && res.data?['unchanged'] != true
        ? res.data
        : cached;
    final data = Map<String, dynamic>.from(source as Map);
    if (data['party']['id'] != id) throw StateError('Invalid statement');
    if (res.success) {
      data['checked'] = DateTime.now().toIso8601String();
      await _sqlite.setSyncMeta(key, jsonEncode(data));
    }
    final rows = List<Map<String, dynamic>>.from(data['rows']);
    for (final p in await _localDb.getAccountsQueue()) {
      if (p['partyId'] != id || p['type'] != '${kind}_payment') continue;
      final uid = "account:${p['clientId']}";
      if (rows.any((r) => r['id'] == uid)) continue;
      final amount = ((p['amount'] as num) * 100).round();
      rows.add({
        'id': uid,
        'date': p['date'],
        'reference': p['voucher'] ?? uid,
        'label': 'Payment · pending sync',
        'pending': true,
        'saleEntryId': p['saleEntryId'],
        'debit': kind == 'supplier' ? amount : 0,
        'credit': kind == 'customer' ? amount : 0,
      });
    }
    rows.sort(
      (a, b) => DateTime.parse(a['date']).compareTo(DateTime.parse(b['date'])),
    );
    if (!_sqlite.isOpenForCompany(company)) throw StateError('Company changed');
    return {...data, 'rows': rows, 'offline': !res.success};
  }

  Future<Map<String,dynamic>> partyStatementPage(String kind,String id,Map<String,dynamic> query) async {
    final company=_api.activeCompanyId;
    final token=await _token();
    if(company.isEmpty || company!=_api.activeCompanyId || token.isEmpty) throw StateError('Select the active company.');
    final res=await _api.partyLedger(token,kind,id,'',query);
    if (!res.success || company!=_api.activeCompanyId) throw StateError(res.message);
    if(res.data?['party']?['id']!=id || res.data?['pagination']==null) {
      throw StateError('Paged ledger unavailable. Update the backend.');
    }
    return Map<String,dynamic>.from(res.data);
  }

  /// Sales of this customer with an open due (`paidAmount < grandTotal`).
  /// Requires connectivity — the cloud ledger is the source of truth.
  Future<List<Map<String, dynamic>>> unpaidCustomerSales(
    String customerId,
  ) async {
    final res = await _api.listSales(
      await _token(),
      query: {'customerId': customerId, 'unpaid': '1'},
    );
    if (!res.success || res.data is! List) {
      throw StateError(
        res.message.isEmpty ? 'Could not load unpaid invoices.' : res.message,
      );
    }
    return List<Map<String, dynamic>>.from(res.data as List);
  }

  Future<void> recordPartyPayment(
    String kind,
    String id,
    String name,
    double amount,
    String method,
    String note, {
    String? saleEntryId,
    DateTime? paymentDate,
    String? billingName,
    String? clientId,
    double discount = 0,
    List<Map<String, dynamic>>? allocations,
  }) async {
    if (!amount.isFinite || amount <= 0 || id.isEmpty ||
        !['customer', 'supplier'].contains(kind)) {
      throw ArgumentError('Invalid payment');
    }
    final company = _localDb.activeCompanyId;
    final token = await _token();
    final now = DateTime.now();
    final key = clientId ?? const Uuid().v4();
    final payment = _accountRecord({
      'clientId': key,
      'voucher': key,
      'date': (paymentDate ?? now).toIso8601String(),
      'saleEntryId': ?saleEntryId,
      'billingName': ?billingName,
      'partyId': id,
      'party': name,
      'type': '${kind}_payment',
      'particular': note.isEmpty ? 'Payment · $name' : note,
      'method': method,
      'account': method,
      'debit': kind == 'customer' ? amount : 0,
      'credit': kind == 'supplier' ? amount : 0,
      if (discount > 0) 'discount': discount,
      if (allocations != null && allocations.isNotEmpty)
        'allocations': [
          for (final a in allocations)
            {'saleId': '${a['saleId']}', 'amount': a['amount']},
        ],
    });
    if (token.isEmpty || company != _localDb.activeCompanyId) {
      throw StateError('Sign in to save payments.');
    }
    final response = await _api.syncPosAccounts(token, {'records': [payment]});
    final results = response.data is Map ? _asMapList(response.data['results']) : <Map<String, dynamic>>[];
    final result = results.where((row) => row['clientId'] == key).firstOrNull;
    if (!response.success || !['success', 'skipped'].contains(result?['status'])) {
      throw StateError(result?['message'] ?? response.message);
    }
    if (company != _localDb.activeCompanyId) return;
    try {
      final rows = await _localDb.getAccountsLedger();
      if (company != _localDb.activeCompanyId) return;
      await _localDb.saveAccountsLedger([
        {...payment, 'syncStatus': 'synced', 'cloudId': result?['cloudId']},
        ...rows.where((row) => _accountClientId(row) != key),
      ]);
    } catch (error) {
      debugPrint('[Payment] cache update failed: $error');
    }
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
