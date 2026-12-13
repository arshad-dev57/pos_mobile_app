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

  /// Catalog refresh for mobile: locations only — **no** product/category pull.
  /// Inventory stays on-device via Settings → Load MJ BBQ menu.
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

      debugPrint(
        '[MasterSync] skip cloud catalog pull — inventory is local-only',
      );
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

}
