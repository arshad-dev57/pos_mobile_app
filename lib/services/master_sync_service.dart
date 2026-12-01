import 'package:flutter/foundation.dart';
import '../core/database/master_sqlite_db.dart';
import 'pos_api_service.dart';

/// Background catalog sync service mirroring `accounting-desktop/src/master-sync.cjs`.
class MasterSyncService {
  MasterSyncService._();
  static final MasterSyncService instance = MasterSyncService._();

  bool _syncing = false;

  Future<void> refreshCatalog(String token, {String since = ''}) async {
    if (_syncing || token.isEmpty) return;
    if (!MasterSqliteDb.instance.isOpen) return;

    _syncing = true;
    try {
      final res = await PosApiService.instance.getCatalogSnapshot(
        token,
        since: since,
      );
      if (!res.success || res.data is! Map) {
        return;
      }
      final payload = Map<String, dynamic>.from(res.data as Map);

      final categories = _asMapList(payload['categories']);
      final products = _asMapList(payload['products']);
      final customers = _asMapList(payload['customers']);

      await MasterSqliteDb.instance.upsertCategories(categories);
      await MasterSqliteDb.instance.upsertProducts(products);
      await MasterSqliteDb.instance.upsertCustomers(customers);
      await MasterSqliteDb.instance.setSyncMeta(
        'last_catalog_sync',
        DateTime.now().toIso8601String(),
      );
      debugPrint(
        '[MasterSync] synced ${categories.length} categories, ${products.length} products, ${customers.length} customers',
      );
    } catch (err) {
      debugPrint('[MasterSync] refreshCatalog failed: $err');
    } finally {
      _syncing = false;
    }
  }

  List<Map<String, dynamic>> _asMapList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }
}
