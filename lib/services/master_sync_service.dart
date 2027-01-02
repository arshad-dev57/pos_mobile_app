import 'dart:async';

import 'package:flutter/foundation.dart';
import '../core/database/local_db.dart';
import '../core/utils/product_uom.dart';
import '../core/database/master_sqlite_db.dart';
import 'pos_api_service.dart';

/// Background catalog sync service mirroring `accounting-desktop/src/master-sync.cjs`.
class MasterSyncService extends ChangeNotifier {
  MasterSyncService._();
  static final MasterSyncService instance = MasterSyncService._();

  bool _syncing = false;
  int _syncedProductsCount = 0;
  Completer<void>? _activeCompleter;

  bool get isSyncing => _syncing;
  int get syncedProductsCount => _syncedProductsCount;

  /// The server processes categories before products in the same request.
  Future<bool> pushPendingMasterData(String token) async {
    final db = MasterSqliteDb.instance;
    final company = db.catalogCompany;
    if (token.isEmpty || !db.isOpen) return false;
    try {
      final records = await db.getPendingMasterData(forUpload: true);
      if (records.values.every((rows) => rows.isEmpty)) return true;
      final response = await PosApiService.instance.pushMasterData(
        token,
        records,
      );
      final data = response.data;
      if (!response.success || data is! Map || data['pushed'] is! Map) {
        return false;
      }
      if (!db.isOpenForCompany(company)) return false;
      await db.markMasterDataSynced(records, data['pushed'] as Map);
      return await db.pendingCatalogCount() == 0;
    } catch (err) {
      debugPrint('[MasterSync] pushPendingMasterData error: $err');
      return false;
    }
  }

