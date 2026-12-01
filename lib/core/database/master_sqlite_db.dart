import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Company-scoped SQLite master catalog & sync metadata database.
/// Mirrors `accounting-desktop/src/master-sqlite.cjs`.
class MasterSqliteDb {
  MasterSqliteDb._();
  static final MasterSqliteDb instance = MasterSqliteDb._();

  Database? _db;
  String _activeCompanyId = '';

  bool get isOpen => _db != null && _db!.isOpen;

  bool isOpenForCompany(String companyId) =>
      isOpen && _activeCompanyId == companyId.trim();

  String _sanitizeCompanyId(String companyId) {
    final trimmed = companyId.trim();
    if (trimmed.isEmpty) return '_default';
    return trimmed.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
  }

  Future<void> close() async {
    if (_db != null) {
      await _db!.close();
      _db = null;
    }
    _activeCompanyId = '';
  }

  Future<void> switchCompany(String companyId) async {
    final next = companyId.trim().isEmpty ? '_default' : companyId.trim();
    if (isOpenForCompany(next)) return;

    await close();

    final docDir = await getApplicationDocumentsDirectory();
    final companyDir = Directory(
      p.join(docDir.path, 'bisonstechs_pos', 'companies', _sanitizeCompanyId(next)),
    );
    if (!await companyDir.exists()) {
      await companyDir.create(recursive: true);
    }
    final dbPath = p.join(companyDir.path, 'pos_master.db');

    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            parent_id TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT,
            sync_id TEXT,
            sync_status TEXT DEFAULT 'SYNCED',
            last_synced_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS subcategories (
            id TEXT PRIMARY KEY,
            category_id TEXT NOT NULL,
            name TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT,
            sync_id TEXT,
            sync_status TEXT DEFAULT 'SYNCED',
            last_synced_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            sku TEXT,
            barcode TEXT,
            category_id TEXT,
            subcategory_id TEXT,
            selling_price REAL NOT NULL DEFAULT 0,
            cost_price REAL NOT NULL DEFAULT 0,
            stock_quantity REAL NOT NULL DEFAULT 0,
            raw_json TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT,
            sync_status TEXT DEFAULT 'SYNCED',
            last_synced_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS customers (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT,
            email TEXT,
            raw_json TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            updated_at TEXT,
            sync_status TEXT DEFAULT 'SYNCED',
            last_synced_at TEXT
          )
        ''');
        await db.execute('''
          CREATE TABLE IF NOT EXISTS sync_meta (
            key TEXT PRIMARY KEY,
            value TEXT
          )
        ''');
      },
    );
    _activeCompanyId = next;
    debugPrint('[MasterSqliteDb] opened for company $next');
  }

  Future<String?> getSyncMeta(String key) async {
    if (!isOpen) return null;
    final rows = await _db!.query(
      'sync_meta',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value']?.toString();
  }

  Future<void> setSyncMeta(String key, String value) async {
    if (!isOpen) return;
    await _db!.insert(
      'sync_meta',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, int>> getCatalogCounts() async {
    if (!isOpen) {
      return const {'products': 0, 'categories': 0, 'customers': 0};
    }
    Future<int> countTable(String table) async {
      final res = await _db!.rawQuery(
        'SELECT COUNT(*) AS cnt FROM $table WHERE is_deleted = 0',
      );
      if (res.isEmpty) return 0;
      final v = res.first['cnt'];
      return v is int ? v : int.tryParse('$v') ?? 0;
    }

    Future<int> countCustomers() async {
      final res = await _db!.rawQuery('SELECT COUNT(*) AS cnt FROM customers');
      if (res.isEmpty) return 0;
      final v = res.first['cnt'];
      return v is int ? v : int.tryParse('$v') ?? 0;
    }

    return {
      'products': await countTable('products'),
      'categories': await countTable('categories'),
      'customers': await countCustomers(),
    };
  }

  Future<List<Map<String, dynamic>>> getProducts({
    String query = '',
    String? categoryId,
    int limit = 200,
  }) async {
    if (!isOpen) return const [];
    final whereParts = <String>['is_deleted = 0'];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      final like = '%${query.trim()}%';
      whereParts.add('(name LIKE ? OR sku LIKE ? OR barcode LIKE ?)');
      args.addAll([like, like, like]);
    }
    if (categoryId != null && categoryId.isNotEmpty) {
      whereParts.add('category_id = ?');
      args.add(categoryId);
    }
    final rows = await _db!.query(
      'products',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'name ASC',
      limit: limit,
    );
    return rows.map(_decodeRow).toList();
  }

  Future<Map<String, dynamic>?> getProductByBarcode(String barcode) async {
    if (!isOpen || barcode.trim().isEmpty) return null;
    final rows = await _db!.query(
      'products',
      where: 'is_deleted = 0 AND (barcode = ? OR sku = ?)',
      whereArgs: [barcode.trim(), barcode.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _decodeRow(rows.first);
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    if (!isOpen) return const [];
    final rows = await _db!.query(
      'categories',
      where: 'is_deleted = 0',
      orderBy: 'name ASC',
    );
    return rows.map((r) => Map<String, dynamic>.from(r)).toList();
  }

  Future<List<Map<String, dynamic>>> getCustomers({String query = ''}) async {
    if (!isOpen) return const [];
    String? where;
    List<Object?>? args;
    if (query.trim().isNotEmpty) {
      final like = '%${query.trim()}%';
      where = 'name LIKE ? OR phone LIKE ? OR email LIKE ?';
      args = [like, like, like];
    }
    final rows = await _db!.query(
      'customers',
      where: where,
      whereArgs: args,
      orderBy: 'name ASC',
      limit: 200,
    );
    return rows.map(_decodeRow).toList();
  }

  Future<void> adjustProductStock(String productId, double delta) async {
    if (!isOpen || productId.trim().isEmpty || delta == 0) return;
    await _db!.rawUpdate(
      'UPDATE products SET stock_quantity = MAX(0, stock_quantity + ?), updated_at = ? WHERE id = ?',
      [delta, DateTime.now().toIso8601String(), productId.trim()],
    );
  }

  Future<void> markProductDeleted(String productId) async {
    if (!isOpen || productId.trim().isEmpty) return;
    await _db!.update(
      'products',
      {
        'is_deleted': 1,
        'sync_status': 'PENDING',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [productId.trim()],
    );
  }

  Future<void> markCategoryDeleted(String categoryId) async {
    if (!isOpen || categoryId.trim().isEmpty) return;
    await _db!.update(
      'categories',
      {
        'is_deleted': 1,
        'sync_status': 'PENDING',
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [categoryId.trim()],
    );
  }

  Future<void> upsertSubcategories(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    for (final s in items) {
      final id = (s['id'] ?? s['_id'] ?? '').toString().trim();
      final catId = (s['categoryId'] ?? '').toString().trim();
      if (id.isEmpty || catId.isEmpty) continue;
      batch.insert(
        'subcategories',
        {
          'id': id,
          'category_id': catId,
          'name': (s['name'] ?? '').toString(),
          'is_active': s['isActive'] == false ? 0 : 1,
          'is_deleted': s['isDeleted'] == true ? 1 : 0,
          'updated_at': (s['updatedAt'] ?? now).toString(),
          'sync_status': (s['syncStatus'] ?? 'SYNCED').toString(),
          'last_synced_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Map<String, dynamic> _decodeRow(Map<String, Object?> row) {
    final raw = row['raw_json']?.toString();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
      } catch (_) {
        // fall through to flat columns
      }
    }
    return Map<String, dynamic>.from(row);
  }

  Future<void> upsertCategories(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    for (final c in items) {
      final id = (c['id'] ?? c['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      batch.insert(
        'categories',
        {
          'id': id,
          'name': (c['name'] ?? '').toString(),
          'parent_id': c['parentId']?.toString(),
          'is_active': c['isActive'] == false ? 0 : 1,
          'is_deleted': c['isDeleted'] == true ? 1 : 0,
          'updated_at': (c['updatedAt'] ?? now).toString(),
          'sync_status': 'SYNCED',
          'last_synced_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertProducts(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    for (final item in items) {
      final id = (item['id'] ?? item['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final selling = double.tryParse(
              '${item['sellingPrice'] ?? item['price'] ?? 0}') ??
          0.0;
      final cost =
          double.tryParse('${item['costPrice'] ?? item['cost'] ?? 0}') ?? 0.0;
      final qty = double.tryParse(
              '${item['stockQuantity'] ?? item['quantity'] ?? 0}') ??
          0.0;
      batch.insert(
        'products',
        {
          'id': id,
          'name': (item['name'] ?? '').toString(),
          'sku': item['sku']?.toString(),
          'barcode': item['barcode']?.toString(),
          'category_id': item['categoryId']?.toString(),
          'subcategory_id': item['subcategoryId']?.toString(),
          'selling_price': selling,
          'cost_price': cost,
          'stock_quantity': qty,
          'raw_json': jsonEncode(item),
          'is_active': item['isActive'] == false ? 0 : 1,
          'is_deleted': item['isDeleted'] == true ? 1 : 0,
          'updated_at': (item['updatedAt'] ?? now).toString(),
          'sync_status': 'SYNCED',
          'last_synced_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<void> upsertCustomers(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    for (final c in items) {
      final id = (c['id'] ?? c['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      batch.insert(
        'customers',
        {
          'id': id,
          'name': (c['name'] ?? '').toString(),
          'phone': c['phone']?.toString(),
          'email': c['email']?.toString(),
          'raw_json': jsonEncode(c),
          'is_active': c['isActive'] == false ? 0 : 1,
          'updated_at': (c['updatedAt'] ?? now).toString(),
          'sync_status': 'SYNCED',
          'last_synced_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}

