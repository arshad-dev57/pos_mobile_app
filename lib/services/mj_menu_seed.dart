import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/auth_controller.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../models/pos_deal.dart';
import 'master_sync_service.dart';
import 'pos_data_service.dart';

/// One-shot / idempotent import of MJ Restaurant Hot & Spicy BBQ menu (PDF).
/// Categories + products + composite [PosDeal]s for the active company.
class MjMenuSeed {
  MjMenuSeed._();

  static const _menuPrefsPrefix = 'mj_menu_seeded_v2_';
  static const _dealsPrefsPrefix = 'mj_deals_seeded_v1_';
  /// One-time wipe of mixed/old catalog before clean PDF seed.
  static const _factoryResetPrefix = 'mj_factory_reset_v3_';
  /// Explicit Settings opt-in to keep / load MJ PDF menu for this company.
  static const _optInPrefix = 'mj_menu_opt_in_v1_';
  static const _undoAutoPrefix = 'mj_undo_auto_seed_v1_';

  /// True when this company loaded MJ menu (local inventory — skip cloud catalog).
  static Future<bool> isOptedIn([String? companyId]) async {
    var id = (companyId ?? '').trim();
    if (id.isEmpty) {
      final auth = AuthController.instance;
      id = auth.resolveCompanyId(auth.session?.user, auth.session);
    }
    if (id.isEmpty) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('$_optInPrefix$id') == true;
  }

  static const _categories = <String>[
    'Beef Rolls',
    'Chicken Rolls',
    'Tikka',
    'BBQ',
    'Special Curry',
    'Fish & Soups',
    'Drinks',
    'Tandoor',
  ];

  /// name → price (PKR). Matches MJ menu PDF naming.
  static const _menu = <String, List<(String, int)>>{
    'Beef Rolls': [
      ('Beef Roll', 250),
      ('Beef Roll Jumbo', 400),
      ('Beef Kabab Roll Jumbo', 380),
      ('Beef Bihari Roll', 250),
      ('Beef Mayo Roll', 280),
      ('Beef Kabab Mayo Roll (J)', 380),
      ('Beef Gola Kabab Roll', 240),
      ('Beef Spicy Roll', 430),
      ('Beef Gola Mayo Roll', 250),
      ('Beef Bihari Jumbo Roll', 450),
      ('Beef Cheese Roll', 300),
      ('Beef Cheese Roll Jumbo', 500),
      ('Beef Seekh Kabab Roll', 200),
      ('Beef Seekh Cheese Roll', 250),
      ('Beef Seekh Mayo Roll', 230),
    ],
    'Chicken Rolls': [
      ('Chicken Roll', 250),
      ('Chicken Chatni Roll', 230),
      ('Chicken Mayo Roll', 250),
      ('Chicken Cheese Roll', 280),
      ('Chicken Crispy Roll', 350),
      ('Chicken Bihari Roll', 250),
      ('Chicken Malai Boti Roll', 280),
      ('Chicken Malai Cheese Roll', 330),
      ('Chicken Mayo Cheese Roll', 330),
      ('Chicken Chatni Roll Jumbo', 350),
      ('Chicken Mayo Roll Jumbo', 350),
      ('Chicken Mayo Cheese Roll (J)', 380),
      ('Chicken Malai Boti Roll (J)', 380),
      ('Chicken Malai Boti Cheese (J)', 430),
      ('Chicken Reshmi Kabab Roll', 200),
      ('Chicken Reshmi Kabab Mayo Roll', 230),
      ('Chicken Reshmi Kabab Cheese Roll', 260),
      ('Chicken Reshmi Kabab Roll (J)', 260),
      ('Chicken Reshmi Kabab Mayo Roll (J)', 280),
      ('Chicken Reshmi Kabab Cheese Roll (J)', 330),
    ],
    'Tikka': [
      ('Tikka Chest', 450),
      ('Tikka Leg', 400),
      ('Malai Cheese Tikka Chest', 600),
      ('Malai Cheese Tikka Leg', 550),
      ('Chicken Cheese Tikka Chest', 500),
      ('Chicken Cheese Tikka Leg', 450),
      ('Bihari Tikka Chest', 480),
      ('Bihari Tikka Leg', 450),
      ('Malai Tikka Chest', 550),
      ('Malai Tikka Leg', 500),
      ('Balochi Tikka BBQ', 550),
    ],
    'BBQ': [
      ('Chicken Boti', 620),
      ('Chicken Bihari Boti', 650),
      ('Chicken Reshmi Kabab', 500),
      ('Chicken Gola Kabab', 500),
      ('Chicken Malai Boti', 650),
      ('Chicken Cheese Boti', 700),
      ('Chicken Chatk Boti', 700),
      ('Chicken Shashlik Boti', 700),
      ('Beef Bihari Boti', 650),
      ('Beef Seekh Kabab', 600),
      ('Beef Dhaga Kabab', 600),
      ('Beef Gola Kabab', 600),
    ],
    'Special Curry': [
      ('Chicken Biryani', 250),
      ('Chicken Pulao', 250),
      ('Chicken Fry', 300),
      ('Allo Qeema', 250),
      ('Mix Sabzi', 170),
      ('Daal', 170),
      ('Daal Mash', 200),
      ('Chicken Nihari', 300),
      ('Chicken Qorma', 300),
      ('Kari Pakora', 250),
      ('Paya', 400),
      ('Anda Chana', 200),
      ('Chana Salan', 170),
      ('Anda Ghotala', 200),
    ],
    'Fish & Soups': [
      ('Grilled Fish 1kg', 2500),
      ('Grilled Fish Half Kg', 1250),
      ('Chicken Corn Soup', 150),
      ('Chicken Corn Soup Egg', 200),
    ],
    'Drinks': [
      ('345ml Cold Drink', 80),
      ('500ml Cold Drink', 100),
      ('1 Litre Cold Drink', 150),
      ('1.5 Litre Cold Drink', 200),
    ],
    'Tandoor': [
      ('Roti Nan', 25),
      ('Dodh Wali Nan', 60),
      ('Chapati', 20),
      ('Shermal', 80),
      ('Taftan', 80),
      ('Kulcha', 60),
      ('Paratha', 60),
      ('Puri Paratha (S)', 60),
      ('Puri Paratha (L)', 120),
    ],
  };