  /// Refresh locations and resume the company catalog change feed.
  /// Products keep cloud category / subcategory / supplier assignment, stock
  /// and UOM fields so New Sale can filter and sell correctly.
  Future<Map<String, int>> refreshCatalog(
    String token, {
    String? locationId,
  }) async {
    if (token.isEmpty) return const {};
    if (!MasterSqliteDb.instance.isOpen) return const {};

    final inFlight = _activeCompleter;
    if (inFlight != null && !inFlight.isCompleted) {
      try {
        await inFlight.future;
      } catch (_) {
        /* continue */
      }
      return MasterSqliteDb.instance.getCatalogCounts();
    }

    _syncing = true;
    _syncedProductsCount = 0;
    _activeCompleter = Completer<void>();
    notifyListeners();

    try {
      try {
        final locRes = await PosApiService.instance.listLocations(token);
        if (locRes.success && locRes.data is List) {
          final rows = (locRes.data as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          if (rows.isNotEmpty) {
            await LocalDb.instance.saveLocations(rows);
          }
        }
      } catch (err) {
        debugPrint('[MasterSync] locations refresh failed: $err');
      }

      await _pullProductsFromCloud(token);
      return MasterSqliteDb.instance.getCatalogCounts();
    } catch (err) {
      debugPrint('[MasterSync] refreshCatalog failed: $err');
      rethrow;
    } finally {
      _syncing = false;
      final done = _activeCompleter;
      _activeCompleter = null;
      if (done != null && !done.isCompleted) {
        done.complete();
      }
      notifyListeners();
    }
  }

  final received = <String, int>{};

  Future<void> _pullProductsFromCloud(String token) async {
    const key = 'catalog_versions_product_units_v2';
    final db = MasterSqliteDb.instance;
    final company = db.catalogCompany;
    final api = PosApiService.instance;
    void checkScope() {
      if (!db.isOpenForCompany(company)) throw StateError('Company changed');
    }

    received.clear();
    final cursor = await db.getSyncMeta(key);
    checkScope();
    final res = await api.checkCatalog(token, {'cursor': cursor});
    checkScope();
    final data = res.data;
    if (!res.success || data is! Map || data['nextCursor'] is! String) {
      throw StateError(res.message);
    }
    for (final table in const [
      'categories',
      'subcategories',
      'products',
      'customers',
      'suppliers',
    ]) {
      // Older caches can have the current timestamp but only a fallback unit.
      final reloadUnits = table == 'products' && cursor == null;
      final versions = data['changes'][table] as List;
      if (versions.isEmpty) continue;
      final suppliers = <String, Map<String, dynamic>>{};
      final missing = <String, String>{};
      if (table == 'suppliers') {
        for (final row in await LocalDb.instance.getSuppliersCache()) {
          suppliers['${row['id'] ?? row['_id']}'] = row;
        }
        for (final v in versions) {
          final local = suppliers[v[0]];
          final stamp = DateTime.tryParse('${local?['updatedAt']}');
          if (stamp?.millisecondsSinceEpoch != v[1]) missing[v[0]] = v[0];
        }
      } else {
        missing.addAll(
          await db.catalogChanges(table, versions, reloadUnits: reloadUnits),
        );
      }
      final ids = missing.keys.toList();
      for (var start = 0; start < ids.length; start += 200) {
        final batch = ids.skip(start).take(200).toList();
        final result = await api.checkCatalog(token, {
          'table': table,
          'ids': batch,
        });
        checkScope();
        if (!result.success || result.data is! List) {
          throw StateError(result.message);
        }
        final cloud = {for (final r in result.data as List) r['id']: r};
        if (!batch.every(cloud.containsKey)) {
          throw StateError('Incomplete catalog page');
        }
        // A local edit may have been queued during the network request.
        if (table != 'suppliers') {
          final active = await db.catalogChanges(
            table,
            versions.where((v) => cloud.containsKey(v[0])).toList(),
            reloadUnits: reloadUnits,
          );
          batch.removeWhere((id) => !active.containsKey(id));
        }
        checkScope();
        final rows = [
          for (final id in batch)
            <String, dynamic>{
              ...Map<String, dynamic>.from(cloud[id] as Map),
              'id': missing[id],
              'syncStatus': 'SYNCED',
            },
        ];
        if (table == 'categories') {
          await db.upsertCategories(rows);
        } else if (table == 'subcategories') {
          await db.upsertSubcategories(rows);
        } else if (table == 'products') {
          final products = rows.map((r) => mapLiveProduct(r)!).toList();
          if (reloadUnits) {
            final changed = await db.catalogChanges(
              table,
              versions.where((v) => cloud.containsKey(v[0])).toList(),
            );
            checkScope();
            final changedIds = changed.values.toSet();
            await db.reloadProductUnits(
              products.where((p) => !changedIds.contains(p['id'])).toList(),
            );
            checkScope();
            products.removeWhere((p) => !changedIds.contains(p['id']));
          }
          await db.upsertProducts(products);
          _syncedProductsCount += rows.length;
          notifyListeners();
        } else if (table == 'customers') {
          await db.deleteCustomersByIds([
            for (final r in rows)
              if (r['isDeleted'] == true) r['id'] as String,
          ]);
          await db.upsertCustomers(
            rows.where((r) => r['isDeleted'] != true).toList(),
          );
        } else {
          for (final r in rows) {
            suppliers[r['id'] as String] = r;
          }
        }
        received[table] = (received[table] ?? 0) + rows.length;
      }
      checkScope();
      if (ids.isNotEmpty && table == 'suppliers') {
        await LocalDb.instance.saveSuppliersCache(suppliers.values.toList());
      }
      if (ids.isNotEmpty && table == 'customers') {
        await LocalDb.instance.saveCustomersCache(
          await db.getCustomers(limit: null),
        );
      }
      if (ids.isNotEmpty && table == 'products') {
        await LocalDb.instance.saveProductsCache(
          await db.getProducts(limit: -1),
        );
      }
    }
    checkScope();
    await db.setSyncMeta(key, data['nextCursor'] as String);
  }
}

String _idOf(dynamic value) {
  if (value == null) return '';
  if (value is Map) {
    return (value['id'] ?? value['_id'] ?? '').toString().trim();
  }
  final raw = value.toString().trim();
  if (raw.isEmpty || raw.toLowerCase() == 'null') return '';
  return raw;
}

String _nameOf(dynamic value) {
  if (value is Map) {
    return (value['name'] ?? '').toString().trim();
  }
  return '';
}

/// Map a warehouse product onto the local POS catalog shape.
Map<String, dynamic>? mapLiveProduct(
  Map<String, dynamic> p, {
  Map<String, String> parentById = const {},
}) {
  final id = _idOf(p['id'] ?? p['_id']);
  if (id.isEmpty) return null;

  var categoryId = _idOf(p['categoryId']);
  if (categoryId.isEmpty) categoryId = _idOf(p['category']);
  var subcategoryId = _idOf(p['subcategoryId']);
  if (subcategoryId.isEmpty) subcategoryId = _idOf(p['subCategoryId']);
  if (subcategoryId.isEmpty) subcategoryId = _idOf(p['subCategory']);

  if (subcategoryId.isEmpty && categoryId.isNotEmpty) {
    final parent = parentById[categoryId] ?? '';
    if (parent.isNotEmpty) {
      subcategoryId = categoryId;
      categoryId = parent;
    }
  } else if (categoryId.isEmpty && subcategoryId.isNotEmpty) {
    categoryId = parentById[subcategoryId] ?? '';
  }

  final categoryName = (p['categoryName'] ?? _nameOf(p['category'])).toString();
  final subCategoryName = (p['subCategoryName'] ?? p['subcategoryName'] ?? '')
      .toString();

  var supplierId = _idOf(p['supplierId']);
  if (supplierId.isEmpty) supplierId = _idOf(p['supplier']);
  final supplierName = (p['supplierName'] ?? _nameOf(p['supplier'])).toString();

  final stock =
      p['availableStock'] ??
      p['currentStock'] ??
      p['companyStock'] ??
      p['locationStock'] ??
      p['stockQuantity'] ??
      0;
  final stockNum = double.tryParse('$stock') ?? 0;
  final units = configuredProductUnits(p);
  final base = units.where((u) => u['isBase'] == true).firstOrNull;
  final sale = units
      .where((u) => u['isDefaultSale'] == true && u['allowSale'] != false)
      .firstOrNull;
  String firstName(List<dynamic> candidates) => candidates
      .whereType<String>()
      .map((v) => v.trim())
      .firstWhere((v) => v.isNotEmpty, orElse: () => 'Pcs');
  final stockUnit = firstName([
    base?['unitName'],
    p['stockUnitName'],
    p['stockUnit'],
    p['unit'],
  ]);
  final salesUnit = firstName([
    sale?['unitName'],
    p['salesUnitName'],
    p['salesUnit'],
    p['unitName'],
    stockUnit,
  ]);
  final saleFactor =
      sale?['conversionFactor'] ??
      p['salesConversionFactor'] ??
      p['conversionFactor'] ??
      1;
  final image =
      (p['mainImage'] ??
              p['image'] ??
              (p['images'] is List && (p['images'] as List).isNotEmpty
                  ? (p['images'] as List).first
                  : '') ??
              '')
          .toString();

  return {
    ...p,
    'id': id,
    'name': (p['name'] ?? '').toString(),
    'sku': (p['sku'] ?? '').toString(),
    'barcode': (p['barcodeNumber'] ?? p['barcode'] ?? '').toString(),
    'qrCode': (p['qrCode'] ?? p['qr_code'] ?? '').toString(),
    'barcodeNumber': (p['barcodeNumber'] ?? p['barcode'] ?? '').toString(),
    'categoryId': categoryId,
    'categoryName': categoryName,
    'subcategoryId': subcategoryId,
    'subCategoryId': subcategoryId,
    'subCategoryName': subCategoryName,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'sellingPrice': p['sellingPrice'] ?? p['price'] ?? 0,
    'price': p['sellingPrice'] ?? p['price'] ?? 0,
    'costPrice': p['costPrice'] ?? p['cost'] ?? p['cost_price'] ?? 0,
    'currentStock': stockNum,
    'availableStock': p['availableStock'] ?? stockNum,
    'companyStock': p['companyStock'] ?? p['currentStock'] ?? stockNum,
    'stockQuantity': stockNum,
    'stockUnitName': stockUnit,
    'stockUnit': stockUnit,
    'purchaseUnitName':
        (p['purchaseUnitName'] ?? p['purchaseUnit'] ?? stockUnit).toString(),
    'salesUnitName': salesUnit,
    'salesUnit': salesUnit,
    'purchaseConversionFactor': p['purchaseConversionFactor'] ?? 1,
    'salesConversionFactor': saleFactor,
    'conversionFactor': saleFactor,
    'allowFractionalQty': p['allowFractionalQty'] == true,
    'trackInventory': p['trackInventory'] != false,
    'showInPos': p['showInPos'] != false,
    'itemType': (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase(),
    'isActive': p['isActive'] != false,
    'isDeleted': p['isDeleted'] == true,
    'syncId': (p['syncId'] ?? id).toString(),
    'syncStatus': 'SYNCED',
    if (image.trim().isNotEmpty) 'mainImage': image,
    if (image.trim().isNotEmpty) 'image': image,
    if (p['units'] is List) 'units': p['units'],
    if (p['productUnits'] is List) 'productUnits': p['productUnits'],
  };
}
