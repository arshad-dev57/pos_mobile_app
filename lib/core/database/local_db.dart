import 'dart:convert';
import 'dart:io';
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
    final file = File(p.join(_dbPath, filename));
    try {
      await file.writeAsString(jsonEncode(data));
    } catch (err) {
      debugPrint('[LocalDb] writeJson($filename) failed: $err');
    }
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

  /// Atomically allocate next invoice serial from pos settings.
  Future<String> allocateInvoiceNumber() async {
    final settings = await getPosSettings();
    final prefix = (settings['invoicePrefix'] ?? 'INV').toString().trim().isEmpty
        ? 'INV'
        : (settings['invoicePrefix'] ?? 'INV').toString().trim();
    final next = (int.tryParse('${settings['invoiceNext'] ?? 1}') ?? 1)
        .clamp(1, 999999999);
    final pad =
        (int.tryParse('${settings['invoicePad'] ?? 6}') ?? 6).clamp(1, 12);
    final invoiceNumber = '$prefix${next.toString().padLeft(pad, '0')}';
    await savePosSettings({
      ...settings,
      'invoicePrefix': prefix,
      'invoiceNext': next + 1,
      'invoicePad': pad,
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
    queue.add({
      ...ret,
      'queuedAt': DateTime.now().toIso8601String(),
    });
    await saveReturnsQueue(queue);
  }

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
      getSalesQueue(),
      getReturnsQueue(),
      _readMapList('queue_shifts.json'),
      _readMapList('queue_stock.json'),
      getSupplierQueue(),
      getCustomerQueue(),
    ]);
    return lists.fold<int>(0, (sum, l) => sum + l.length);
  }

  Future<String?> exportLocalBackup() async {
    if (_dbPath.isEmpty) return null;
    try {
      final backupDir = Directory(p.join(_basePath, 'backups'));
      if (!await backupDir.exists()) {
        await backupDir.create(recursive: true);
      }
      final payload = <String, dynamic>{
        'companyId': _activeCompanyId,
        'exportedAt': DateTime.now().toIso8601String(),
        'posSettings': await getPosSettings(),
        'receiptSettings': await getReceiptSettings(),
        'tokenSettings': await getRestaurantTokenSettings(),
        'products': await getProductsCache(),
        'categories': await getCategoriesCache(),
        'customers': await getCustomersCache(),
        'suppliers': await getSuppliersCache(),
        'salesQueue': await getSalesQueue(),
        'returnsQueue': await getReturnsQueue(),
        'heldQueue': await getHeldQueue(),
        'stockMovements': await getStockMovements(),
      };
      final ts = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      final outFile = File(p.join(backupDir.path, 'bison_pos_backup_$ts.json'));
      await outFile.writeAsString(jsonEncode(payload));
      return outFile.path;
    } catch (err) {
      debugPrint('[LocalDb] exportLocalBackup failed: $err');
      return null;
    }
  }
}