  /// PDF deal lines: (number, displayName, pricePkr, components).
  /// Component = (product name as on menu / alias, qty).
  static const _dealRecipes =
      <(String, String, int, List<(String, double)>)>[
    (
      '1',
      'Deal 1',
      1100,
      [
        ('Tikka Chest', 1),
        ('Beef Seekh Kabab', 1),
        ('Chicken Roll', 1),
        ('Paratha', 1),
        ('1 Litre Cold Drink', 1),
      ],
    ),
    (
      '2',
      'Deal 2',
      750,
      [
        ('Tikka Leg', 1),
        ('Chicken Roll', 1),
        ('Paratha', 1),
        ('345ml Cold Drink', 1),
      ],
    ),
    (
      '3',
      'Deal 3',
      1300,
      [
        ('Tikka Chest', 1),
        ('Tikka Leg', 1),
        ('Beef Roll', 1),
        ('Chapati', 2),
        ('Paratha', 1),
        ('1 Litre Cold Drink', 1),
      ],
    ),
    (
      '4',
      'Deal 4',
      950,
      [
        ('Beef Seekh Kabab', 1),
        ('Chicken Reshmi Kabab', 1),
        ('Chicken Malai Boti', 1),
        ('Paratha', 1),
        ('500ml Cold Drink', 1),
      ],
    ),
    (
      '5',
      'Deal 5',
      700,
      [
        ('Chicken Roll', 2),
        ('Beef Seekh Kabab Roll', 1),
        ('500ml Cold Drink', 1),
      ],
    ),
    (
      '6',
      'Deal 6',
      2600,
      [
        ('Tikka Chest', 1),
        ('Chicken Malai Boti', 1),
        ('Beef Seekh Kabab', 1),
        ('Beef Bihari Boti', 1),
        ('Chapati', 3),
        ('Paratha', 2),
        ('1.5 Litre Cold Drink', 1),
      ],
    ),
    (
      'MP-H',
      'Mix Platter Half',
      1700,
      [
        ('Chicken Boti', 1),
        ('Chicken Malai Boti', 1),
        ('Chicken Reshmi Kabab', 1),
        ('Beef Bihari Boti', 1),
        ('Beef Seekh Kabab', 1),
        ('Paratha', 2),
        ('1.5 Litre Cold Drink', 1),
      ],
    ),
    (
      'MP-F',
      'Mix Platter Full',
      3400,
      [
        ('Chicken Boti', 2),
        ('Chicken Malai Boti', 2),
        ('Chicken Reshmi Kabab', 2),
        ('Beef Bihari Boti', 2),
        ('Beef Seekh Kabab', 2),
        ('Paratha', 4),
        ('1.5 Litre Cold Drink', 2),
      ],
    ),
  ];

