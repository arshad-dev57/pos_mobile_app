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

  /// Pushes any local `PENDING` / `FAILED` categories, subcategories, and
  /// products to the cloud via `/api/pos/sync/master-data/push`.
  Future<bool> pushPendingMasterData(String token) async {
    if (token.isEmpty || !MasterSqliteDb.instance.isOpen) return false;
    try {
      final pending = await MasterSqliteDb.instance.getPendingMasterData();
      final cats = pending['categories'] ?? const [];
      final subs = pending['subcategories'] ?? const [];
      final prods = pending['products'] ?? const [];
      if (cats.isEmpty && subs.isEmpty && prods.isEmpty) {
        return true;
      }

      final res = await PosApiService.instance.pushMasterData(token, {
        'categories': cats,
        'subcategories': subs,
        'products': prods,
      });
      if (!res.success) {
        debugPrint('[MasterSync] pushPendingMasterData failed: ${res.message}');
        return false;
      }

      final failedIds = <String>[];
      if (res.data is Map) {
        final data = res.data as Map;
        final pushed = data['pushed'];
        if (pushed is Map && pushed['failed'] is List) {
          for (final item in pushed['failed'] as List) {
            if (item is Map) {
              final fid = (item['syncId'] ?? item['id'] ?? '').toString();
              if (fid.isNotEmpty) failedIds.add(fid);
            }
          }
        }
      }

      await MasterSqliteDb.instance.markMasterDataSynced(failedIds: failedIds);
      debugPrint(
        '[MasterSync] pushed ${cats.length} categories, ${subs.length} subcategories, ${prods.length} products (failed: ${failedIds.length})',
      );
      return failedIds.isEmpty;
    } catch (err) {
      debugPrint('[MasterSync] pushPendingMasterData error: $err');
      return false;
    }
  }

  /// Pulls catalog via master-data cursor, then merges **live warehouse
  /// products** (desktop `seedFromLiveApis`) so stock matches the cloud /
  /// active terminal location — cursor sync alone often skips stock-only updates.
  ///
  /// Syncs are serialized: if one is already running, callers wait for it.
  /// A [forceFull] request always runs after the in-flight sync finishes
  /// (so Settings → Get from Cloud never silently no-ops).
  Future<Map<String, int>> refreshCatalog(
    String token, {
    String since = '',
    bool forceFull = false,
    String? locationId,
  }) async {
    if (token.isEmpty) return const {};
    if (!MasterSqliteDb.instance.isOpen) return const {};

    // Wait out any in-flight sync so Get-from-cloud is never a silent no-op.
    final inFlight = _activeCompleter;
    if (inFlight != null && !inFlight.isCompleted) {
      debugPrint('[MasterSync] waiting for in-flight catalog sync…');
      try {
        await inFlight.future;
      } catch (_) {/* continue */}
      // Non-force callers can reuse what just finished.
      if (!forceFull) {
        return MasterSqliteDb.instance.getCatalogCounts();
      }
    }

    _syncing = true;
    _syncedProductsCount = 0;
    _activeCompleter = Completer<void>();
    notifyListeners();

    try {
      // Keep company locations fresh so location resolution stays valid.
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

      // Preserve POS-local category/product images across pull + live seed.
      final localOverlay =
          await MasterSqliteDb.instance.snapshotLocalPosOverlays();

      // Push local unsynced catalog changes before pulling from cloud.
      await pushPendingMasterData(token);

      final counts = await MasterSqliteDb.instance.getCatalogCounts();
      var cursor = (forceFull || (counts['products'] ?? 0) == 0)
          ? ''
          : (await MasterSqliteDb.instance.getSyncMeta('master_cursor') ?? '');

      if (forceFull) {
        await MasterSqliteDb.instance.setSyncMeta('master_cursor', '');
        cursor = '';
      }

      var hasMore = true;
      var pages = 0;
      var retriedInvalidCursor = false;

      while (hasMore && pages < 500) {
        final res = await PosApiService.instance.pullMasterData(
          token,
          cursor: cursor.isEmpty ? null : cursor,
          limit: 500,
        );

        if (!res.success) {
          if (res.code == 'CURSOR_INVALID' &&
              cursor.isNotEmpty &&
              !retriedInvalidCursor) {
            retriedInvalidCursor = true;
            cursor = '';
            await MasterSqliteDb.instance.setSyncMeta('master_cursor', '');
            continue;
          }
          debugPrint('[MasterSync] pullMasterData failed: ${res.message}');
          break;
        }

        if (res.data is! Map) break;
        final payload = Map<String, dynamic>.from(res.data as Map);

        // Do not seed category/subcategory images from cloud — POS-local only.
        final categories = _asMapList(payload['categories'])
            .map(_stripCategoryImages)
            .toList();
        final subcategories = _asMapList(payload['subcategories'])
            .map(_stripCategoryImages)
            .toList();
        // Lean master-data rows omit / zero stock — strip stock fields so
        // upsertProducts keeps local qty until live warehouse seed runs.
        final products = _asMapList(payload['products'])
            .map(_stripLeanProductStock)
            .toList();

        if (categories.isNotEmpty) {
          await MasterSqliteDb.instance.upsertCategories(categories);
        }
        if (subcategories.isNotEmpty) {
          await MasterSqliteDb.instance.upsertSubcategories(subcategories);
        }
        if (products.isNotEmpty) {
          await MasterSqliteDb.instance.upsertProducts(products);
          _syncedProductsCount += products.length;
        }

        final nextCursor = (payload['nextCursor'] ?? '').toString();
        if (nextCursor.isNotEmpty) {
          cursor = nextCursor;
          await MasterSqliteDb.instance.setSyncMeta('master_cursor', nextCursor);
        }

        hasMore = payload['hasMore'] == true && nextCursor.isNotEmpty;
        pages += 1;
        // Do NOT notifyListeners per page — Sell/Products were reloading mid-sync
        // after lean pull (stock stripped) and showing everything as out of stock
        // before live warehouse seed finished.
      }

      // Live warehouse merge — same as desktop seedFromLiveApis.
      // Resolves location from arg → active shift so POS stock = sellable qty.
      final loc = await _resolveLocationId(locationId);
      debugPrint(
        '[MasterSync] starting live product seed loc=${loc.isEmpty ? 'company' : loc}',
      );
      final liveCount = await _seedLiveProducts(token, loc);

      // Re-apply any local-only images the cloud upsert may have blanked.
      try {
        await MasterSqliteDb.instance.restoreLocalPosOverlays(localOverlay);
        await MasterSqliteDb.instance.repairStockFromCompanyField();
        await MasterSqliteDb.instance.setSyncMeta('stock_company_repair_v1', '1');
        // Keep JSON product cache in sync with restored local images/stock.
        final products =
            await MasterSqliteDb.instance.getProducts(limit: 5000);
        if (products.isNotEmpty) {
          await LocalDb.instance.saveProductsCache(products);
        }
      } catch (err) {
        debugPrint('[MasterSync] overlay restore failed: $err');
      }

      await MasterSqliteDb.instance.setSyncMeta(
        'last_catalog_sync',
        DateTime.now().toIso8601String(),
      );

      // Refresh customers & suppliers in local cache/SQLite.
      try {
        final custRes = await PosApiService.instance.fetchAllCustomers(token);
        if (custRes.success && custRes.data != null && custRes.data!.isNotEmpty) {
          await MasterSqliteDb.instance.upsertCustomers(custRes.data!);
          await LocalDb.instance.saveCustomersCache(custRes.data!);
        }
      } catch (err) {
        debugPrint('[MasterSync] customer refresh failed: $err');
      }

      try {
        final suppRes = await PosApiService.instance.fetchAllSuppliers(token);
        if (suppRes.success && suppRes.data != null && suppRes.data!.isNotEmpty) {
          await LocalDb.instance.saveSuppliersCache(suppRes.data!);
        }
      } catch (err) {
        debugPrint('[MasterSync] supplier refresh failed: $err');
      }

      final finalCounts = await MasterSqliteDb.instance.getCatalogCounts();
      debugPrint(
        '[MasterSync] synced $pages pages + liveProducts=$liveCount loc=${loc.isEmpty ? 'company' : loc} -> SQLite totals: ${finalCounts['categories']} categories, ${finalCounts['products']} products, ${finalCounts['customers']} customers',
      );
      return finalCounts;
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

  Future<Set<String>> _validLocationIds() async {
    final out = <String>{};
    try {
      final locs = await LocalDb.instance.getLocations();
      for (final loc in locs) {
        final id = (loc['id'] ?? loc['_id'] ?? '').toString().trim();
        if (id.isNotEmpty && id != 'all') out.add(id);
      }
    } catch (_) {/* ignore */}
    return out;
  }

  Future<String> _resolveLocationId(String? locationId) async {
    final valid = await _validLocationIds();

    String pickIfValid(String id) {
      final t = id.trim();
      if (t.isEmpty) return '';
      // Unknown / stale location (e.g. from another company shift) → company-wide.
      if (valid.isNotEmpty && !valid.contains(t)) {
        debugPrint(
          '[MasterSync] location $t not in this company — using company-wide seed',
        );
        return '';
      }
      return t;
    }

    final explicit = pickIfValid(locationId ?? '');
    if (explicit.isNotEmpty) return explicit;

    try {
      final shift = await LocalDb.instance.getActiveShift();
      final fromShift = pickIfValid((shift?['locationId'] ?? '').toString());
      if (fromShift.isNotEmpty) return fromShift;
      final terminal = shift?['terminal'];
      if (terminal is Map) {
        final fromTerm =
            pickIfValid((terminal['locationId'] ?? '').toString());
        if (fromTerm.isNotEmpty) return fromTerm;
      }
    } catch (_) {
      /* ignore */
    }

    // Prefer first valid company location when shift has none.
    if (valid.isNotEmpty) return valid.first;
    return '';
  }

  /// Pulls live `/api/warehouse/products` and upserts into SQLite.
  /// Still requests location overlay when available (for `locationStock`), but
  /// [MasterSqliteDb.parseStockOf] falls back to `companyStock` when location
  /// qty is 0 — same effective stock as desktop company-scoped catalog.
  Future<int> _seedLiveProducts(String token, String locationId) async {
    try {
      var usedLoc = locationId;
      var res = await PosApiService.instance.fetchAllProducts(
        token,
        locationId: usedLoc.isEmpty ? null : usedLoc,
      );

      // Stale / wrong location → retry company-wide so Get from Cloud still works.
      final msg = (res.message).toLowerCase();
      final locationBad = !res.success &&
          usedLoc.isNotEmpty &&
          (msg.contains('location') ||
              msg.contains('not found') ||
              msg.contains('access'));
      final emptyOk = res.success && (res.data == null || res.data!.isEmpty);
      if ((locationBad || emptyOk) && usedLoc.isNotEmpty) {
        debugPrint(
          '[MasterSync] live seed loc=$usedLoc failed (${res.message}) — retry company-wide',
        );
        usedLoc = '';
        res = await PosApiService.instance.fetchAllProducts(token);
      }

      if (!res.success || res.data == null || res.data!.isEmpty) {
        debugPrint(
          '[MasterSync] live product seed skipped: ${res.message}',
        );
        return 0;
      }
      final mapped = res.data!
          .map(_normalizeLiveProduct)
          .whereType<Map<String, dynamic>>()
          .toList();
      if (mapped.isEmpty) return 0;
      await MasterSqliteDb.instance.upsertProducts(mapped);
      _syncedProductsCount = mapped.length;
      await LocalDb.instance.saveProductsCache(mapped);
      debugPrint(
        '[MasterSync] live seed upserted ${mapped.length} products'
        '${usedLoc.isEmpty ? ' (company-wide)' : ' (location $usedLoc)'}',
      );
      return mapped.length;
    } catch (err) {
      debugPrint('[MasterSync] live product seed failed: $err');
      // Last chance: company-wide if a location was requested.
      if (locationId.isNotEmpty) {
        try {
          final retry = await PosApiService.instance.fetchAllProducts(token);
          if (retry.success &&
              retry.data != null &&
              retry.data!.isNotEmpty) {
            final mapped = retry.data!
                .map(_normalizeLiveProduct)
                .whereType<Map<String, dynamic>>()
                .toList();
            if (mapped.isNotEmpty) {
              await MasterSqliteDb.instance.upsertProducts(mapped);
              _syncedProductsCount = mapped.length;
              await LocalDb.instance.saveProductsCache(mapped);
              debugPrint(
                '[MasterSync] live seed upserted ${mapped.length} products (company-wide fallback)',
              );
              return mapped.length;
            }
          }
        } catch (_) {/* fall through */}
      }
      return 0;
    }
  }

  Map<String, dynamic>? _normalizeLiveProduct(Map<String, dynamic> p) {
    final id = (p['id'] ?? p['_id'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    // Prefer location overlay qty when present (multi-warehouse).
    final stock = MasterSqliteDb.parseStockOf(p);
    return {
      ...p,
      'id': id,
      'currentStock': stock,
      'availableStock': stock,
      'stockQuantity': stock,
      'quantity': stock,
      'locationStock': p['locationStock'] ?? stock,
      'sellingPrice':
          p['sellingPrice'] ?? p['price'] ?? 0,
      'price': p['sellingPrice'] ?? p['price'] ?? 0,
      'syncStatus': 'SYNCED',
    };
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// Category/subcategory images stay on this POS — never overwrite from cloud.
  Map<String, dynamic> _stripCategoryImages(Map<String, dynamic> row) {
    return Map<String, dynamic>.from(row)
      ..remove('image')
      ..remove('mainImage')
      ..remove('imageUrl')
      ..remove('images');
  }

  /// Cursor/master pull must not zero POS stock — live warehouse seed owns qty.
  Map<String, dynamic> _stripLeanProductStock(Map<String, dynamic> row) {
    return Map<String, dynamic>.from(row)
      ..remove('availableStock')
      ..remove('currentStock')
      ..remove('locationStock')
      ..remove('stockQuantity')
      ..remove('stock_quantity')
      ..remove('quantity')
      ..remove('current_stock');
  }
}
