import 'dart:async';

import 'package:flutter/foundation.dart';
import '../core/database/local_db.dart';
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

  /// Pushes local `PENDING` / `FAILED` / `LOCAL` categories, subcategories,
  /// and products to the cloud via `/api/pos/sync/master-data/push`.
  /// Categories first, then products (two passes) so sales can resolve SKUs.
  Future<bool> pushPendingMasterData(String token) async {
    if (token.isEmpty || !MasterSqliteDb.instance.isOpen) return false;
    try {
      Future<bool> pushOnce() async {
        final pending = await MasterSqliteDb.instance.getPendingMasterData();
        final cats = pending['categories'] ?? const [];
        final subs = pending['subcategories'] ?? const [];
        final prods = pending['products'] ?? const [];
        if (cats.isEmpty && subs.isEmpty && prods.isEmpty) {
          return true;
        }

        debugPrint(
          '[MasterSync] pushing master pending: '
          'cats=${cats.length} subs=${subs.length} products=${prods.length}',
        );

        // Prefer categories/subs first so product categoryId resolves on server.
        if (cats.isNotEmpty || subs.isNotEmpty) {
          final catRes = await PosApiService.instance.pushMasterData(token, {
            'categories': cats,
            'subcategories': subs,
            'products': const [],
          });
          if (!catRes.success) {
            debugPrint(
              '[MasterSync] category push failed: ${catRes.message}',
            );
            return false;
          }
          final failedCatIds = <String>[];
          if (catRes.data is Map) {
            final pushed = (catRes.data as Map)['pushed'];
            if (pushed is Map && pushed['failed'] is List) {
              for (final item in pushed['failed'] as List) {
                if (item is Map) {
                  final fid = (item['syncId'] ?? item['id'] ?? '').toString();
                  if (fid.isNotEmpty) failedCatIds.add(fid);
                }
              }
            }
          }
          // Mark only categories/subs — products go in the next request.
          await MasterSqliteDb.instance.markMasterDataSynced(
            failedIds: failedCatIds,
            tables: const ['categories', 'subcategories'],
          );
        }

        if (prods.isEmpty) return true;

        final prodRes = await PosApiService.instance.pushMasterData(token, {
          'categories': const [],
          'subcategories': const [],
          'products': prods,
        });
        if (!prodRes.success) {
          debugPrint(
            '[MasterSync] product push failed: ${prodRes.message}',
          );
          return false;
        }

        final failedIds = <String>[];
        if (prodRes.data is Map) {
          final pushed = (prodRes.data as Map)['pushed'];
          if (pushed is Map && pushed['failed'] is List) {
            for (final item in pushed['failed'] as List) {
              if (item is Map) {
                final fid = (item['syncId'] ?? item['id'] ?? '').toString();
                if (fid.isNotEmpty) failedIds.add(fid);
                final reason =
                    (item['reason'] ?? item['message'] ?? '').toString();
                if (reason.isNotEmpty) {
                  debugPrint(
                    '[MasterSync] product push fail '
                    '${item['syncId'] ?? item['id']}: $reason',
                  );
                }
              }
            }
          }
        }

        await MasterSqliteDb.instance.markMasterDataSynced(
          failedIds: failedIds,
          tables: const ['products'],
        );
        debugPrint(
          '[MasterSync] pushed ${cats.length} categories, '
          '${subs.length} subcategories, ${prods.length} products '
          '(failed: ${failedIds.length})',
        );
        return failedIds.isEmpty;
      }

      final ok = await pushOnce();
      // Second pass picks up anything still LOCAL/PENDING after category create.
      if (!ok) {
        await pushOnce();
      }
      final left = await MasterSqliteDb.instance.getPendingMasterData();
      final remaining = (left['categories']?.length ?? 0) +
          (left['subcategories']?.length ?? 0) +
          (left['products']?.length ?? 0);
      return remaining == 0;
    } catch (err) {
      debugPrint('[MasterSync] pushPendingMasterData error: $err');
      return false;
    }
  }

  /// Catalog refresh for Get from Cloud: locations + full product catalog.
  /// Products keep cloud category / subcategory / supplier assignment, stock
  /// and UOM fields so New Sale can filter and sell correctly.
  Future<Map<String, int>> refreshCatalog(
    String token, {
    String since = '',
    bool forceFull = false,
    String? locationId,
  }) async {
    if (token.isEmpty) return const {};
    if (!MasterSqliteDb.instance.isOpen) return const {};

    final inFlight = _activeCompleter;
    if (inFlight != null && !inFlight.isCompleted) {
      try {
        await inFlight.future;
      } catch (_) {/* continue */}
      if (!forceFull) {
        return MasterSqliteDb.instance.getCatalogCounts();
      }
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
      return const {};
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

  Future<void> _pullProductsFromCloud(String token) async {
    Map<String, Map<String, String>>? overlay;
    try {
      overlay = await MasterSqliteDb.instance.snapshotLocalPosOverlays();
    } catch (err) {
      debugPrint('[MasterSync] overlay snapshot failed: $err');
    }

    // Company-scoped catalog — same as desktop POS. Location overlays can
    // report 0 while company stock still has qty.
    final res = await PosApiService.instance.fetchAllProducts(token);
    if (!res.success) {
      debugPrint('[MasterSync] products fetch failed: ${res.message}');
      return;
    }
    final rows = res.data ?? const <Map<String, dynamic>>[];
    if (rows.isEmpty) {
      debugPrint('[MasterSync] products fetch returned 0 rows');
      return;
    }

    final cats = await MasterSqliteDb.instance.getCategories();
    final parentById = <String, String>{};
    for (final c in cats) {
      final id = (c['id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final parent = (c['parentId'] ?? c['parent_id'] ?? c['categoryId'] ?? '')
          .toString()
          .trim();
      parentById[id] = (parent.isEmpty || parent.toLowerCase() == 'null')
          ? ''
          : parent;
    }

    final pending = await MasterSqliteDb.instance.getPendingMasterData();
    final lockedIds = <String>{
      for (final row in pending['products'] ?? const [])
        if ((row['syncStatus'] ?? row['sync_status'] ?? '')
                .toString()
                .toUpperCase() !=
            'LOCAL')
          (row['id'] ?? '').toString().trim(),
    }..removeWhere((id) => id.isEmpty);

    final mapped = <Map<String, dynamic>>[];
    for (final row in rows) {
      final item = mapLiveProduct(row, parentById: parentById);
      if (item == null) continue;
      final id = item['id'].toString();
      if (lockedIds.contains(id)) continue;
      mapped.add(item);
    }

    const chunk = 200;
    for (var i = 0; i < mapped.length; i += chunk) {
      final end = (i + chunk < mapped.length) ? i + chunk : mapped.length;
      await MasterSqliteDb.instance.upsertProducts(mapped.sublist(i, end));
      _syncedProductsCount = end;
      notifyListeners();
    }

    if (overlay != null) {
      try {
        await MasterSqliteDb.instance.restoreLocalPosOverlays(overlay);
      } catch (err) {
        debugPrint('[MasterSync] overlay restore failed: $err');
      }
    }

    try {
      final stored = await MasterSqliteDb.instance.getProducts(limit: 5000);
      if (stored.isNotEmpty) {
        await LocalDb.instance.saveProductsCache(stored);
      }
    } catch (err) {
      debugPrint('[MasterSync] products cache save failed: $err');
    }

    debugPrint(
      '[MasterSync] products pulled cloud=${rows.length} stored=${mapped.length}',
    );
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
  final subCategoryName =
      (p['subCategoryName'] ?? p['subcategoryName'] ?? '').toString();

  var supplierId = _idOf(p['supplierId']);
  if (supplierId.isEmpty) supplierId = _idOf(p['supplier']);
  final supplierName = (p['supplierName'] ?? _nameOf(p['supplier'])).toString();

  final stock = p['availableStock'] ??
      p['currentStock'] ??
      p['companyStock'] ??
      p['locationStock'] ??
      p['stockQuantity'] ??
      0;
  final stockNum = double.tryParse('$stock') ?? 0;
  final stockUnit =
      (p['stockUnitName'] ?? p['stockUnit'] ?? p['unit'] ?? 'Pcs').toString();
  final salesUnit = (p['salesUnitName'] ??
          p['salesUnit'] ??
          p['unitName'] ??
          stockUnit)
      .toString();
  final image = (p['mainImage'] ??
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
    'stockUnitName': stockUnit.isEmpty ? 'Pcs' : stockUnit,
    'stockUnit': stockUnit.isEmpty ? 'Pcs' : stockUnit,
    'purchaseUnitName':
        (p['purchaseUnitName'] ?? p['purchaseUnit'] ?? stockUnit).toString(),
    'salesUnitName': salesUnit.isEmpty ? stockUnit : salesUnit,
    'salesUnit': salesUnit.isEmpty ? stockUnit : salesUnit,
    'purchaseConversionFactor': p['purchaseConversionFactor'] ?? 1,
    'salesConversionFactor': p['salesConversionFactor'] ?? 1,
    'conversionFactor': p['salesConversionFactor'] ?? p['conversionFactor'] ?? 1,
    'allowFractionalQty': p['allowFractionalQty'] == true,
    'trackInventory': p['trackInventory'] != false,
    'showInPos': p['showInPos'] != false,
    'itemType': (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase(),
    'isActive': p['isActive'] != false,
    'isDeleted': p['isDeleted'] == true || p['isActive'] == false,
    'syncId': (p['syncId'] ?? id).toString(),
    'syncStatus': 'SYNCED',
    if (image.trim().isNotEmpty) 'mainImage': image,
    if (image.trim().isNotEmpty) 'image': image,
    if (p['units'] is List) 'units': p['units'],
    if (p['productUnits'] is List) 'productUnits': p['productUnits'],
  };
}