  /// Legacy retail flat "deal products" (pre-composite).
  static const _legacyDealNames = <String>{
    'deal 1',
    'deal 2',
    'deal 3',
    'deal 4',
    'deal 5',
    'deal 6',
    'mix platter half',
    'mix platter full',
  };

  /// Short PDF names → catalog product names.
  static const _aliases = <String, String>{
    'seekh kabab': 'Beef Seekh Kabab',
    'reshmi kabab': 'Chicken Reshmi Kabab',
    'malai boti': 'Chicken Malai Boti',
    'chicken roll': 'Chicken Roll',
    'seekh kabab roll': 'Beef Seekh Kabab Roll',
    'beef roll': 'Beef Roll',
    'tikka chest': 'Tikka Chest',
    'tikka leg': 'Tikka Leg',
    'paratha': 'Paratha',
    'chapati': 'Chapati',
    'cold drink': '1 Litre Cold Drink',
    '1 litre cold drink': '1 Litre Cold Drink',
    '1 liter cold drink': '1 Litre Cold Drink',
    '500ml cold drink': '500ml Cold Drink',
    '500 ml cold drink': '500ml Cold Drink',
    '345ml cold drink': '345ml Cold Drink',
    '345 ml cold drink': '345ml Cold Drink',
    '1.5 litre cold drink': '1.5 Litre Cold Drink',
    '1.5 liter cold drink': '1.5 Litre Cold Drink',
    '1.5 litre coldrink': '1.5 Litre Cold Drink',
    'chicker roll': 'Chicken Roll',
    'cold rink': '500ml Cold Drink',
  };

