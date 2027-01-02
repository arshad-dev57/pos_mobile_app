import '../utils/catalog_search.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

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
      p.join(
        docDir.path,
        'bisonstechs_pos',
        'companies',
        _sanitizeCompanyId(next),
      ),
    );
    if (!await companyDir.exists()) {
      await companyDir.create(recursive: true);
    }
    final dbPath = p.join(companyDir.path, 'pos_master.db');

    _db = await openDatabase(
      dbPath,
      version: 6,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE IF NOT EXISTS categories (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            parent_id TEXT,
            code TEXT,
            description TEXT,
            image TEXT,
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
            code TEXT,
            description TEXT,
            image TEXT,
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
            qr_code TEXT,
            category_id TEXT,
            subcategory_id TEXT,
            selling_price REAL NOT NULL DEFAULT 0,
            cost_price REAL NOT NULL DEFAULT 0,
            stock_quantity REAL NOT NULL DEFAULT 0,
            image TEXT,
            raw_json TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            updated_at TEXT,
            sync_id TEXT,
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
        await db.execute('''
          CREATE TABLE IF NOT EXISTS local_sales (
            id TEXT PRIMARY KEY,
            payload TEXT NOT NULL,
            status TEXT NOT NULL DEFAULT 'pending',
            created_at TEXT
          )
        ''');
        await _ensureIndexes(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE products ADD COLUMN qr_code TEXT');
          final batch = db.batch();
          for (final row in await db.query(
            'products',
            columns: ['id', 'raw_json'],
            where: "raw_json LIKE '%qrCode%' OR raw_json LIKE '%qr_code%'",
          )) {
            try {
              final raw = jsonDecode(row['raw_json'] as String);
              if (raw is! Map) continue;
              final code = raw['qrCode'] ?? raw['qr_code'];
              if (code is String && code.isNotEmpty) {
                batch.update(
                  'products',
                  {'qr_code': code},
                  where: 'id = ?',
                  whereArgs: [row['id']],
                );
              }
            } on FormatException {
              continue;
            }
          }
          await batch.commit(noResult: true);
        }
        if (oldVersion < 2) {
          try {
            await db.execute('ALTER TABLE products ADD COLUMN sync_id TEXT');
          } catch (_) {
            // column may already exist
          }
          await _ensureIndexes(db);
        }
        if (oldVersion < 3) {
          for (final stmt in const [
            'ALTER TABLE categories ADD COLUMN image TEXT',
            'ALTER TABLE subcategories ADD COLUMN image TEXT',
            'ALTER TABLE products ADD COLUMN image TEXT',
          ]) {
            try {
              await db.execute(stmt);
            } catch (_) {
              // column may already exist
            }
          }
        }
        if (oldVersion < 4) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS local_sales (
              id TEXT PRIMARY KEY,
              payload TEXT NOT NULL,
              status TEXT NOT NULL DEFAULT 'pending',
              created_at TEXT
            )
          ''');
        }
        if (oldVersion < 5) {
          for (final stmt in const [
            'ALTER TABLE categories ADD COLUMN code TEXT',
            'ALTER TABLE categories ADD COLUMN description TEXT',
            'ALTER TABLE subcategories ADD COLUMN code TEXT',
            'ALTER TABLE subcategories ADD COLUMN description TEXT',
          ]) {
            try {
              await db.execute(stmt);
            } catch (_) {
              // column may already exist
            }
          }
        }
      },
    );
    await _db!.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_qr ON products (qr_code)',
    );
    _activeCompanyId = next;
    debugPrint('[MasterSqliteDb] opened for company $next');
  }

  Future<void> _ensureIndexes(Database db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_active_name ON products (is_deleted, name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products (barcode)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_sku ON products (sku)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_cat ON products (category_id, subcategory_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_sync ON products (sync_status)',
    );
  }

  Future<List<String>> statementKeys() async {
    if (!isOpen) return [];
    final rows = await _db!.query(
      'sync_meta',
      columns: ['key'],
      where: "key LIKE 'statement:%'",
    );
    return rows.map((r) => r['key'] as String).toList();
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
    await _db!.insert('sync_meta', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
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
    List<String>? categoryIds,
    String stockFilter = 'all',
    bool activeOnly = false,
    bool inactiveOnly = false,
    int? limit = 200,
    int offset = 0,
  }) async {
    if (!isOpen) return const [];
    final whereParts = <String>[
      'is_deleted = 0',
      if (activeOnly) 'is_active = 1',
      if (inactiveOnly) 'is_active = 0',
    ];
    final args = <Object?>[];
    if (query.trim().isNotEmpty) {
      whereParts.add(productSearchClause(query, args));
    }
    if (categoryIds != null && categoryIds.isNotEmpty) {
      final placeholders = List.filled(categoryIds.length, '?').join(', ');
      whereParts.add(
        '(category_id IN ($placeholders) OR subcategory_id IN ($placeholders))',
      );
      args.addAll(categoryIds);
      args.addAll(categoryIds);
    } else if (categoryId != null && categoryId.isNotEmpty) {
      whereParts.add('(category_id = ? OR subcategory_id = ?)');
      args.addAll([categoryId, categoryId]);
    }
    if (stockFilter == 'in_stock') {
      whereParts.add('stock_quantity > 0');
    } else if (stockFilter == 'low') {
      whereParts.add('stock_quantity > 0 AND stock_quantity <= 5');
    } else if (stockFilter == 'out') {
      whereParts.add('stock_quantity <= 0');
    }
    final rows = await _db!.query(
      'products',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'name ASC',
      limit: limit,
      offset: offset,
    );
    return rows.map(_decodeRow).toList();
  }

  Future<Map<String, dynamic>?> productSyncState(String id) async {
    if (!isOpen) return null;
    final rows = await _db!.query(
      'products',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final row = rows.single;
    return {
      ..._decodeRow(row),
      'syncId': row['sync_id'],
      'isActive': row['is_active'] == 1,
      'isDeleted': row['is_deleted'] == 1,
      'syncStatus': row['sync_status'],
      'updatedAt': row['updated_at'],
    };
  }

  Future<Map<String, Map<String, dynamic>>> getProductsById(
    Set<String> ids,
  ) async {
    final products = <String, Map<String, dynamic>>{};
    if (!isOpen) return products;
    final db = _db!;
    final all = ids.toList();
    for (var start = 0; start < all.length; start += 400) {
      final batch = all.skip(start).take(400).toList();
      final placeholders = List.filled(batch.length, '?').join(', ');
      final rows = await db.query(
        'products',
        where: 'is_deleted = 0 AND id IN ($placeholders)',
        whereArgs: batch,
      );
      for (final row in rows) {
        final id = row['id'].toString();
        products[id] = {
          ..._decodeRow(row),
          'id': id,
          'isActive': row['is_active'] == 1,
          'stockQuantity': (row['stock_quantity'] as num?)?.toDouble() ?? 0.0,
        };
      }
    }
    return products;
  }

  Future<void> archiveInactiveProducts(List<Map<String, dynamic>> rows) async {
    if (rows.isEmpty) return;
    final batch = _db!.batch();
    for (final row in rows) {
      final id = row['id']?.toString();
      final updated = DateTime.tryParse(row['updatedAt']?.toString() ?? '');
      if (id == null || id.isEmpty || updated == null) continue;
      batch.rawUpdate(
        '''
        UPDATE products SET is_active = 0, is_deleted = 1, sync_status = 'SYNCED'
        WHERE id = ? AND is_deleted = 0
          AND (sync_status = 'SYNCED' OR julianday(updated_at) < julianday(?))
      ''',
        [id, updated.toUtc().toIso8601String()],
      );
    }
    await batch.commit(noResult: true);
  }

  Future<Map<String, int>> getProductStats() async {
    if (!isOpen) {
      return const {
        'all': 0,
        'in_stock': 0,
        'low': 0,
        'out': 0,
        'total_qty': 0,
      };
    }
    final res = await _db!.rawQuery('''
      SELECT
        COUNT(*) AS all_cnt,
        SUM(CASE WHEN stock_quantity > 0 THEN 1 ELSE 0 END) AS in_cnt,
        SUM(CASE WHEN stock_quantity > 0 AND stock_quantity <= 5 THEN 1 ELSE 0 END) AS low_cnt,
        SUM(CASE WHEN stock_quantity <= 0 THEN 1 ELSE 0 END) AS out_cnt,
        COALESCE(SUM(CASE WHEN stock_quantity > 0 THEN stock_quantity ELSE 0 END), 0) AS total_qty
      FROM products
      WHERE is_deleted = 0
    ''');
    if (res.isEmpty) {
      return const {
        'all': 0,
        'in_stock': 0,
        'low': 0,
        'out': 0,
        'total_qty': 0,
      };
    }
    int asInt(Object? v) {
      if (v is int) return v;
      if (v is double) return v.round();
      return double.tryParse('${v ?? 0}')?.round() ?? 0;
    }

    final row = res.first;
    return {
      'all': asInt(row['all_cnt']),
      'in_stock': asInt(row['in_cnt']),
      'low': asInt(row['low_cnt']),
      'out': asInt(row['out_cnt']),
      'total_qty': asInt(row['total_qty']),
    };
  }

  Future<Map<String, dynamic>?> getProductByBarcode(String barcode) async {
    if (!isOpen || barcode.trim().isEmpty) return null;
    final rows = await _db!.query(
      'products',
      where:
          'is_deleted = 0 AND is_active = 1 AND (barcode = ? OR sku = ? OR qr_code = ?)',
      whereArgs: [barcode.trim(), barcode.trim(), barcode.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _decodeRow(rows.first);
  }

  Future<List<Map<String, dynamic>>> getCategories() async {
    if (!isOpen) return const [];
    final catRows = await _db!.query(
      'categories',
      where: 'is_deleted = 0',
      orderBy: 'name ASC',
    );
    final subRows = await _db!.query(
      'subcategories',
      where: 'is_deleted = 0',
      orderBy: 'name ASC',
    );
    final result = <Map<String, dynamic>>[];
    for (final r in catRows) {
      result.add({
        ...r,
        'parentId': r['parent_id'],
        'code': (r['code'] ?? '').toString(),
        'description': (r['description'] ?? '').toString(),
        'image': (r['image'] ?? '').toString(),
        'imageUrl': (r['image'] ?? '').toString(),
        'isActive': (r['is_active'] ?? 1) == 1,
      });
    }
    for (final s in subRows) {
      result.add({
        ...s,
        'parentId': s['category_id'],
        'categoryId': s['category_id'],
        'code': (s['code'] ?? '').toString(),
        'description': (s['description'] ?? '').toString(),
        'image': (s['image'] ?? '').toString(),
        'imageUrl': (s['image'] ?? '').toString(),
        'isActive': (s['is_active'] ?? 1) == 1,
      });
    }
    return result;
  }

  Future<int> countActiveCustomers() async {
    if (!isOpen) return 0;
    final rows = await _db!.rawQuery('SELECT COUNT(*) AS count FROM customers WHERE is_active = 1');
    return (rows.single['count'] as int?) ?? 0;
  }

  Future<List<Map<String, dynamic>>> getCustomers({
    String query = '',
    int? limit = 200,
  }) async {
    if (!isOpen) return const [];
    String? where;
    List<Object?>? args;
    if (query.trim().isNotEmpty) {
      final term = query.trim().toLowerCase();
      where =
          'instr(lower(name), ?) > 0 OR instr(lower(email), ?) > 0 '
          'OR instr(phone, ?) > 0';
      args = [term, term, term];
      final digits = term.replaceAll(RegExp(r'[+()\s-]'), '');
      if (RegExp(r'^\d+$').hasMatch(digits)) {
        where +=
            " OR instr(replace(replace(replace(replace(replace(phone, "
            "' ', ''), '-', ''), '+', ''), '(', ''), ')', ''), ?) > 0";
        args.add(digits);
      }
    }
    final rows = await _db!.query(
      'customers',
      where: where,
      whereArgs: args,
      orderBy: 'name ASC',
      limit: limit,
    );
    return rows.map(_decodeRow).toList();
  }

  Future<void> adjustProductStock(
    String productId,
    double delta, {
    PosStockPolicy policy = const PosStockPolicy(),
    bool sale = false,
    DatabaseExecutor? executor,
  }) async {
    if (!isOpen || productId.trim().isEmpty || delta == 0) return;
    final id = productId.trim();
    final rows = await (executor ?? _db!).query(
      'products',
      columns: ['stock_quantity', 'raw_json'],
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return;

    final current =
        double.tryParse('${rows.first['stock_quantity'] ?? 0}') ?? 0;
    final nextQty = policy.adjustedQuantity(current, delta);
    final now = DateTime.now().toIso8601String();

    String? updatedJson;
    final raw = rows.first['raw_json']?.toString();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final map = Map<String, dynamic>.from(decoded);
          if (sale &&
              (map['trackInventory'] == false ||
                  map['trackStock'] == false ||
                  const {
                    'MENU_ITEM',
                    'MODIFIER',
                  }.contains('${map['itemType']}'.toUpperCase()))) {
            return;
          }
          map['stockQuantity'] = nextQty;
          map['currentStock'] = nextQty;
          map['availableStock'] = nextQty;
          map['quantity'] = nextQty;
          map['locationStock'] = nextQty;
          // Keep companyStock in sync so login sync / decode cannot revive
          // the pre-sale company-wide qty.
          map['companyStock'] = nextQty;
          map['updatedAt'] = now;
          updatedJson = jsonEncode(map);
        }
      } catch (_) {
        // ignore malformed raw_json
      }
    }

    await (executor ?? _db!).update(
      'products',
      {'stock_quantity': nextQty, 'updated_at': now, 'raw_json': ?updatedJson},
      where: 'id = ?',
      whereArgs: [id],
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
    final existingImages = await _loadExistingImages('subcategories');
    final batch = _db!.batch();
    for (final s in items) {
      final id = (s['id'] ?? s['_id'] ?? '').toString().trim();
      final catId = (s['categoryId'] ?? '').toString().trim();
      if (id.isEmpty || catId.isEmpty) continue;
      // Subcategory images are POS-local. Cloud must never wipe them.
      final allowClear = s['_localImageUpdate'] == true;
      final image = resolvePreservedImage(
        incoming: _incomingImageOf(s),
        existing: existingImages[id] ?? '',
        allowClear: allowClear,
      );
      batch.insert('subcategories', {
        'id': id,
        'category_id': catId,
        'name': (s['name'] ?? '').toString(),
        'code': (s['code'] ?? '').toString(),
        'description': (s['description'] ?? '').toString(),
        'image': image,
        'is_active': s['isActive'] == false ? 0 : 1,
        'is_deleted': s['isDeleted'] == true ? 1 : 0,
        'updated_at': (s['updatedAt'] ?? now).toString(),
        'sync_id': (s['syncId'] ?? id).toString(),
        'sync_status': (s['syncStatus'] ?? 'SYNCED').toString(),
        'last_synced_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<Map<String, String>> _loadExistingImages(String table) async {
    if (!isOpen) return const {};
    try {
      final rows = await _db!.query(
        table,
        columns: ['id', 'image'],
        where: "image IS NOT NULL AND image != ''",
      );
      return {
        for (final r in rows)
          if (r['id'] != null && r['image'] != null)
            r['id'].toString(): r['image'].toString(),
      };
    } catch (_) {
      return const {};
    }
  }

  /// True for POS-local media (file path / data-URL) that must stay on device
  /// and must never be wiped by an empty cloud image field.
  static bool isLocalOnlyImage(String? value) {
    final t = (value ?? '').trim();
    if (t.isEmpty) return false;
    if (t.startsWith('http://') || t.startsWith('https://')) return false;
    if (t.startsWith('data:')) return true;
    if (t.startsWith('file://')) return true;
    if (t.startsWith('/') || RegExp(r'^[A-Za-z]:[\\/]').hasMatch(t)) {
      return true;
    }
    return t.contains('bisonstechs_pos/media') ||
        t.contains(r'bisonstechs_pos\media');
  }

  static bool _isCloudImage(String? value) {
    final t = (value ?? '').trim();
    return t.startsWith('http://') || t.startsWith('https://');
  }

  /// Cloud upserts often send `image: ""`. Keep the existing local path unless
  /// this is an explicit local edit (`_localImageUpdate`) that may clear it.
  static String resolvePreservedImage({
    required String incoming,
    required String existing,
    bool allowClear = false,
  }) {
    final inc = incoming.trim();
    final ex = existing.trim();
    if (allowClear) return inc;
    if (isPickerPhoto(ex)) return ex;
    if (inc.isEmpty) return ex;
    // Prefer keeping a local file/data-URL over a blank-ish non-cloud value.
    if (isLocalOnlyImage(ex) && !_isCloudImage(inc)) return ex;
    return inc;
  }

  static String _incomingImageOf(Map<String, dynamic> item) {
    final fromList =
        item['images'] is List && (item['images'] as List).isNotEmpty
        ? (item['images'] as List).first
        : '';
    return (item['mainImage'] ??
            item['image'] ??
            item['imageUrl'] ??
            fromList ??
            '')
        .toString()
        .trim();
  }

  /// Strip local-only / inline images from a push payload. Local replica keeps
  /// the file; cloud only receives http(s) URLs.
  static dynamic stripLocalImagesForPush(dynamic value) {
    if (value is String) {
      final t = value.trim();
      if (t.isEmpty) return '';
      if (isLocalOnlyImage(t) || t.startsWith('data:')) return '';
      return t;
    }
    if (value is List) {
      return value
          .map(stripLocalImagesForPush)
          .where((v) => v is! String || v.trim().isNotEmpty)
          .toList();
    }
    return value;
  }

  static Map<String, dynamic> sanitizeRecordForPush(Map<String, dynamic> rec) {
    const fields = ['mainImage', 'image', 'imageUrl', 'images', 'logo', 'icon'];
    final out = Map<String, dynamic>.from(rec);
    out.remove('_localImageUpdate');
    // Device-only stock mirrors — never send to cloud master push.
    out.remove('companyStock');
    out.remove('locationStock');
    for (final field in fields) {
      if (out.containsKey(field)) {
        out[field] = stripLocalImagesForPush(out[field]);
      }
    }
    return out;
  }

  Map<String, dynamic> _decodeRow(Map<String, Object?> row) {
    Map<String, dynamic> map;
    final raw = row['raw_json']?.toString();
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          map = Map<String, dynamic>.from(decoded);
        } else {
          map = Map<String, dynamic>.from(row);
        }
      } catch (_) {
        map = Map<String, dynamic>.from(row);
      }
    } else {
      map = Map<String, dynamic>.from(row);
    }

    // Prefer the dedicated image column when raw_json lost the local path
    // after a cloud upsert with empty image fields.
    final colImage = (row['image'] ?? '').toString().trim();
    if (colImage.isNotEmpty) {
      final current =
          (map['mainImage'] ?? map['image'] ?? map['imageUrl'] ?? '')
              .toString()
              .trim();
      if (current.isEmpty ||
          (isLocalOnlyImage(colImage) && !_isCloudImage(current))) {
        map['image'] = colImage;
        map['mainImage'] = colImage;
      }
    }

    final colCat = (row['category_id'] ?? '').toString().trim();
    final colSub = (row['subcategory_id'] ?? '').toString().trim();
    if (colCat.isNotEmpty) {
      map['categoryId'] = colCat;
    }
    if (colSub.isNotEmpty) {
      map['subcategoryId'] = colSub;
      map['subCategoryId'] = colSub;
    }

    final hasSelling = map['sellingPrice'] != null || map['price'] != null;
    if (!hasSelling && row['selling_price'] != null) {
      map['sellingPrice'] = row['selling_price'];
    }

    // Column `stock_quantity` is the POS source of truth (sales adjust it).
    // Do NOT prefer stale companyStock in raw_json over the column — that made
    // inventory look higher again after every login/decode.
    final colStock = double.tryParse('${row['stock_quantity'] ?? ''}');
    final best = colStock ?? parseStockOf(map, fallback: 0);
    if (row.containsKey('stock_quantity')) {
      map['isActive'] = row['is_active'] == 1;
      map['isDeleted'] = row['is_deleted'] == 1;
    }
    map['currentStock'] = best;
    map['availableStock'] = best;
    map['stockQuantity'] = best;
    map['quantity'] = best;
    map['locationStock'] = best;
    // Keep companyStock from inflating UI if it was left higher in raw_json.
    map['companyStock'] = best;
    return map;
  }

  Future<void> upsertCategories(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final existingImages = await _loadExistingImages('categories');
    final batch = _db!.batch();
    for (final c in items) {
      final id = (c['id'] ?? c['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      // Category images are POS-local. Cloud must never wipe them.
      final allowClear = c['_localImageUpdate'] == true;
      final image = resolvePreservedImage(
        incoming: _incomingImageOf(c),
        existing: existingImages[id] ?? '',
        allowClear: allowClear,
      );
      batch.insert('categories', {
        'id': id,
        'name': (c['name'] ?? '').toString(),
        'parent_id': c['parentId']?.toString(),
        'code': (c['code'] ?? '').toString(),
        'description': (c['description'] ?? '').toString(),
        'image': image,
        'is_active': c['isActive'] == false ? 0 : 1,
        'is_deleted': c['isDeleted'] == true ? 1 : 0,
        'updated_at': (c['updatedAt'] ?? now).toString(),
        'sync_id': (c['syncId'] ?? id).toString(),
        'sync_status': (c['syncStatus'] ?? 'SYNCED').toString(),
        'last_synced_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<Map<String, double>> _loadExistingStock() async {
    if (!isOpen) return const {};
    try {
      final rows = await _db!.query(
        'products',
        columns: ['id', 'stock_quantity'],
      );
      return {
        for (final r in rows)
          if (r['id'] != null)
            r['id'].toString():
                double.tryParse('${r['stock_quantity'] ?? 0}') ?? 0.0,
      };
    } catch (_) {
      return const {};
    }
  }

  static double? _asStockNum(dynamic v) {
    if (v == null) return null;
    return double.tryParse('$v');
  }

  /// Resolve sellable qty for POS.
  /// Warehouse API with `locationId` often sets `availableStock`/`locationStock`
  /// to 0 while `companyStock` still has inventory (desktop uses company stock).
  /// Prefer positive location qty, then company, then other aliases.
  static double parseStockOf(Map<String, dynamic> item, {double fallback = 0}) {
    final location = _asStockNum(item['locationStock']);
    final company = _asStockNum(item['companyStock']);
    final available = _asStockNum(item['availableStock']);
    final current = _asStockNum(item['currentStock']);
    final stockQty = _asStockNum(
      item['stockQuantity'] ??
          item['stock_quantity'] ??
          item['quantity'] ??
          item['current_stock'],
    );

    if (location != null && location > 0) return location;
    if (company != null && company > 0) return company;
    for (final n in [available, current, stockQty]) {
      if (n != null && n > 0) return n;
    }
    if (company != null) return company;
    if (location != null) return location;
    if (available != null) return available;
    if (current != null) return current;
    if (stockQty != null) return stockQty;
    return fallback;
  }

  /// True when the payload carries an explicit stock field (live warehouse
  /// seed / local sale). Lean master-data pulls often omit stock — never
  /// treat that as qty 0.
  static bool hasExplicitStockField(Map<String, dynamic> item) {
    const keys = [
      'availableStock',
      'currentStock',
      'locationStock',
      'companyStock',
      'stockQuantity',
      'stock_quantity',
      'quantity',
      'current_stock',
    ];
    return keys.any(item.containsKey);
  }

  /// Refresh only units on matching versions so a catalog repair preserves
  /// device stock adjustments, local photos and other offline fields.
  Future<void> reloadProductUnits(List<Map<String, dynamic>> products) async {
    if (products.isEmpty) return;
    await _db!.transaction((txn) async {
      for (final product in products) {
        final rows = await txn.query(
          'products',
          where: 'id = ? AND sync_status = ?',
          whereArgs: [product['id'], 'SYNCED'],
        );
        if (rows.isEmpty) continue;
        final raw = _decodeRow(rows.single);
        for (final key in const [
          'stockUnitName', 'stockUnit', 'salesUnitName', 'salesUnit',
          'purchaseUnitName', 'salesConversionFactor', 'purchaseConversionFactor',
          'conversionFactor', 'allowFractionalQty', 'units', 'productUnits',
        ]) {
          if (product.containsKey(key)) {
            raw[key] = product[key];
          } else {
            raw.remove(key);
          }
        }
        await txn.update(
          'products',
          {'raw_json': jsonEncode(raw)},
          where: 'id = ?',
          whereArgs: [product['id']],
        );
      }
    });
  }

  Future<void> upsertProducts(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    // Always load existing images + stock — lean cloud pulls omit both and
    // must not wipe local POS values (same rule as category/product images).
    final existingImages = await _loadExistingImages('products');
    final existingStock = await _loadExistingStock();
    final batch = _db!.batch();
    for (final item in items) {
      final id = (item['id'] ?? item['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      final selling =
          double.tryParse('${item['sellingPrice'] ?? item['price'] ?? 0}') ??
          0.0;
      final cost =
          double.tryParse(
            '${item['costPrice'] ?? item['cost'] ?? item['cost_price'] ?? 0}',
          ) ??
          0.0;
      final existingQty = existingStock[id] ?? 0.0;
      final qty = hasExplicitStockField(item)
          ? parseStockOf(item, fallback: existingQty)
          : existingQty;
      final barcode = (item['barcode'] ?? item['barcodeNumber'])?.toString();
      final syncId = (item['syncId'] ?? id).toString();
      final syncStatus = (item['syncStatus'] ?? 'SYNCED').toString();
      final allowClear = item['_localImageUpdate'] == true;
      final rawImg = _incomingImageOf(item);
      final image = resolvePreservedImage(
        incoming: rawImg,
        existing: existingImages[id] ?? '',
        allowClear: allowClear,
      );
      final encodedItem = <String, dynamic>{
        ...item,
        'image': image,
        'mainImage': image,
        'currentStock': qty,
        'availableStock': qty,
        'stockQuantity': qty,
        'quantity': qty,
        'locationStock': qty,
        // Align aliases so next login does not re-inflate from companyStock.
        'companyStock': qty,
      }..remove('_localImageUpdate');
      batch.insert('products', {
        'id': id,
        'name': (item['name'] ?? '').toString(),
        'sku': item['sku']?.toString(),
        'barcode': barcode,
        'qr_code': (item['qrCode'] ?? item['qr_code'])?.toString(),
        'category_id': item['categoryId']?.toString(),
        'subcategory_id': item['subcategoryId']?.toString(),
        'selling_price': selling,
        'cost_price': cost,
        'stock_quantity': qty,
        'image': image,
        'raw_json': jsonEncode(encodedItem),
        'is_active': item['isActive'] == false ? 0 : 1,
        'is_deleted': item['isDeleted'] == true ? 1 : 0,
        'updated_at': (item['updatedAt'] ?? now).toString(),
        'sync_id': syncId,
        'sync_status': syncStatus,
        'last_synced_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      if (allowClear && image != existingImages[id]) {
        final key = 'product-photo:$id';
        if (isPickerPhoto(image)) {
          batch.insert('sync_meta', {
            'key': key,
            'value': image,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        } else {
          batch.delete('sync_meta', where: 'key = ?', whereArgs: [key]);
        }
      }
    }
    await batch.commit(noResult: true);
  }

  static bool isPickerPhoto(String path) =>
      path.startsWith('/') &&
      RegExp(r'/bisonstechs_pos/media/img_\d+\.[a-zA-Z0-9]+$').hasMatch(path);

  Future<List<Map<String, Object?>>> pendingProductPhotos() async {
    if (!isOpen) return [];
    return _db!.rawQuery('''
      SELECT p.id, p.image FROM products p JOIN sync_meta q
      ON q.key = 'product-photo:' || p.id AND p.image = q.value
      WHERE p.is_deleted = 0
    ''');
  }

  Future<void> finishProductPhoto(String id, String path, String url) async {
    await _db!.transaction((txn) async {
      final removed = await txn.delete(
        'sync_meta',
        where: 'key = ? AND value = ?',
        whereArgs: ['product-photo:$id', path],
      );
      if (removed > 0) {
        await txn.insert('sync_meta', {
          'key': 'product-photo-url:$id',
          'value': url,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Snapshot POS-local images before a cloud refresh so they can be restored
  /// if an upsert still blanks the column.
  Future<Map<String, Map<String, String>>> snapshotLocalPosOverlays() async {
    if (!isOpen) {
      return const {
        'categories': <String, String>{},
        'subcategories': <String, String>{},
        'products': <String, String>{},
      };
    }
    return {
      'categories': await _loadExistingImages('categories'),
      'subcategories': await _loadExistingImages('subcategories'),
      'products': await _loadExistingImages('products'),
    };
  }

  /// Re-apply local image paths after pull / live seed (desktop restoreLocalPosOverlays).
  Future<void> restoreLocalPosOverlays(
    Map<String, Map<String, String>> overlay,
  ) async {
    if (!isOpen || overlay.isEmpty) return;
    final now = DateTime.now().toIso8601String();

    Future<void> restoreTable(String table, Map<String, String> snaps) async {
      if (snaps.isEmpty) return;
      final rows = await _db!.query(
        table,
        columns: ['id', 'image', if (table == 'products') 'raw_json'],
        where: 'is_deleted = 0',
      );
      final batch = _db!.batch();
      var touched = false;
      for (final row in rows) {
        final id = (row['id'] ?? '').toString();
        final snap = (snaps[id] ?? '').trim();
        if (snap.isEmpty) continue;
        final current = (row['image'] ?? '').toString().trim();
        final shouldRestore =
            current.isEmpty ||
            (isPickerPhoto(snap) && !isPickerPhoto(current)) ||
            (isLocalOnlyImage(snap) && !_isCloudImage(current));
        if (!shouldRestore) continue;
        touched = true;
        if (table == 'products') {
          Map<String, dynamic> payload = {};
          final raw = row['raw_json']?.toString();
          if (raw != null && raw.isNotEmpty) {
            try {
              final decoded = jsonDecode(raw);
              if (decoded is Map) {
                payload = Map<String, dynamic>.from(decoded);
              }
            } catch (_) {
              /* ignore */
            }
          }
          payload['image'] = snap;
          payload['mainImage'] = snap;
          batch.update(
            table,
            {'image': snap, 'raw_json': jsonEncode(payload), 'updated_at': now},
            where: 'id = ?',
            whereArgs: [id],
          );
        } else {
          batch.update(
            table,
            {'image': snap, 'updated_at': now},
            where: 'id = ?',
            whereArgs: [id],
          );
        }
      }
      if (touched) await batch.commit(noResult: true);
    }

    await restoreTable('categories', overlay['categories'] ?? const {});
    await restoreTable('subcategories', overlay['subcategories'] ?? const {});
    await restoreTable('products', overlay['products'] ?? const {});
  }

  Future<void> upsertCustomers(List<Map<String, dynamic>> items) async {
    if (!isOpen || items.isEmpty) return;
    final now = DateTime.now().toIso8601String();
    final batch = _db!.batch();
    for (final c in items) {
      final id = (c['id'] ?? c['_id'] ?? '').toString().trim();
      if (id.isEmpty) continue;
      batch.insert('customers', {
        'id': id,
        'name': (c['name'] ?? '').toString(),
        'phone': c['phone']?.toString(),
        'email': c['email']?.toString(),
        'raw_json': jsonEncode(c),
        'is_active': c['isActive'] == false ? 0 : 1,
        'updated_at': (c['updatedAt'] ?? now).toString(),
        'sync_status': (c['syncStatus'] ?? 'SYNCED').toString(),
        'last_synced_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteCustomersByIds(List<String> ids) async {
    if (!isOpen || ids.isEmpty) return;
    final batch = _db!.batch();
    for (final id in ids) {
      final trimmed = id.trim();
      if (trimmed.isEmpty) continue;
      batch.delete('customers', where: 'id = ?', whereArgs: [trimmed]);
    }
    await batch.commit(noResult: true);
  }

  String get catalogCompany => _activeCompanyId;

  Future<Map<String, String>> catalogChanges(
    String table,
    List versions, {
    bool reloadUnits = false,
  }) async {
    if (versions.isEmpty) return {};
    if (!const [
      'categories',
      'subcategories',
      'products',
      'customers',
    ].contains(table)) {
      throw ArgumentError.value(table);
    }
    final rows = await _db!.query(
      table,
      columns: [
        'id',
        'updated_at',
        'sync_status',
        if (table != 'customers') 'sync_id',
        if (table == 'products') ...['is_active', 'is_deleted'],
      ],
    );
    final byId = {for (final r in rows) r['id']: r};
    final bySync = {for (final r in rows) r['sync_id']: r};
    final changes = <String, String>{};
    for (final v in versions) {
      final row = byId[v[0]] ?? (v[2] == null ? null : bySync[v[2]]);
      if (row != null) {
        final serverDeleted = table == 'products' && v.length > 4 && v[4] == true;
        if (row['sync_status'] != 'SYNCED' && !serverDeleted) continue;
        final old = DateTime.tryParse('${row['updated_at']}');
        final statusChanged =
            table == 'products' &&
            v.length > 3 &&
            v[3] is bool &&
            ((row['is_deleted'] == 1) != (v.length > 4 && v[4] == true) ||
                (row['is_active'] == 1) != v[3]);
        if (!reloadUnits && !statusChanged && old?.millisecondsSinceEpoch == v[1]) continue;
      }
      changes[v[0] as String] = (row?['id'] ?? v[0]) as String;
    }
    return changes;
  }

  static const _uploadable = "sync_status IN ('PENDING', 'FAILED')";

  Future<int> pendingCatalogCount() async {
    if (!isOpen) return 0;
    final rows = await _db!.rawQuery('''
      SELECT (SELECT COUNT(*) FROM categories WHERE $_uploadable)
           + (SELECT COUNT(*) FROM subcategories WHERE $_uploadable)
           + (SELECT COUNT(*) FROM products WHERE $_uploadable) AS pending
    ''');
    return rows.first['pending'] as int;
  }

  /// Include device-only menu entries for pull protection, never for upload.
  Future<Map<String, List<Map<String, dynamic>>>> getPendingMasterData({
    bool forUpload = false,
  }) async {
    if (!isOpen) {
      return const {'categories': [], 'subcategories': [], 'products': []};
    }
    final pendingWhere = forUpload
        ? _uploadable
        : "sync_status IN ('PENDING', 'FAILED', 'LOCAL')";
    final catRows = await _db!.query('categories', where: pendingWhere);
    final subRows = await _db!.query('subcategories', where: pendingWhere);
    final prodRows = await _db!.query('products', where: pendingWhere);

    final categories = catRows.map((r) {
      final id = (r['id'] ?? '').toString();
      return <String, dynamic>{
        'id': id,
        'syncId': (r['sync_id'] ?? id).toString(),
        'name': (r['name'] ?? '').toString(),
        'parentId': r['parent_id'],
        'isActive': (r['is_active'] ?? 1) == 1,
        'isDeleted': (r['is_deleted'] ?? 0) == 1,
        'updatedAt': r['updated_at'],
      };
    }).toList();

    final subcategories = subRows.map((r) {
      final id = (r['id'] ?? '').toString();
      final catId = (r['category_id'] ?? '').toString();
      return <String, dynamic>{
        'id': id,
        'syncId': (r['sync_id'] ?? id).toString(),
        'categoryId': catId,
        'parentSyncId': catId,
        'name': (r['name'] ?? '').toString(),
        'isActive': (r['is_active'] ?? 1) == 1,
        'isDeleted': (r['is_deleted'] ?? 0) == 1,
        'updatedAt': r['updated_at'],
      };
    }).toList();

    final products = prodRows.map((r) {
      final decoded = _decodeRow(r);
      final id = (r['id'] ?? '').toString();
      // Keep local file/data-URL images on device; push only cloud-safe URLs.
      return sanitizeRecordForPush({
        ...decoded,
        'updatedAt': r['updated_at'],
        'id': id,
        'syncId': (decoded['syncId'] ?? r['sync_id'] ?? id).toString(),
        'isActive': (r['is_active'] ?? 1) == 1,
        'isDeleted': (r['is_deleted'] ?? 0) == 1,
      });
    }).toList();

    return {
      'categories': categories,
      'subcategories': subcategories,
      'products': products,
    };
  }

  Future<void> markMasterDataSynced(
    Map<String, List<Map<String, dynamic>>> sent,
    Map pushed,
  ) async {
    if (!isOpen) return;
    final batch = _db!.batch();
    final now = DateTime.now().toIso8601String();
    for (final table in const ['categories', 'subcategories', 'products']) {
      final accepted = pushed[table];
      if (accepted is! List) continue;
      final confirmed = {
        for (final r in accepted.whereType<Map>())
          if (r['action'] != 'failed') r['syncId']: r['updatedAt'],
      };
      for (final row in sent[table]!) {
        if (!confirmed.containsKey(row['syncId'])) continue;
        final stamp = confirmed[row['syncId']];
        // An edit made during the request must remain queued.
        batch.update(
          table,
          {
            'sync_status': 'SYNCED',
            'last_synced_at': now,
            if (stamp is String) 'updated_at': stamp,
          },
          where: 'id = ? AND updated_at IS ? AND $_uploadable',
          whereArgs: [row['id'], row['updatedAt']],
        );
      }
    }
    await batch.commit(noResult: true);
  }

  // ─── Local sales history (desktop local_sales parity) ─────────────────────

  Future<void> replaceSaleAndStock(
    Map<String, dynamic> sale,
    Map<String, double> delta,
    PosStockPolicy policy,
  ) async {
    if (!isOpen) return;
    await _db!.transaction((txn) async {
      for (final e in delta.entries) {
        await adjustProductStock(
          e.key,
          e.value,
          policy: policy,
          sale: true,
          executor: txn,
        );
      }
      await addLocalSale(sale, executor: txn);
    });
  }

  Future<void> addLocalSale(
    Map<String, dynamic> sale, {
    DatabaseExecutor? executor,
  }) async {
    if (!isOpen) return;
    final id =
        (sale['id'] ?? 'local-sale-${DateTime.now().millisecondsSinceEpoch}')
            .toString();
    final createdAt = (sale['createdAt'] ?? DateTime.now().toIso8601String())
        .toString();
    final payload = {...sale, 'id': id, 'createdAt': createdAt};
    await (executor ?? _db!).insert('local_sales', {
      'id': id,
      'payload': jsonEncode(payload),
      'status': (sale['syncStatus'] ?? 'pending').toString() == 'synced'
          ? 'synced'
          : 'pending',
      'created_at': createdAt,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> upsertLocalSaleFromCloud(Map<String, dynamic> sale) async {
    if (!isOpen) return;
    final id = (sale['id'] ?? sale['_id'] ?? '').toString().trim();
    if (id.isEmpty) return;
    final inv = (sale['invoiceNumber'] ?? sale['orderNumber'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final createdAt =
        (sale['createdAt'] ?? sale['date'] ?? DateTime.now().toIso8601String())
            .toString();
    final payload = {...sale, 'id': id, '_id': id, 'createdAt': createdAt};
    await _db!.transaction((txn) async {
      final existing = await txn.query(
        'local_sales',
        columns: ['id', 'payload'],
        where: inv.isEmpty ? 'id = ?' : null,
        whereArgs: inv.isEmpty ? [id] : null,
      );
      for (final row in existing) {
        final rowId = (row['id'] ?? '').toString();
        Map? previous;
        try {
          final decoded = jsonDecode((row['payload'] ?? '{}').toString());
          if (decoded is Map) previous = decoded;
        } catch (_) {
          /* ignore malformed local payloads */
        }
        if (previous == null) continue;
        final rowInv =
            (previous['invoiceNumber'] ?? previous['orderNumber'] ?? '')
                .toString()
                .trim()
                .toLowerCase();
        if (rowId != id && (inv.isEmpty || rowInv != inv)) continue;
        // The cloud payload may omit the device's deal references.
        if (previous['deals'] is List &&
            (payload['deals'] is! List || (payload['deals'] as List).isEmpty)) {
          payload['deals'] = previous['deals'];
        }
        if (rowId != id) {
          await txn.delete('local_sales', where: 'id = ?', whereArgs: [rowId]);
        }
      }
      await txn.insert('local_sales', {
        'id': id,
        'payload': jsonEncode(payload),
        'status': 'synced',
        'created_at': createdAt,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  Future<List<Map<String, dynamic>>> listAllLocalSales() async {
    if (!isOpen) return const [];
    final rows = await _db!.query('local_sales', orderBy: 'created_at DESC');
    return rows.map((row) {
      Map<String, dynamic> sale = {};
      try {
        final decoded = jsonDecode((row['payload'] ?? '{}').toString());
        if (decoded is Map) sale = Map<String, dynamic>.from(decoded);
      } catch (_) {
        /* ignore */
      }
      final id = (row['id'] ?? '').toString();
      return {
        ...sale,
        'id': id,
        'createdAt': sale['createdAt'] ?? row['created_at'],
        'syncStatus': row['status'],
      };
    }).toList();
  }

  Future<void> markLocalSaleSynced(String id) async {
    if (!isOpen || id.trim().isEmpty) return;
    await _db!.update(
      'local_sales',
      {'status': 'synced'},
      where: 'id = ?',
      whereArgs: [id.trim()],
    );
  }

  Future<void> deleteLocalSale(String id) async {
    if (!isOpen || id.trim().isEmpty) return;
    await _db!.delete('local_sales', where: 'id = ?', whereArgs: [id.trim()]);
  }

  /// Deletes every row in local_sales history.
  Future<int> deleteAllLocalSales() async {
    if (!isOpen) return 0;
    return _db!.delete('local_sales');
  }

  /// Hard-clear catalog tables so a menu can be reseeded cleanly.
  Future<Map<String, int>> clearCatalog() async {
    if (!isOpen) {
      return const {'products': 0, 'categories': 0, 'subcategories': 0};
    }
    final products = await _db!.delete('products');
    final categories = await _db!.delete('categories');
    final subcategories = await _db!.delete('subcategories');
    debugPrint(
      '[MasterSqliteDb] clearCatalog products=$products '
      'categories=$categories subcategories=$subcategories',
    );
    return {
      'products': products,
      'categories': categories,
      'subcategories': subcategories,
    };
  }

  Future<void> deleteProductsByIds(Iterable<String> ids) async {
    if (!isOpen) return;
    final list = ids.where((id) => id.trim().isNotEmpty).toList();
    for (var i = 0; i < list.length; i += 200) {
      final chunk = list.skip(i).take(200).toList();
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db!.delete(
        'products',
        where: 'id IN ($placeholders)',
        whereArgs: chunk,
      );
    }
  }

  /// After cloud pull/live seed, drop local `mj-*` rows that already exist as
  /// cloud UUIDs with the same SKU or name — prevents 89+89 = 178 duplicates.
  /// Returns map of removedLocalId → keptCloudId for remapping sale queues.
  Future<Map<String, String>> dedupeMjAgainstCloudCatalog() async {
    if (!isOpen) return const {};
    final idMap = <String, String>{};

    final prodRows = await _db!.query(
      'products',
      columns: ['id', 'sku', 'name'],
      where: 'is_deleted = 0',
    );
    final bySku = <String, List<Map<String, Object?>>>{};
    final byName = <String, List<Map<String, Object?>>>{};
    for (final r in prodRows) {
      final sku = (r['sku'] ?? '').toString().trim().toUpperCase();
      final name = (r['name'] ?? '').toString().trim().toLowerCase();
      if (sku.isNotEmpty) bySku.putIfAbsent(sku, () => []).add(r);
      if (name.isNotEmpty) byName.putIfAbsent(name, () => []).add(r);
    }

    bool isMj(String id) =>
        id.startsWith('mj-prod-') || id.startsWith('mj-cat-');

    String? preferKeep(List<Map<String, Object?>> group) {
      if (group.length < 2) return null;
      final cloud = group
          .map((r) => (r['id'] ?? '').toString())
          .where((id) => id.isNotEmpty && !isMj(id))
          .toList();
      if (cloud.isEmpty) return null;
      return cloud.first;
    }

    final removeProd = <String>{};
    void collectDupes(Map<String, List<Map<String, Object?>>> groups) {
      for (final group in groups.values) {
        final keep = preferKeep(group);
        if (keep == null) continue;
        for (final r in group) {
          final id = (r['id'] ?? '').toString();
          if (id.isEmpty || id == keep || !isMj(id)) continue;
          removeProd.add(id);
          idMap[id] = keep;
        }
      }
    }

    collectDupes(bySku);
    collectDupes(byName);
    if (removeProd.isNotEmpty) {
      await deleteProductsByIds(removeProd);
      debugPrint(
        '[MasterSqliteDb] deduped ${removeProd.length} local MJ products '
        'against cloud catalog',
      );
    }

    final catRows = await _db!.query(
      'categories',
      columns: ['id', 'name', 'parent_id'],
      where: 'is_deleted = 0',
    );
    final catByName = <String, List<Map<String, Object?>>>{};
    for (final r in catRows) {
      final parent = (r['parent_id'] ?? '').toString();
      if (parent.isNotEmpty) continue;
      final name = (r['name'] ?? '').toString().trim().toLowerCase();
      if (name.isEmpty) continue;
      catByName.putIfAbsent(name, () => []).add(r);
    }
    final removeCat = <String>{};
    for (final group in catByName.values) {
      final keep = preferKeep(group);
      if (keep == null) continue;
      for (final r in group) {
        final id = (r['id'] ?? '').toString();
        if (id.isEmpty || id == keep || !isMj(id)) continue;
        removeCat.add(id);
        idMap[id] = keep;
      }
    }
    if (removeCat.isNotEmpty) {
      await deleteCategoriesByIds(removeCat);
      debugPrint(
        '[MasterSqliteDb] deduped ${removeCat.length} local MJ categories '
        'against cloud catalog',
      );
    }

    return idMap;
  }

  Future<void> deleteCategoriesByIds(Iterable<String> ids) async {
    if (!isOpen) return;
    final list = ids.where((id) => id.trim().isNotEmpty).toList();
    for (var i = 0; i < list.length; i += 200) {
      final chunk = list.skip(i).take(200).toList();
      final placeholders = List.filled(chunk.length, '?').join(', ');
      await _db!.delete(
        'categories',
        where: 'id IN ($placeholders)',
        whereArgs: chunk,
      );
    }
  }

  /// Deletes local_sales created on/after [since] (ISO stored in created_at).
  Future<int> deleteLocalSalesSince(DateTime since) async {
    if (!isOpen) return 0;
    return _db!.delete(
      'local_sales',
      where: 'created_at >= ?',
      whereArgs: [since.toIso8601String()],
    );
  }

  /// Fix products where location overlay zeroed `stock_quantity` but
  /// `companyStock` in raw_json still has inventory.
  Future<int> repairStockFromCompanyField() async {
    if (!isOpen) return 0;
    final rows = await _db!.query(
      'products',
      columns: ['id', 'stock_quantity', 'raw_json'],
      where:
          'is_deleted = 0 AND (stock_quantity IS NULL OR stock_quantity <= 0)',
    );
    if (rows.isEmpty) return 0;
    final batch = _db!.batch();
    var fixed = 0;
    for (final row in rows) {
      Map<String, dynamic> map = {};
      try {
        final decoded = jsonDecode((row['raw_json'] ?? '{}').toString());
        if (decoded is Map) map = Map<String, dynamic>.from(decoded);
      } catch (_) {
        continue;
      }
      final best = parseStockOf(map);
      if (best <= 0) continue;
      map['currentStock'] = best;
      map['availableStock'] = best;
      map['stockQuantity'] = best;
      map['quantity'] = best;
      batch.update(
        'products',
        {'stock_quantity': best, 'raw_json': jsonEncode(map)},
        where: 'id = ?',
        whereArgs: [(row['id'] ?? '').toString()],
      );
      fixed += 1;
    }
    if (fixed > 0) await batch.commit(noResult: true);
    debugPrint(
      '[MasterSqliteDb] repaired stock from companyStock on $fixed products',
    );
    return fixed;
  }
}
