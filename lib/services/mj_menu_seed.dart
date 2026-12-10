import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../controllers/auth_controller.dart';
import 'pos_data_service.dart';

/// One-shot import of MJ Restaurant Hot & Spicy BBQ menu (PDF prices).
/// Sale price == cost price for every item.
class MjMenuSeed {
  MjMenuSeed._();

  static const _prefsPrefix = 'mj_menu_seeded_v1_';

  static const _categories = <String>[
    'Beef Rolls',
    'Chicken Rolls',
    'Tikka',
    'BBQ',
    'Special Curry',
    'Fish & Soups',
    'Deals',
    'Tandoor',
  ];

  /// name → price (PKR). Grouped by category index in [_categories].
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
    'Tandoor': [
      ('Roti Nan', 25),
      ('Dodh Wali Nan', 60),
      ('Chapati', 20),
      ('Shermal', 80),
      ('Taftan', 80),
      ('Kulcha', 60),
      ('Puri Paratha (S)', 60),
      ('Puri Paratha (L)', 120),
    ],
  };

  static const _deals = <(String, int, String)>[
    (
      'Deal 1',
      1100,
      '1 x Tikka Chest, 1 x Seekh Kabab, 1 x Chicken Roll, 1 x Paratha, 1 x 1 Litre Cold Drink',
    ),
    (
      'Deal 2',
      750,
      '1 x Tikka Leg, 1 x Chicken Roll, 1 x Paratha, 1 x 345ml Cold Drink',
    ),
    (
      'Deal 3',
      1300,
      '1 x Tikka Chest, 1 x Tikka Leg, 1 x Beef Roll, 2 x Chapati, 1 x Paratha, 1 x 1 Litre Cold Drink',
    ),
    (
      'Deal 4',
      950,
      '1 x Seekh Kabab, 1 x Reshmi Kabab, 1 x Malai Boti, 1 x Paratha, 1 x 500ml Cold Drink',
    ),
    (
      'Deal 5',
      700,
      '2 x Chicken Roll, 1 x Seekh Kabab Roll, 1 x 500ml Cold Drink',
    ),
    (
      'Deal 6',
      2600,
      '1 x Tikka Chest, 1 x Malai Boti, 1 x Seekh Kabab, 1 x Beef Bihari Boti, 3 x Chapati, 2 x Paratha, 1 x 1.5 Litre Cold Drink',
    ),
    (
      'Mix Platter Half',
      1700,
      '1 x Chicken Boti, 1 x Malai Boti, 1 x Reshmi Kabab, 1 x Beef Bihari Boti, 1 x Seekh Kabab, 2 x Paratha, 1 x 1.5 Litre Cold Drink',
    ),
    (
      'Mix Platter Full',
      3400,
      '1 x Chicken Boti, 1 x Malai Boti, 1 x Reshmi Kabab, 1 x Beef Bihari Boti, 1 x Seekh Kabab, 2 x Paratha, 1 x 1.5 Litre Cold Drink',
    ),
  ];

  static Future<void> ensureSeeded() async {
    final auth = AuthController.instance;
    final companyId = auth.activeCompanyId.trim();
    if (companyId.isEmpty || companyId == '_default') return;

    final prefs = await SharedPreferences.getInstance();
    final key = '$_prefsPrefix$companyId';
    if (prefs.getBool(key) == true) return;

    try {
      final existing = await PosDataService.instance.loadProducts(limit: 500);
      final hasMarker = existing.any((p) {
        final name = (p['name'] ?? '').toString().trim().toLowerCase();
        return name == 'beef roll' || name == 'deal 1';
      });
      if (hasMarker) {
        await prefs.setBool(key, true);
        return;
      }

      final isRestaurant = auth.isRestaurantPos;
      final ts = DateTime.now().millisecondsSinceEpoch;
      final catIds = <String, String>{};

      for (var i = 0; i < _categories.length; i++) {
        final name = _categories[i];
        final id = 'mj-cat-$ts-$i';
        final res = await PosDataService.instance.saveCategory({
          'id': id,
          'name': name,
          'sortOrder': i,
          'isActive': true,
        });
        if (res.success) {
          catIds[name] = id;
        } else {
          debugPrint('[MjMenuSeed] category failed: $name — ${res.message}');
        }
      }

      var productIndex = 0;
      Future<void> addProduct({
        required String category,
        required String name,
        required int price,
        String description = '',
      }) async {
        final catId = catIds[category] ?? '';
        final id = 'mj-prod-$ts-$productIndex';
        final sku = 'MJ-${(productIndex + 1).toString().padLeft(3, '0')}';
        productIndex++;
        final priceNum = price.toDouble();
        await PosDataService.instance.saveProduct({
          'id': id,
          'name': name,
          'sku': sku,
          'barcode': sku,
          'description': description,
          'productType': 'Finished Good',
          'itemType': isRestaurant ? 'MENU_ITEM' : 'READY_ITEM',
          'showInPos': true,
          'trackInventory': !isRestaurant,
          'trackStock': !isRestaurant,
          'costPrice': priceNum,
          'sellingPrice': priceNum,
          'stockQuantity': isRestaurant ? 0 : 100,
          'minStock': 0,
          'unit': 'pcs',
          'stockUnit': 'pcs',
          'stockUnitName': 'pcs',
          'salesUnit': 'pcs',
          'salesUnitName': 'pcs',
          'salesConversionFactor': 1,
          'allowFractionalQty': false,
          if (catId.isNotEmpty) 'categoryId': catId,
          'categoryName': category,
          'isActive': true,
        });
      }

      for (final entry in _menu.entries) {
        for (final item in entry.value) {
          await addProduct(
            category: entry.key,
            name: item.$1,
            price: item.$2,
          );
        }
      }

      for (final deal in _deals) {
        await addProduct(
          category: 'Deals',
          name: deal.$1,
          price: deal.$2,
          description: deal.$3,
        );
      }

      await prefs.setBool(key, true);
      debugPrint(
        '[MjMenuSeed] seeded ${catIds.length} categories, $productIndex products',
      );

      // Best-effort cloud push so other devices / Get from Cloud see the menu.
      try {
        final token = auth.session?.accessToken ?? '';
        if (token.isNotEmpty) {
          await PosDataService.instance.pushAllPendingLocalData(
            tokenOverride: token,
          );
        }
      } catch (err) {
        debugPrint('[MjMenuSeed] push skipped: $err');
      }
    } catch (err, st) {
      debugPrint('[MjMenuSeed] failed: $err\n$st');
    }
  }
}