  static bool isLegacyDealProduct(Map<String, dynamic> product) {
    final name = (product['name'] ?? '').toString().trim().toLowerCase();
    final category = (product['categoryName'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final sku = (product['sku'] ?? '').toString();
    if (_legacyDealNames.contains(name)) return true;
    if (category == 'deals' && sku.startsWith('MJ-')) return true;
    return false;
  }

  static String _norm(String name) =>
      name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String _slug(String name) => _norm(name)
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');

  static String resolveMenuName(String raw) {
    final n = _norm(raw);
    final aliased = _aliases[n];
    if (aliased != null) return aliased;
    return raw.trim();
  }

  static Future<void> _waitForSyncIdle() async {
    final sync = MasterSyncService.instance;
    for (var i = 0; i < 90 && sync.isSyncing; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
  }

  /// Wipe local catalog / deals then seed MJ PDF menu on this device only.
  /// Categories + MENU_ITEM products + deals — no cloud push.
  static Future<void> factoryResetAndSeed({bool wipeSales = true}) async {
    final auth = AuthController.instance;
    final companyId = auth.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return;

    await _waitForSyncIdle();

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_menuPrefsPrefix$companyId');
    await prefs.remove('$_dealsPrefsPrefix$companyId');
    await prefs.remove('mj_menu_seeded_v1_$companyId');

    try {
      await MasterSqliteDb.instance.clearCatalog();
    } catch (err) {
      debugPrint('[MjMenuSeed] clearCatalog failed: $err');
    }

    try {
      await LocalDb.instance.saveDeals(const []);
      await LocalDb.instance.saveProductsCache(const []);
      await LocalDb.instance.saveCategoriesCache(const []);
    } catch (err) {
      debugPrint('[MjMenuSeed] clear caches/deals failed: $err');
    }

    if (wipeSales) {
      try {
        await PosDataService.instance.wipeLocalSales(todayOnly: false);
      } catch (err) {
        debugPrint('[MjMenuSeed] wipe sales failed: $err');
      }
    }

    await _ensureMenu(companyId, auth.isRestaurantPos);
    await _purgeForeignCatalog();
    // Deals are always LocalDb-only (deals.json) — never cloud.
    await prefs.remove('$_dealsPrefsPrefix$companyId');
    await _ensureDeals(companyId);
    await prefs.setBool('$_factoryResetPrefix$companyId', true);
    await prefs.setBool('$_optInPrefix$companyId', true);
    await prefs.setBool('$_undoAutoPrefix$companyId', true);
    debugPrint(
      '[MjMenuSeed] LOCAL PDF seed complete for $companyId '
      '(categories + menu items + deals)',
    );
  }

  static Set<String> get _allowedProductNames {
    final names = <String>{};
    for (final entry in _menu.entries) {
      for (final item in entry.value) {
        names.add(_norm(item.$1));
      }
    }
    return names;
  }

  static Set<String> get _allowedCategoryNames => {
        for (final name in _categories) _norm(name),
      };

  /// Drop catalog rows that are not part of the PDF menu (stops cloud re-import junk).
  static Future<void> _purgeForeignCatalog() async {
    if (!MasterSqliteDb.instance.isOpen) return;
    final allowedProducts = _allowedProductNames;
    final allowedCats = _allowedCategoryNames;

    final products = await PosDataService.instance.loadProducts(limit: 5000);
    final removeProductIds = <String>[];
    for (final p in products) {
      final id = (p['id'] ?? p['_id'] ?? '').toString();
      final name = _norm((p['name'] ?? '').toString());
      if (id.isEmpty) continue;
      if (!allowedProducts.contains(name) || isLegacyDealProduct(p)) {
        removeProductIds.add(id);
      }
    }
    if (removeProductIds.isNotEmpty) {
      await MasterSqliteDb.instance.deleteProductsByIds(removeProductIds);
      debugPrint(
        '[MjMenuSeed] purged ${removeProductIds.length} non-PDF products',
      );
    }

    final cats = await PosDataService.instance.loadCategories();
    final removeCatIds = <String>[];
    for (final c in cats) {
      final id = (c['id'] ?? c['_id'] ?? '').toString();
      final name = _norm((c['name'] ?? '').toString());
      final parent = (c['parentId'] ?? '').toString();
      if (id.isEmpty || parent.isNotEmpty) continue;
      if (allowedCats.contains(name)) continue;
      removeCatIds.add(id);
    }
    if (removeCatIds.isNotEmpty) {
      await MasterSqliteDb.instance.deleteCategoriesByIds(removeCatIds);
      debugPrint('[MjMenuSeed] purged ${removeCatIds.length} non-PDF categories');
    }
  }

  /// No auto-seed on splash/login. If company never opted into MJ, drop only
  /// leftover `mj-*` local rows (never wipe sales / full catalog on boot).
  static Future<void> ensureSeeded() async {
    final auth = AuthController.instance;
    final companyId = auth.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return;

    final prefs = await SharedPreferences.getInstance();
    final optedIn = prefs.getBool('$_optInPrefix$companyId') == true;
    if (optedIn) return;

    if (!MasterSqliteDb.instance.isOpen) return;
    try {
      final products = await PosDataService.instance.loadProducts(limit: 500);
      final cats = await PosDataService.instance.loadCategories();
      final removeProd = <String>[];
      for (final p in products) {
        final id = (p['id'] ?? '').toString();
        if (id.startsWith('mj-prod-')) removeProd.add(id);
      }
      final removeCat = <String>[];
      for (final c in cats) {
        final id = (c['id'] ?? '').toString();
        if (id.startsWith('mj-cat-')) removeCat.add(id);
      }
      if (removeProd.isEmpty && removeCat.isEmpty) return;
      debugPrint(
        '[MjMenuSeed] splash cleanup — drop ${removeProd.length} mj products, '
        '${removeCat.length} mj categories (no sales wipe)',
      );
      if (removeProd.isNotEmpty) {
        await MasterSqliteDb.instance.deleteProductsByIds(removeProd);
      }
      if (removeCat.isNotEmpty) {
        await MasterSqliteDb.instance.deleteCategoriesByIds(removeCat);
      }
      await prefs.remove('$_menuPrefsPrefix$companyId');
      await prefs.remove('$_dealsPrefsPrefix$companyId');
    } catch (err) {
      debugPrint('[MjMenuSeed] ensureSeeded cleanup skipped: $err');
    }
  }

  /// Wipe local categories / products / deals / sales without seeding anything.
  /// Soft-deletes + push so accidental cloud catalog is removed too when possible.
  static Future<void> clearLocalCatalogOnly({bool wipeSales = true}) async {
    final auth = AuthController.instance;
    final companyId = auth.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return;

    await _waitForSyncIdle();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_menuPrefsPrefix$companyId');
    await prefs.remove('$_dealsPrefsPrefix$companyId');
    await prefs.remove('mj_menu_seeded_v1_$companyId');
    await prefs.remove('$_optInPrefix$companyId');
    // Prevent any old auto-reset path from re-seeding this company.
    await prefs.setBool('$_factoryResetPrefix$companyId', true);

    try {
      final products = await PosDataService.instance.loadProducts(limit: 5000);
      for (final p in products) {
        final id = (p['id'] ?? p['_id'] ?? '').toString();
        if (id.isNotEmpty) {
          await MasterSqliteDb.instance.markProductDeleted(id);
        }
      }
      final cats = await PosDataService.instance.loadCategories();
      for (final c in cats) {
        final id = (c['id'] ?? c['_id'] ?? '').toString();
        final parent = (c['parentId'] ?? '').toString();
        if (id.isNotEmpty && parent.isEmpty) {
          await MasterSqliteDb.instance.markCategoryDeleted(id);
        }
      }
      // Do not push catalog deletes — inventory stays local-only.
    } catch (err) {
      debugPrint('[MjMenuSeed] soft-delete failed: $err');
    }

    try {
      await MasterSqliteDb.instance.clearCatalog();
    } catch (err) {
      debugPrint('[MjMenuSeed] clearCatalog failed: $err');
    }
    try {
      await LocalDb.instance.saveDeals(const []);
      await LocalDb.instance.saveProductsCache(const []);
      await LocalDb.instance.saveCategoriesCache(const []);
    } catch (err) {
      debugPrint('[MjMenuSeed] clear caches/deals failed: $err');
    }
    if (wipeSales) {
      try {
        await PosDataService.instance.wipeLocalSales(todayOnly: false);
      } catch (err) {
        debugPrint('[MjMenuSeed] wipe sales failed: $err');
      }
    }
    debugPrint('[MjMenuSeed] local catalog cleared for $companyId (no seed)');
  }

  /// Local-only menu write — never PENDING, never cloud push.
  /// All MJ items are MENU_ITEM (made to order) with categories for New Order.
  static Future<void> _ensureMenu(String companyId, bool isRestaurant) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_menuPrefsPrefix$companyId';
    final already = prefs.getBool(key) == true;

    final existingCats = await PosDataService.instance.loadCategories();
    final catIds = <String, String>{};
    for (final c in existingCats) {
      final name = (c['name'] ?? '').toString().trim();
      final id = (c['id'] ?? c['_id'] ?? '').toString();
      final parent = (c['parentId'] ?? '').toString();
      if (name.isEmpty || id.isEmpty || parent.isNotEmpty) continue;
      catIds[name] = id;
    }

    // Stable ids (slug / SKU) so re-seed + re-push upserts the same cloud row
    // instead of creating duplicates.
    final newCats = <Map<String, dynamic>>[];
    for (var i = 0; i < _categories.length; i++) {
      final name = _categories[i];
      if (catIds.containsKey(name)) continue;
      final id = 'mj-cat-${_slug(name)}';
      catIds[name] = id;
      newCats.add({
        'id': id,
        'syncId': id,
        'name': name,
        'sortOrder': i,
        'isActive': true,
        'isDeleted': false,
        // LOCAL = device inventory only (never pushed via Push to Cloud).
        'syncStatus': 'LOCAL',
        'updatedAt': DateTime.now().toIso8601String(),
      });
    }
    if (newCats.isNotEmpty) {
      await MasterSqliteDb.instance.upsertCategories(newCats);
    }

    // Index existing products by normalized name (first wins).
    final byName = <String, String>{};
    const page = 400;
    for (var offset = 0; ; offset += page) {
      final rows = await PosDataService.instance.loadProducts(
        limit: page,
        offset: offset,
      );
      for (final p in rows) {
        final id = (p['id'] ?? p['_id'] ?? '').toString();
        final name = (p['name'] ?? '').toString().trim();
        if (id.isEmpty || name.isEmpty) continue;
        byName.putIfAbsent(_norm(name), () => id);
      }
      if (rows.length < page) break;
    }

    var created = 0;
    // Fixed SKU index from PDF order (MJ-001…) — independent of existing rows.
    var skuIndex = 0;
    final newProducts = <Map<String, dynamic>>[];

    void queueProduct({
      required String category,
      required String name,
      required int price,
      String unit = 'Pcs',
    }) {
      skuIndex++;
      if (byName.containsKey(_norm(name))) return;
      final catId = catIds[category] ?? '';
      final sku = 'MJ-${skuIndex.toString().padLeft(3, '0')}';
      // Stable across clear/reload so cloud push is idempotent on syncId/SKU.
      final id = 'mj-prod-$sku';
      final priceNum = price.toDouble();
      final fractional = unit.toLowerCase().contains('kg');
      // Made to order — always MENU_ITEM, no stock tracking.
      newProducts.add({
        'id': id,
        'syncId': id,
        'name': name,
        'sku': sku,
        'barcode': sku,
        'description': '',
        'productType': 'Finished Good',
        'itemType': 'MENU_ITEM',
        'showInPos': true,
        'trackInventory': false,
        'trackStock': false,
        'costPrice': priceNum,
        'sellingPrice': priceNum,
        'price': priceNum,
        'stockQuantity': 0,
        'currentStock': 0,
        'availableStock': 0,
        'minStock': 0,
        'unit': unit,
        'stockUnit': unit,
        'stockUnitName': unit,
        'salesUnit': unit,
        'salesUnitName': unit,
        'salesConversionFactor': 1,
        'allowFractionalQty': fractional,
        if (catId.isNotEmpty) 'categoryId': catId,
        'categoryName': category,
        'isActive': true,
        'isDeleted': false,
        'syncStatus': 'LOCAL',
        'updatedAt': DateTime.now().toIso8601String(),
      });
      byName[_norm(name)] = id;
      created++;
    }

    for (final entry in _menu.entries) {
      for (final item in entry.value) {
        final unit = entry.key == 'Fish & Soups' && item.$1.contains('Kg')
            ? 'Kg'
            : 'Pcs';
        queueProduct(
          category: entry.key,
          name: item.$1,
          price: item.$2,
          unit: unit,
        );
      }
    }

    if (newProducts.isNotEmpty) {
      // Batch upsert keeps categoryId for New Order sidebar filtering.
      const chunk = 80;
      for (var i = 0; i < newProducts.length; i += chunk) {
        final slice = newProducts.skip(i).take(chunk).toList();
        await MasterSqliteDb.instance.upsertProducts(slice);
      }
    }

    // Keep JSON caches in sync for offline fallback (still local-only).
    try {
      final allCats = await PosDataService.instance.loadCategories();
      await LocalDb.instance.saveCategoriesCache(allCats);
      final allProds = <Map<String, dynamic>>[];
      for (var offset = 0; ; offset += page) {
        final rows = await PosDataService.instance.loadProducts(
          limit: page,
          offset: offset,
        );
        allProds.addAll(rows);
        if (rows.length < page) break;
      }
      await LocalDb.instance.saveProductsCache(allProds);
    } catch (err) {
      debugPrint('[MjMenuSeed] local cache refresh skipped: $err');
    }

    await prefs.setBool(key, true);
    await prefs.setBool('mj_menu_seeded_v1_$companyId', true);

    debugPrint(
      '[MjMenuSeed] LOCAL menu ready — cats=${catIds.length} '
      'newProducts=$created (skipMarked=$already) — no cloud push',
    );
  }

  static Future<Map<String, String>> _productIdByName() async {
    final map = <String, String>{};
    const page = 400;
    for (var offset = 0; ; offset += page) {
      final rows = await PosDataService.instance.loadProducts(
        limit: page,
        offset: offset,
      );
      for (final p in rows) {
        if (isLegacyDealProduct(p)) continue;
        final id = (p['id'] ?? p['_id'] ?? '').toString();
        final name = (p['name'] ?? '').toString().trim();
        if (id.isEmpty || name.isEmpty) continue;
        map.putIfAbsent(_norm(name), () => id);
      }
      if (rows.length < page) break;
    }
    return map;
  }

  static Future<void> _ensureDeals(String companyId) async {
    final prefs = await SharedPreferences.getInstance();
    final key = '$_dealsPrefsPrefix$companyId';
    final existing = await LocalDb.instance.getDeals();
    if (existing.isNotEmpty && prefs.getBool(key) == true) return;

    final byName = await _productIdByName();
    final deals = <PosDeal>[];

    for (final recipe in _dealRecipes) {
      final number = recipe.$1;
      final name = recipe.$2;
      final price = recipe.$3;
      final items = <DealItem>[];
      var ok = true;
      for (final line in recipe.$4) {
        final resolved = resolveMenuName(line.$1);
        final id = byName[_norm(resolved)];
        if (id == null) {
          debugPrint(
            '[MjMenuSeed] deal "$name" missing product "${line.$1}" → $resolved',
          );
          ok = false;
          break;
        }
        items.add(DealItem(productId: id, quantity: line.$2));
      }
      if (!ok || items.isEmpty) continue;
      deals.add(
        PosDeal(
          id: 'mj-deal-$companyId-$number',
          number: number,
          name: name.startsWith('Deal ') ? '' : name,
          priceCents: price * 100,
          items: items,
        ),
      );
    }

    if (deals.isEmpty) {
      debugPrint('[MjMenuSeed] no deals built — products missing?');
      return;
    }

    // Preserve any manually created deals that aren't MJ seeds.
    final merged = <PosDeal>[
      ...deals,
      for (final d in existing)
        if (!d.id.startsWith('mj-deal-')) d,
    ];
    await LocalDb.instance.saveDeals(merged);
    await prefs.setBool(key, true);
    debugPrint('[MjMenuSeed] seeded ${deals.length} composite deals');
  }

  /// Force rebuild MJ deals from current catalog (Deals page action).
  static Future<int> reseedDealsFromMenu() async {
    final companyId = AuthController.instance.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return 0;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_dealsPrefsPrefix$companyId');
    await _ensureMenu(companyId, AuthController.instance.isRestaurantPos);
    await _ensureDeals(companyId);
    return (await LocalDb.instance.getDeals()).length;
  }

  /// Settings / Deals: wipe mixed catalog and reload PDF menu from scratch.
  static Future<void> resetMenuFromPdf() async {
    final companyId = AuthController.instance.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_factoryResetPrefix$companyId');
    await factoryResetAndSeed(wipeSales: true);
  }
}
