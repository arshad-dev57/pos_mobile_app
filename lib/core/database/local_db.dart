import '../../models/sales_overview.dart';
import 'dart:convert';
import 'dart:io';
import '../../models/pos_deal.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Company-scoped offline JSON cache & queue database.
/// Mirrors `accounting-desktop/src/local-db.cjs`.
class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();

  String _basePath = '';
  String _dbPath = '';
  String _activeCompanyId = '';

  String get activeCompanyId => _activeCompanyId;

  String _sanitizeCompanyId(String companyId) {
    final trimmed = companyId.trim();
    if (trimmed.isEmpty) return 'unknown';
    return trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  String _companyDir(String companyId) =>
      p.join(_basePath, 'companies', _sanitizeCompanyId(companyId));

  Future<void> initialize() async {
    if (_basePath.isNotEmpty) return;
    final docDir = await getApplicationDocumentsDirectory();
    _basePath = p.join(docDir.path, 'bisonstechs_pos');
    _dbPath = _basePath;
    final dir = Directory(_basePath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
  }

  Future<bool> setCompanyScope(String companyId) async {
    await initialize();
    final next = companyId.trim();
    if (next.isEmpty) return false;
    final targetDir = _companyDir(next);
    if (_activeCompanyId == next && _dbPath == targetDir) return true;

    _salesOverview = null;
    _activeCompanyId = next;
    _dbPath = targetDir;
    final dir = Directory(_dbPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    debugPrint('[LocalDb] company scope -> $next');
    return true;
  }

  Future<T> readJson<T>(String filename, T defaultValue) async {
    if (_dbPath.isEmpty) return defaultValue;
    final file = File(p.join(_dbPath, filename));
    try {
      if (!await file.exists()) return defaultValue;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return defaultValue;
      final decoded = jsonDecode(raw);
      if (decoded is T) return decoded;
      return defaultValue;
    } catch (err) {
      debugPrint('[LocalDb] readJson($filename) failed: $err');
      return defaultValue;
    }
  }

  Future<void> writeJson(String filename, dynamic data) async {
    if (_dbPath.isEmpty) return;
    final dir = Directory(_dbPath);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    final file = File(p.join(dir.path, filename));
    try {
      await file.writeAsString(jsonEncode(data));
    } catch (err) {
      debugPrint('[LocalDb] writeJson($filename) failed: $err');
    }
  }

  Future<List<PosDeal>> getDeals() async {
    final rows = await _readMapList('deals.json');
    return rows.map(PosDeal.fromJson).whereType<PosDeal>().toList();
  }

  Future<void> saveDeals(List<PosDeal> deals) async {
    if (_activeCompanyId.isEmpty) throw StateError('No active company');
    final file = File(p.join(_dbPath, 'deals.json'));
    final pending = File(
      '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
    );
    await pending.writeAsString(
      jsonEncode(deals.map((deal) => deal.toJson()).toList()),
      flush: true,
    );
    await pending.rename(file.path);
  }

  Future<List<Map<String, dynamic>>> _readMapList(String filename) async {
    final raw = await readJson<List<dynamic>>(filename, const []);
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<List<Map<String, dynamic>>> getLocations() =>
      _readMapList('cache_locations.json');

  Future<void> saveLocations(List<Map<String, dynamic>> locations) =>
      writeJson('cache_locations.json', locations);

  Future<List<Map<String, dynamic>>> getTerminals() =>
      _readMapList('cache_terminals.json');

  Future<void> saveTerminals(List<Map<String, dynamic>> terminals) =>
      writeJson('cache_terminals.json', terminals);

  Future<Map<String, dynamic>?> getActiveShift() async {
    if (_dbPath.isEmpty) return null;
    final file = File(p.join(_dbPath, 'active_shift.json'));
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty || raw.trim() == 'null') return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveShift(Map<String, dynamic>? shift) =>
      writeJson('active_shift.json', shift);

  Future<Map<String, dynamic>?> getTaxContext() async {
    if (_dbPath.isEmpty) return null;
    final file = File(p.join(_dbPath, 'cache_tax_context.json'));
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty || raw.trim() == 'null') return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveTaxContext(Map<String, dynamic>? taxContext) =>
      writeJson('cache_tax_context.json', taxContext);

  Future<List<Map<String, dynamic>>> getShiftsQueue() =>
      _readMapList('queue_shifts.json');
  Future<void> saveShiftsQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_shifts.json', rows);
  Future<void> addShiftActionToQueue(Map<String, dynamic> action) async {
    final queue = await getShiftsQueue();
    queue.add({
      ...action,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveShiftsQueue(queue);
  }

  // ─── Extended Caches & Queues (mirrors local-db.cjs) ───────────────────────
  Future<List<Map<String, dynamic>>> getProductsCache() =>
      _readMapList('cache_products.json');
  Future<void> saveProductsCache(List<Map<String, dynamic>> rows) =>
      writeJson('cache_products.json', rows);

  Future<List<Map<String, dynamic>>> getCategoriesCache() =>
      _readMapList('cache_categories.json');
  Future<void> saveCategoriesCache(List<Map<String, dynamic>> rows) =>
      writeJson('cache_categories.json', rows);

  Future<List<Map<String, dynamic>>> getCustomersCache() =>
      _readMapList('cache_customers.json');
  Future<void> saveCustomersCache(List<Map<String, dynamic>> rows) =>
      writeJson('cache_customers.json', rows);

  Future<List<Map<String, dynamic>>> getSuppliersCache() =>
      _readMapList('cache_suppliers.json');
  Future<void> saveSuppliersCache(List<Map<String, dynamic>> rows) =>
      writeJson('cache_suppliers.json', rows);

  Future<List<Map<String, dynamic>>> getStockMovements() =>
      _readMapList('cache_stock_movements.json');
  Future<void> saveStockMovements(List<Map<String, dynamic>> rows) =>
      writeJson('cache_stock_movements.json', rows);
  Future<List<Map<String, dynamic>>> getStockQueue() =>
      _readMapList('queue_stock.json');
  Future<void> saveStockQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_stock.json', rows);
  Future<void> addStockActionToQueue(Map<String, dynamic> action) async {
    final queue = await getStockQueue();
    queue.add({
      ...action,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveStockQueue(queue);
  }

  Future<List<Map<String, dynamic>>> getSupplierQueue() =>
      _readMapList('queue_suppliers.json');
  Future<void> saveSupplierQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_suppliers.json', rows);
  Future<void> addSupplierActionToQueue(Map<String, dynamic> action) async {
    final queue = await getSupplierQueue();
    queue.add({
      ...action,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveSupplierQueue(queue);
  }

  Future<List<Map<String, dynamic>>> getCustomerQueue() =>
      _readMapList('queue_customers.json');
  Future<void> saveCustomerQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_customers.json', rows);
  Future<void> addCustomerActionToQueue(Map<String, dynamic> action) async {
    final queue = await getCustomerQueue();
    queue.add({
      ...action,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveCustomerQueue(queue);
  }

  // Company-scoped dashboard snapshot. No invoice data goes into the sync queue.
  SalesOverview? _salesOverview;
  SalesOverview? get currentSalesOverview => _salesOverview;

  Future<SalesOverview?> getSalesOverview() async {
    if (_salesOverview != null) return _salesOverview;
    final company = activeCompanyId;
    final data = await readJson<Map<String, dynamic>>('sales_overview.json', const {});
    if (company != activeCompanyId || data.isEmpty) return null;
    try {
      return _salesOverview ??= SalesOverview.fromJson(data);
    } catch (error) {
      debugPrint('Invalid sales overview: $error');
      return null;
    }
  }

  Future<int?> getSalesTotalPaisa() async =>
      (await getSalesOverview())?.totalPaisa ?? await legacySalesTotalPaisa();

  Future<int?> legacySalesTotalPaisa() =>
      readJson<int?>('sales_total_paisa.json', null);

  Future<void> saveSalesOverview(SalesOverview overview) async {
    if (_dbPath.isEmpty || activeCompanyId.isEmpty) {
      throw StateError('No active company for sales overview');
    }
    _salesOverview = overview;
    final path = p.join(_dbPath, 'sales_overview.json');
    // A failed write must leave the previous offline snapshot readable.
    final temp = File('$path.tmp');
    await temp.writeAsString(jsonEncode(overview.toJson()), flush: true);
    await temp.rename(path);
  }

  Future<List<Map<String, dynamic>>> getSalesQueue() =>
      _readMapList('queue_sales.json');
  Future<void> saveSalesQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_sales.json', rows);

  /// Queues a sale for later sync — mirrors desktop `local-db.addSaleToQueue`.
  Future<Map<String, dynamic>> addSaleToQueue(Map<String, dynamic> sale) async {
    final queue = await getSalesQueue();
    var invoiceNumber = (sale['invoiceNumber'] ?? '').toString().trim();
    if (_isPlaceholderInvoice(invoiceNumber)) {
      invoiceNumber = await allocateInvoiceNumber();
    }
    final existingId = (sale['id'] ?? '').toString().trim();
    final saved = <String, dynamic>{
      ...sale,
      'id': existingId.isNotEmpty
          ? existingId
          : 'local-sale-${DateTime.now().millisecondsSinceEpoch}',
      'createdAt':
          (sale['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
      'invoiceNumber': invoiceNumber,
      'offline': true,
      'queuedAt': DateTime.now().toIso8601String(),
    };
    queue.add(saved);
    await saveSalesQueue(queue);
    return saved;
  }

  Future<void> removeFromSalesQueue(Iterable<String> ids) async {
    final idSet = ids.map((e) => e.toString()).toSet();
    if (idSet.isEmpty) return;
    final queue = await getSalesQueue();
    queue.removeWhere((s) => idSet.contains('${s['id']}'));
    await saveSalesQueue(queue);
  }

  /// After MJ local rows are replaced by cloud UUIDs, rewrite queued sale lines.
  Future<void> remapSalesQueueProductIds(Map<String, String> idMap) async {
    if (idMap.isEmpty) return;
    final queue = await getSalesQueue();
    if (queue.isEmpty) return;
    var changed = false;
    for (final sale in queue) {
      final items = sale['items'];
      if (items is! List) continue;
      for (var i = 0; i < items.length; i++) {
        final raw = items[i];
        if (raw is! Map) continue;
        final item = Map<String, dynamic>.from(raw);
        final pid = (item['productId'] ?? item['id'] ?? '').toString();
        final mapped = idMap[pid];
        if (mapped == null || mapped.isEmpty) continue;
        item['productId'] = mapped;
        if (item.containsKey('id') && '${item['id']}' == pid) {
          item['id'] = mapped;
        }
        items[i] = item;
        changed = true;
      }
    }
    if (changed) {
      await saveSalesQueue(queue);
      debugPrint(
        '[LocalDb] remapped ${idMap.length} product id(s) in sales queue',
      );
    }
  }

  bool _isPlaceholderInvoice(String value) {
    final s = value.trim();
    if (s.isEmpty) return true;
    if (RegExp(r'^POS-L-\d+', caseSensitive: false).hasMatch(s)) return true;
    if (RegExp(r'^POS-R-\d+', caseSensitive: false).hasMatch(s)) return true;
    if (RegExp(r'^local-sale-', caseSensitive: false).hasMatch(s)) return true;
    if (RegExp(r'^POS-\d{8}-\d+$', caseSensitive: false).hasMatch(s)) {
      return true;
    }
    return false;
  }

  /// Preview only. The serial advances when the sale is saved.
  static String previewInvoiceNumber(Map<String, dynamic> settings) {
    final prefix = (settings['invoicePrefix'] ?? 'INV').toString().trim().isEmpty
        ? 'INV'
        : (settings['invoicePrefix'] ?? 'INV').toString().trim();
    final next = (int.tryParse('${settings['invoiceNext'] ?? 1}') ?? 1)
        .clamp(1, 999999999);
    final pad =
        (int.tryParse('${settings['invoicePad'] ?? 6}') ?? 6).clamp(1, 12);
    return '$prefix${next.toString().padLeft(pad, '0')}';
  }

  Future<String> allocateInvoiceNumber() async {
    final settings = await getPosSettings();
    final invoiceNumber = previewInvoiceNumber(settings);
    final next = (int.tryParse('${settings['invoiceNext'] ?? 1}') ?? 1)
        .clamp(1, 999999999);
    await savePosSettings({
      ...settings,
      'invoiceNext': next + 1,
    });
    return invoiceNumber;
  }

  /// Apply daily/shift token reset when due, then return settings.
  Future<Map<String, dynamic>> _tokenSettingsWithResetApplied() async {
    var settings = await getRestaurantTokenSettings();
    final resetMode = (settings['resetMode'] ?? 'daily').toString();
    if (resetMode == 'never') return settings;

    // Default 10 = business day 10:00→10:00 (not midnight).
    final resetHour =
        (int.tryParse('${settings['resetHour'] ?? 10}') ?? 10).clamp(0, 23);
    final lastResetAt = DateTime.tryParse('${settings['lastResetAt'] ?? ''}');
    final now = DateTime.now();
    final todayReset = DateTime(now.year, now.month, now.day, resetHour);
    final periodStart = now.isBefore(todayReset)
        ? todayReset.subtract(const Duration(days: 1))
        : todayReset;

    if (lastResetAt == null || lastResetAt.isBefore(periodStart)) {
      settings = {
        ...settings,
        'nextNumber': 1,
        'lastResetAt': now.toIso8601String(),
      };
      await saveRestaurantTokenSettings(settings);
    }
    return settings;
  }

  /// Atomically allocate next queue token (e.g. T0001 / 0001).
  Future<String> allocateTokenNumber() async {
    final settings = await _tokenSettingsWithResetApplied();
    final prefix = (settings['prefix'] ?? '').toString().trim();
    final next = (int.tryParse('${settings['nextNumber'] ?? 1}') ?? 1)
        .clamp(1, 999999999);
    final pad =
        (int.tryParse('${settings['padLength'] ?? 4}') ?? 4).clamp(1, 8);
    final tokenNumber = '$prefix${next.toString().padLeft(pad, '0')}';
    await saveRestaurantTokenSettings({
      ...settings,
      'prefix': prefix,
      'nextNumber': next + 1,
      'padLength': pad,
      'lastAllocatedAt': DateTime.now().toIso8601String(),
    });
    return tokenNumber;
  }

  /// Clears local sales sync queue (pending uploads).
  Future<void> clearSalesQueue() => saveSalesQueue(const []);

  /// Removes sales from the queue whose createdAt is on/after [since].
  Future<int> removeSalesFromQueueSince(DateTime since) async {
    final queue = await getSalesQueue();
    final before = queue.length;
    queue.removeWhere((s) {
      final created = DateTime.tryParse('${s['createdAt'] ?? ''}');
      if (created == null) return false;
      return !created.isBefore(since);
    });
    await saveSalesQueue(queue);
    return before - queue.length;
  }

  Future<List<Map<String, dynamic>>> getReturnsQueue() =>
      _readMapList('queue_returns.json');
  Future<void> saveReturnsQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_returns.json', rows);
  Future<void> addReturnToQueue(Map<String, dynamic> ret) async {
    final queue = await getReturnsQueue();
    final id = (ret['id'] ?? '').toString();
    if (id.isNotEmpty) {
      queue.removeWhere((e) => (e['id'] ?? '').toString() == id);
    }
    queue.add({
      ...ret,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveReturnsQueue(queue);
  }

  Future<List<Map<String, dynamic>>> getReturnsHistory() =>
      _readMapList('returns_history.json');
  Future<void> saveReturnsHistory(List<Map<String, dynamic>> rows) =>
      writeJson('returns_history.json', rows);

  Future<List<Map<String, dynamic>>> getHeldQueue() =>
      _readMapList('queue_held.json');
  Future<void> saveHeldQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_held.json', rows);

  Future<List<Map<String, dynamic>>> getAccountsLedger() =>
      _readMapList('accounts_ledger.json');
  Future<void> saveAccountsLedger(List<Map<String, dynamic>> rows) =>
      writeJson('accounts_ledger.json', rows);

  Future<List<Map<String, dynamic>>> getAccountsQueue() =>
      _readMapList('queue_accounts.json');
  Future<void> saveAccountsQueue(List<Map<String, dynamic>> rows) =>
      writeJson('queue_accounts.json', rows);
  Future<void> addAccountEntryToQueue(Map<String, dynamic> entry) async {
    final queue = await getAccountsQueue();
    queue.add({
      ...entry,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveAccountsQueue(queue);
  }

  Future<Map<String, dynamic>?> getReceiptSettings() async {
    if (_dbPath.isEmpty) return null;
    final file = File(p.join(_dbPath, 'receipt_settings.json'));
    try {
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty || raw.trim() == 'null') return null;
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveReceiptSettings(Map<String, dynamic>? settings) =>
      writeJson('receipt_settings.json', settings);

  Future<Map<String, dynamic>> getPosSettings() async {
    return readJson<Map<String, dynamic>>('pos_settings.json', <String, dynamic>{});
  }

  Future<void> savePosSettings(Map<String, dynamic> settings) =>
      writeJson('pos_settings.json', settings);

  Future<Map<String, dynamic>> getRestaurantTokenSettings() async {
    return readJson<Map<String, dynamic>>(
        'restaurant_token_settings.json', <String, dynamic>{});
  }

  Future<void> saveRestaurantTokenSettings(Map<String, dynamic> settings) =>
      writeJson('restaurant_token_settings.json', settings);

  Future<int> getPendingSyncCount() async {
    final lists = await Future.wait([
      getReturnsQueue(),
      _readMapList('queue_shifts.json'),
      _readMapList('queue_stock.json'),
      getSupplierQueue(),
      getCustomerQueue(),
      getAccountsQueue(),
    ]);
    return lists.fold<int>(0, (sum, l) => sum + l.length);
  }

  Future<String?> exportLocalBackup({
    List<Map<String, dynamic>> localSales = const [],
  }) async {
    if (_dbPath.isEmpty) {
      await initialize();
    }
    if (_dbPath.isEmpty) return null;
    try {
      final backupDir = Directory(p.join(_basePath, 'backups'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      final payload = <String, dynamic>{
        'format': 'bison_pos_backup_v1',
        'companyId': _activeCompanyId,
        'exportedAt': DateTime.now().toIso8601String(),
        'posSettings': await getPosSettings(),
        'receiptSettings': await getReceiptSettings(),
        'tokenSettings': await getRestaurantTokenSettings(),
        'taxContext': await getTaxContext(),
        'activeShift': await getActiveShift(),
        'locations': await getLocations(),
        'terminals': await getTerminals(),
        'products': await getProductsCache(),
        'categories': await getCategoriesCache(),
        'customers': await getCustomersCache(),
        'suppliers': await getSuppliersCache(),
        'salesQueue': await getSalesQueue(),
        'returnsQueue': await getReturnsQueue(),
        'returnsHistory': await getReturnsHistory(),
        'heldQueue': await getHeldQueue(),
        'stockMovements': await getStockMovements(),
        'stockQueue': await getStockQueue(),
        'customerQueue': await getCustomerQueue(),
        'supplierQueue': await getSupplierQueue(),
        'shiftsQueue': await getShiftsQueue(),
        'accountsLedger': await getAccountsLedger(),
        'accountsQueue': await getAccountsQueue(),
        'localSales': localSales,
      };
      final ts = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final outFile = File(p.join(backupDir.path, 'bison_pos_backup_$ts.json'));
      await outFile.writeAsString(
        const JsonEncoder.withIndent('  ').convert(payload),
      );
      return outFile.path;
    } catch (err) {
      debugPrint('[LocalDb] exportLocalBackup failed: $err');
      return null;
    }
  }

  /// Restore a previously exported POS JSON backup into this company scope.
  /// Returns a short result map: `{ok, message, restoredKeys}`.
  Future<Map<String, dynamic>> importLocalBackup(String filePath) async {
    if (_dbPath.isEmpty) {
      await initialize();
    }
    if (_dbPath.isEmpty) {
      return {'ok': false, 'message': 'Local database is not ready'};
    }
    try {
      final file = File(filePath);
      if (!await file.exists()) {
        return {'ok': false, 'message': 'Backup file not found'};
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        return {'ok': false, 'message': 'Backup file is empty'};
      }
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return {'ok': false, 'message': 'Invalid backup format'};
      }
      final payload = Map<String, dynamic>.from(decoded);
      final format = (payload['format'] ?? '').toString();
      final hasCore = payload.containsKey('products') ||
          payload.containsKey('salesQueue') ||
          payload.containsKey('posSettings') ||
          payload.containsKey('localSales');
      if (!hasCore && format.isEmpty) {
        return {
          'ok': false,
          'message': 'Not a valid POS backup file',
        };
      }

      List<Map<String, dynamic>> asMaps(dynamic v) {
        if (v is! List) return const [];
        return v
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      Map<String, dynamic>? asMapOrNull(dynamic v) {
        if (v is Map) return Map<String, dynamic>.from(v);
        return null;
      }

      final restored = <String>[];

      if (payload['posSettings'] is Map) {
        await savePosSettings(Map<String, dynamic>.from(payload['posSettings']));
        restored.add('posSettings');
      }
      if (payload.containsKey('receiptSettings')) {
        await saveReceiptSettings(asMapOrNull(payload['receiptSettings']));
        restored.add('receiptSettings');
      }
      if (payload['tokenSettings'] is Map) {
        await saveRestaurantTokenSettings(
          Map<String, dynamic>.from(payload['tokenSettings']),
        );
        restored.add('tokenSettings');
      }
      if (payload.containsKey('taxContext')) {
        await saveTaxContext(asMapOrNull(payload['taxContext']));
        restored.add('taxContext');
      }
      if (payload.containsKey('activeShift')) {
        await saveActiveShift(asMapOrNull(payload['activeShift']));
        restored.add('activeShift');
      }
      if (payload.containsKey('locations')) {
        await saveLocations(asMaps(payload['locations']));
        restored.add('locations');
      }
      if (payload.containsKey('terminals')) {
        await saveTerminals(asMaps(payload['terminals']));
        restored.add('terminals');
      }
      if (payload.containsKey('products')) {
        await saveProductsCache(asMaps(payload['products']));
        restored.add('products');
      }
      if (payload.containsKey('categories')) {
        await saveCategoriesCache(asMaps(payload['categories']));
        restored.add('categories');
      }
      if (payload.containsKey('customers')) {
        await saveCustomersCache(asMaps(payload['customers']));
        restored.add('customers');
      }
      if (payload.containsKey('suppliers')) {
        await saveSuppliersCache(asMaps(payload['suppliers']));
        restored.add('suppliers');
      }
      if (payload.containsKey('salesQueue')) {
        await saveSalesQueue(asMaps(payload['salesQueue']));
        restored.add('salesQueue');
      }
      if (payload.containsKey('returnsQueue')) {
        await saveReturnsQueue(asMaps(payload['returnsQueue']));
        restored.add('returnsQueue');
      }
      if (payload.containsKey('heldQueue')) {
        await saveHeldQueue(asMaps(payload['heldQueue']));
        restored.add('heldQueue');
      }
      if (payload.containsKey('stockMovements')) {
        await saveStockMovements(asMaps(payload['stockMovements']));
        restored.add('stockMovements');
      }
      if (payload.containsKey('stockQueue')) {
        await saveStockQueue(asMaps(payload['stockQueue']));
        restored.add('stockQueue');
      }
      if (payload.containsKey('customerQueue')) {
        await saveCustomerQueue(asMaps(payload['customerQueue']));
        restored.add('customerQueue');
      }
      if (payload.containsKey('supplierQueue')) {
        await saveSupplierQueue(asMaps(payload['supplierQueue']));
        restored.add('supplierQueue');
      }
      if (payload.containsKey('shiftsQueue')) {
        await saveShiftsQueue(asMaps(payload['shiftsQueue']));
        restored.add('shiftsQueue');
      }
      if (payload.containsKey('accountsLedger')) {
        await saveAccountsLedger(asMaps(payload['accountsLedger']));
        restored.add('accountsLedger');
      }
      if (payload.containsKey('accountsQueue')) {
        await saveAccountsQueue(asMaps(payload['accountsQueue']));
        restored.add('accountsQueue');
      }
      if (payload.containsKey('returnsHistory')) {
        await saveReturnsHistory(asMaps(payload['returnsHistory']));
        restored.add('returnsHistory');
      }

      return {
        'ok': true,
        'message': 'Backup restored (${restored.length} sections)',
        'restoredKeys': restored,
        'localSales': asMaps(payload['localSales']),
        'companyId': (payload['companyId'] ?? '').toString(),
      };
    } catch (err) {
      debugPrint('[LocalDb] importLocalBackup failed: $err');
      return {'ok': false, 'message': 'Restore failed: $err'};
    }
  }
}

