import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/database/master_sqlite_db.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/core/utils/product_uom.dart';
import 'package:bisonstechs_pos_mobile/models/pos_deal.dart';
import 'package:bisonstechs_pos_mobile/screens/deals_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/shift_actions.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/mj_menu_seed.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/receipt_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/barcode_scanner_page.dart';
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class SellColors {
  static const brand = Color(0xFF111111);
  static const brandDark = Color(0xFF111111);
  static const accent = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const teal = Color(0xFF2C2C2E);
  static const gold = Color(0xFFFDF196);
  static const pastelPalette = [
    Color(0xFFBCE3F7),
    Color(0xFFFDF196),
    Color(0xFFC9F2A8),
    Color(0xFFC5B9F5),
    Color(0xFFF9B994),
  ];
}

// ── Models ────────────────────────────────────────────────────────────
class PosCategory {
  final String id;
  final String name;
  final String? parentId;
  final String image;
  final IconData icon;
  const PosCategory({
    required this.id,
    required this.name,
    this.parentId,
    this.image = '',
    this.icon = Icons.folder_rounded,
  });
}

class PosProduct {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String qrCode;
  final String categoryId;
  final double price;
  final double stock;
  final bool trackStock;
  final String itemType;
  final String salesUnit;
  final bool showInPos;
  final bool allowFractionalQty;
  final String image;
  final IconData icon;
  final Map<String, dynamic> raw;
  const PosProduct({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode = '',
    this.qrCode = '',
    required this.categoryId,
    required this.price,
    this.stock = 0,
    this.trackStock = true,
    this.itemType = 'READY_ITEM',
    this.salesUnit = 'Pcs',
    this.showInPos = true,
    this.allowFractionalQty = false,
    this.image = '',
    this.icon = Icons.inventory_2_outlined,
    this.raw = const {},
  });

  bool get isMenuItem => itemType.toUpperCase() == 'MENU_ITEM';
  bool get isIngredient => itemType.toUpperCase() == 'INGREDIENT';
}

class CartLine {
  final String id;
  final String productId;
  final String name;
  final String? sku;
  double qty;
  double unitPrice;
  double discountPct;
  String unitName;
  final Map<String, dynamic>? productRaw;
  final DealSaleReference? deal;
  final double? fixedTotal;

  CartLine({
    required this.id,
    required this.productId,
    required this.name,
    this.sku,
    required this.qty,
    required this.unitPrice,
    this.discountPct = 0,
    this.unitName = 'Pcs',
    this.productRaw,
    this.deal,
    this.fixedTotal,
  });

  double get lineGross => qty * unitPrice;
  double get lineTotal => fixedTotal ?? lineGross * (1 - discountPct / 100);
}

// ── Dummy catalog ─────────────────────────────────────────────────────
const _categories = <PosCategory>[];

const _products = <PosProduct>[];

String _pkr(double v) => 'PKR ${v.toStringAsFixed(2)}';

/// Round to paisa (2dp) so cash tender checks don't fail on float noise.
double _money(double v) => (v * 100).round() / 100;

// ── Sell Screen ───────────────────────────────────────────────────────
class SellScreen extends StatefulWidget {
  /// When true, screen is embedded inside PosHomePage (no extra Scaffold chrome).
  final bool embedded;
  const SellScreen({super.key, this.embedded = true});

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen>
    with SingleTickerProviderStateMixin {
  final _searchCtrl = TextEditingController();
  final _scanCtrl = TextEditingController();
  final _customerCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customPriceCtrl = TextEditingController();
  final _customQtyCtrl = TextEditingController(text: '1');
  final _discountCtrl = TextEditingController(text: '0');
  final _tableCtrl = TextEditingController(text: '1');
  final _orderNotesCtrl = TextEditingController();
  final Map<String, TextEditingController> _linePriceCtrls = {};

  late TabController _mobileTab;

  static const _dealsCategoryId = '@local-deals';
  String? _categoryId; // null = All products
  bool get _showDeals => _categoryId == _dealsCategoryId;
  /// Show Deals in category sidebar whenever deals exist (any POS mode).
  bool get _showDealsNav => _deals.isNotEmpty;
  List<PosDeal> _deals = const [];
  Map<String, Map<String, dynamic>> _dealProducts = const {};
  bool _loadingDeals = false;
  bool _dealLoadFailed = false;
  bool _addingDeal = false;
  int _dealGroupSequence = 0;
  String _search = '';
  String _scanStatus = 'Scanner ready — barcode scan karein';
  bool _scanOk = true;
  final String _orderType = 'dine_in';
  bool _sendingKitchen = false;

  bool get _isRestaurant => AuthController.instance.isRestaurantPos;

  final List<CartLine> _cart = [];
  List<PosCategory> _liveCategories = List.of(_categories);
  List<PosProduct> _liveProducts = List.of(_products);
  final _productScrollCtrl = ScrollController();
  Timer? _searchDebounce;
  bool _loadingProducts = false;
  bool _loadingMoreProducts = false;
  bool _hasMoreProducts = true;
  String? _customerName;
  String _discountMode = 'pct'; // pct | amount

  @override
  void initState() {
    super.initState();
    _mobileTab = TabController(length: 2, vsync: this);
    _productScrollCtrl.addListener(_onProductScroll);
    MasterSyncService.instance.addListener(_onSyncChanged);
    _searchCtrl.addListener(() {
      final next = _searchCtrl.text.trim().toLowerCase();
      if (next == _search) return;
      setState(() => _search = next);
      _searchDebounce?.cancel();
      _searchDebounce = Timer(const Duration(milliseconds: 180), () {
        if (mounted && !_showDeals) _loadVisibleProducts(reset: true);
      });
    });
    _loadCatalog();
    final recall = HeldStore.pendingRecall;
    if (recall != null) {
      HeldStore.pendingRecall = null;
      for (final item in recall) {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}-${_cart.length}',
            productId: item.productId ?? item.sku,
            name: item.name,
            sku: item.sku.isEmpty ? null : item.sku,
            qty: item.qty,
            unitPrice: item.unitPrice,
            discountPct: item.discountPct,
            unitName: item.unitName,
            productRaw: item.productRaw,
            deal: item.deal,
            fixedTotal: item.fixedTotal,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    MasterSyncService.instance.removeListener(_onSyncChanged);
    _searchDebounce?.cancel();
    _productScrollCtrl.dispose();
    _mobileTab.dispose();
    _searchCtrl.dispose();
    _scanCtrl.dispose();
    _customerCtrl.dispose();
    _customNameCtrl.dispose();
    _customPriceCtrl.dispose();
    _customQtyCtrl.dispose();
    _discountCtrl.dispose();
    _tableCtrl.dispose();
    _orderNotesCtrl.dispose();
    for (final c in _linePriceCtrls.values) {
      c.dispose();
    }
    _linePriceCtrls.clear();
    super.dispose();
  }

  TextEditingController _priceCtrlFor(CartLine line) {
    final existing = _linePriceCtrls[line.id];
    if (existing != null) return existing;
    final text = line.unitPrice % 1 == 0
        ? line.unitPrice.toStringAsFixed(0)
        : line.unitPrice.toStringAsFixed(2);
    final ctrl = TextEditingController(text: text);
    _linePriceCtrls[line.id] = ctrl;
    return ctrl;
  }

  void _disposePriceCtrl(String lineId) {
    final ctrl = _linePriceCtrls.remove(lineId);
    ctrl?.dispose();
  }

  void _disposeAllPriceCtrls() {
    for (final c in _linePriceCtrls.values) {
      c.dispose();
    }
    _linePriceCtrls.clear();
  }

  void _onSyncChanged() {
    if (!mounted) return;
    // Reload only when sync finishes — mid-sync catalog has products without stock.
    if (MasterSyncService.instance.isSyncing) return;
    _loadCatalog();
  }

  void _onProductScroll() {
    if (_showDeals ||
        !_productScrollCtrl.hasClients ||
        _loadingMoreProducts ||
        !_hasMoreProducts) {
      return;
    }
    if (_productScrollCtrl.position.pixels >=
        _productScrollCtrl.position.maxScrollExtent - 300) {
      _loadVisibleProducts(reset: false);
    }
  }

  PosProduct _mapProduct(Map<String, dynamic> p, {double? stock}) {
    final itemType = (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase();
    final isMenu = itemType == 'MENU_ITEM' || itemType == 'MODIFIER';
    final salesUnit = (p['salesUnitName'] ??
            p['salesUnit'] ??
            p['unitName'] ??
            p['unit'] ??
            p['stockUnitName'] ??
            p['stockUnit'] ??
            'Pcs')
        .toString();
    return PosProduct(
      id: (p['id'] ?? p['_id'] ?? '').toString(),
      name: (p['name'] ?? 'Product').toString(),
      sku: (p['sku'] ?? '').toString(),
      barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
      qrCode: (p['qrCode'] ?? p['qr_code'] ?? '').toString(),
      categoryId: () {
        for (final key in ['subcategoryId', 'subCategoryId', 'categoryId']) {
          final v = (p[key] ?? '').toString().trim();
          if (v.isNotEmpty && v.toLowerCase() != 'null') return v;
        }
        return '';
      }(),
      price: double.tryParse('${p['sellingPrice'] ?? p['price'] ?? 0}') ?? 0,
      stock: sellableStockQty(p, stock ?? MasterSqliteDb.parseStockOf(p)),
      trackStock: isMenu
          ? false
          : (p['trackStock'] != false && p['trackInventory'] != false),
      itemType: itemType,
      salesUnit: salesUnit.isEmpty ? 'Pcs' : salesUnit,
      showInPos: p['showInPos'] != false && itemType != 'INGREDIENT',
      allowFractionalQty:
          p['allowFractionalQty'] == true ||
          isFractionalUnitName(salesUnit) ||
          isFractionalUnitName(
            (p['stockUnitName'] ?? p['stockUnit'] ?? p['unit'] ?? '')
                .toString(),
          ),
      image:
          (p['mainImage'] ??
                  p['image'] ??
                  (p['images'] is List && (p['images'] as List).isNotEmpty
                      ? (p['images'] as List).first
                      : '') ??
                  '')
              .toString(),
      raw: p,
    );
  }

  List<String>? _activeCategoryIds() {
    if (_search.isNotEmpty || _categoryId == null) return null;
    final ids = <String>{_categoryId!};
    for (final c in _liveCategories) {
      if (c.parentId == _categoryId) ids.add(c.id);
    }
    return ids.toList();
  }

  Future<void> _loadVisibleProducts({bool reset = false}) async {
    if (reset) {
      _loadingProducts = true;
    } else {
      if (_loadingMoreProducts || !_hasMoreProducts) return;
      _loadingMoreProducts = true;
    }
    if (mounted) setState(() {});

    try {
      const pageSize = 200;
      final offset = reset ? 0 : _liveProducts.length;
      final prods = await PosDataService.instance.loadProducts(
        query: _search,
        categoryIds: _activeCategoryIds(),
        limit: pageSize,
        offset: offset,
      );
      if (!mounted) return;
      final mapped = prods.map(_mapProduct).where((p) {
        if (p.id.isEmpty) return false;
        if (!_isRestaurant) return true;
        // Mirror desktop: hide ingredients / showInPos=false from New Order grid.
        if (p.isIngredient ||
            !p.showInPos ||
            MjMenuSeed.isLegacyDealProduct(p.raw)) {
          return false;
        }
        return true;
      }).toList();
      setState(() {
        if (reset) {
          _liveProducts = mapped;
        } else {
          _liveProducts = [..._liveProducts, ...mapped];
        }
        _hasMoreProducts = prods.length >= pageSize;
      });
    } catch (_) {
      // keep existing cache/fallback
    } finally {
      _loadingProducts = false;
      _loadingMoreProducts = false;
      if (mounted) setState(() {});
    }
  }

  String? _normalizeParentId(dynamic raw) {
    final p = (raw ?? '').toString().trim();
    if (p.isEmpty || p.toLowerCase() == 'null') return null;
    return p;
  }

  Future<void> _loadCatalog() async {
    try {
      final cats = await PosDataService.instance.loadCategories();
      if (!mounted) return;
      setState(() {
        if (cats.isNotEmpty) {
          _liveCategories = cats
              .map(
                (c) => PosCategory(
                  id: (c['id'] ?? c['_id'] ?? '').toString().trim(),
                  name: (c['name'] ?? 'Category').toString(),
                  parentId: _normalizeParentId(
                    c['parentId'] ?? c['parent_id'] ?? c['categoryId'],
                  ),
                  image: (c['image'] ?? c['imageUrl'] ?? '').toString(),
                ),
              )
              .where((c) => c.id.isNotEmpty)
              .toList();
        }
        // Default to first root category so products show immediately.
        if (_categoryId == null) {
          final roots = _rootCats;
          if (roots.isNotEmpty) _categoryId = roots.first.id;
        }
      });
      // Prefetch deals so the sidebar can show the Deals category tile.
      await _loadDeals();
      if (_showDeals) {
        // already loaded
      } else {
        await _loadVisibleProducts(reset: true);
      }
    } catch (_) {
      // keep existing cache/fallback
    }
  }

  // ── Derived ─────────────────────────────────────────────────────────
  List<PosCategory> get _rootCats => _liveCategories
      .where(
        (c) =>
            c.parentId == null &&
            c.name.trim().toLowerCase() != 'deals',
      )
      .toList();

  List<PosCategory> _childrenOf(String parentId) =>
      _liveCategories.where((c) => c.parentId == parentId).toList();

  PosCategory? get _currentCat {
    if (_categoryId == null) return null;
    try {
      return _liveCategories.firstWhere((c) => c.id == _categoryId);
    } catch (_) {
      return null;
    }
  }

  // Parent (top-level) category of current selection
  PosCategory? get _topCat {
    final c = _currentCat;
    if (c == null) return null;
    if (c.parentId != null) {
      try {
        return _liveCategories.firstWhere((x) => x.id == c.parentId);
      } catch (_) {
        return c;
      }
    }
    return c;
  }

  List<PosProduct> get _visibleProducts => _liveProducts;

  int get _itemCount => _cart.fold(0, (s, l) => s + l.qty.round());
  double get _subtotal =>
      _money(_cart.fold(0.0, (s, l) => s + l.lineTotal));

  double get _orderDiscount {
    final raw = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    if (_discountMode == 'pct') {
      return _money((_subtotal * raw / 100).clamp(0, _subtotal));
    }
    return _money(raw.clamp(0, _subtotal));
  }

  double get _grandTotal =>
      _money((_subtotal - _orderDiscount).clamp(0, double.infinity));

  // ── Cart ops ────────────────────────────────────────────────────────
  void _openCategory(String id) {
    setState(() => _categoryId = id);
    if (_showDeals) {
      _loadDeals();
    } else {
      _loadVisibleProducts(reset: true);
    }
  }

  Future<void> _loadDeals() async {
    if (_loadingDeals) return;
    setState(() {
      _loadingDeals = true;
      _dealLoadFailed = false;
    });
    try {
      final deals = await LocalDb.instance.getDeals();
      final products = await MasterSqliteDb.instance.getProductsById({
        for (final deal in deals)
          for (final item in deal.items) item.productId,
      });
      if (!mounted) return;
      setState(() {
        _deals = deals;
        _dealProducts = products;
      });
    } catch (err) {
      debugPrint('[Deals] load failed: $err');
      _dealLoadFailed = true;
    } finally {
      if (mounted) setState(() => _loadingDeals = false);
    }
  }

  Future<void> _manageDeals() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const DealsScreen()));
    if (mounted) await _loadDeals();
  }

  double _totalCartQty(String productId, {CartLine? excluding}) => _cart
      .where((line) => line.productId == productId && line != excluding)
      .fold(0.0, (total, line) => total + line.qty);

  Future<void> _addDeal(PosDeal deal) async {
    if (_addingDeal) return;
    setState(() => _addingDeal = true);
    try {
      final catalog = await MasterSqliteDb.instance.getProductsById(
        deal.items.map((item) => item.productId).toSet(),
      );
      if (!mounted) return;
      final products = <PosProduct>[];
      for (final item in deal.items) {
        final raw = catalog[item.productId];
        if (raw == null || !isDealComponent(raw)) {
          final name = _dealProducts[item.productId]?['name'] ?? item.productId;
          _toast('${deal.label}: $name is unavailable');
          return;
        }
        final product = _mapProduct(
          raw,
          stock: (raw['stockQuantity'] as num).toDouble(),
        );
        if (!_resolveUom(product).allowFractional && item.quantity % 1 != 0) {
          _toast('Use a whole quantity for ${product.name}');
          return;
        }
        if (product.trackStock &&
            (_totalCartQty(product.id) + item.quantity) >
                product.stock + 1e-9) {
          _toast('Insufficient stock for ${product.name}');
          return;
        }
        products.add(product);
      }
      final amounts = deal.allocatePrice([
        for (var i = 0; i < products.length; i++)
          products[i].price.isFinite && products[i].price > 0
              ? products[i].price * deal.items[i].quantity
              : 0.0,
      ]);
      final groupId =
          'deal-${DateTime.now().microsecondsSinceEpoch}-${_dealGroupSequence++}';
      final reference = DealSaleReference(
        groupId: groupId,
        dealId: deal.id,
        number: deal.number,
        name: deal.name,
      );
      setState(() {
        for (var i = 0; i < products.length; i++) {
          final product = products[i];
          final qty = deal.items[i].quantity;
          final total = _money(amounts[i] / 100);
          _cart.add(
            CartLine(
              id: '$groupId-$i',
              productId: product.id,
              name: product.name,
              sku: product.sku,
              qty: qty,
              unitPrice: qty > 0 ? _money(total / qty) : 0,
              unitName: product.salesUnit,
              productRaw: product.raw,
              deal: reference,
              fixedTotal: total,
            ),
          );
        }
      });
      _toast('${deal.label} added');
    } catch (err) {
      debugPrint('[Deals] add failed: $err');
      if (mounted) _toast(context.t('Could not add deal'));
    } finally {
      if (mounted) setState(() => _addingDeal = false);
    }
  }

  void _goRoot() {
    setState(() => _categoryId = null);
    _loadVisibleProducts(reset: true);
  }

  List<double> _weightQuickAmounts(String unit) {
    final u = unit.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
    if (u == 'G' || u.contains('GRAM')) {
      return const [50, 100, 250, 500, 750, 1000];
    }
    if (u == 'ML' || u.contains('MILLI')) {
      return const [50, 100, 250, 500, 750, 1000];
    }
    return const [0.25, 0.5, 0.75, 1, 1.5, 2, 2.5, 5];
  }

  ({String salesUnit, bool allowFractional, double step}) _resolveUom(
    PosProduct p,
  ) {
    final salesUnit = p.salesUnit.trim().isNotEmpty
        ? p.salesUnit.trim()
        : 'Pcs';
    final allowFractional =
        p.allowFractionalQty ||
        isFractionalUnitName(salesUnit) ||
        isFractionalUnitName(
          (p.raw['stockUnitName'] ?? p.raw['stockUnit'] ?? '').toString(),
        );
    return (
      salesUnit: salesUnit,
      allowFractional: allowFractional,
      step: allowFractional ? 0.1 : 1,
    );
  }

  ({String salesUnit, bool allowFractional, double step}) _resolveUomFromLine(
    CartLine line,
  ) {
    final raw = line.productRaw ?? const <String, dynamic>{};
    final salesUnit = line.unitName.trim().isNotEmpty
        ? line.unitName.trim()
        : (raw['salesUnitName'] ?? raw['salesUnit'] ?? raw['unitName'] ?? 'Pcs')
              .toString();
    final allowFractional =
        raw['allowFractionalQty'] == true ||
        isFractionalUnitName(salesUnit) ||
        isFractionalUnitName(
          (raw['stockUnitName'] ?? raw['stockUnit'] ?? '').toString(),
        );
    return (
      salesUnit: salesUnit,
      allowFractional: allowFractional,
      step: allowFractional ? 0.1 : 1,
    );
  }

  double _normalizeCartQty(double qty) {
    if (!qty.isFinite || qty <= 0) return 0;
    return (qty * 1000).round() / 1000;
  }

  String _formatSellQty(double qty, String unit) {
    final text = qty.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
    final u = unit.trim();
    return u.isEmpty ? text : '$text $u';
  }

  Future<void> _onProductTap(PosProduct p) async {
    debugPrint('PRODUCT TAP id=${p.id} sku=${p.sku} stock=${p.stock}');
    debugPrint('PRODUCT RAW = ${p.raw}');
    if (p.trackStock && p.stock <= 0) {
      _toast('Out of stock: ${p.name}');
      return;
    }
    // Restaurant: Plate/Pcs quick-add 1; Kg/weight asks how many.
    if (_isRestaurant) {
      final uom = _resolveUom(p);
      if (uom.allowFractional) {
        final qty = await _promptProductQty(p);
        if (qty == null || qty <= 0) return;
        _addToCart(p, qty);
      } else {
        _addToCart(p, 1);
      }
      return;
    }
    final picked = await _askQtyAndPrice(p);
    if (picked == null || picked.qty <= 0) return;
    _addToCart(p, picked.qty, unitPrice: picked.unitPrice);
  }

  double _cartQtyForProduct(String productId) {
    final existing = _cart
        .where((l) => l.productId == productId && l.deal == null)
        .toList();
    if (existing.isEmpty) return 0;
    return existing.first.qty;
  }

  void _setCartQtyForProduct(PosProduct p, double qty) {
    final next = _normalizeCartQty(qty);
    if (next <= 0) {
      final existing = _cart
          .where((l) => l.productId == p.id && l.deal == null)
          .toList();
      if (existing.isNotEmpty) _removeCartLine(existing.first);
      return;
    }
    final existing = _cart
        .where((l) => l.productId == p.id && l.deal == null)
        .toList();
    if (existing.isEmpty) {
      _addToCart(p, next);
      return;
    }
    if (p.trackStock &&
        _totalCartQty(p.id, excluding: existing.first) + next >
            p.stock + 1e-9) {
      _toast('Only ${_formatSellQty(p.stock, p.salesUnit)} available');
      return;
    }
    setState(() => existing.first.qty = next);
  }

  void _addToCart(PosProduct p, double qty, {double? unitPrice}) {
    final price = (unitPrice ?? p.price);
    final addQty = _normalizeCartQty(qty);
    if (addQty <= 0) {
      _toast('Enter a valid quantity in ${p.salesUnit}');
      return;
    }
    if (price < 0) {
      _toast('Price cannot be negative');
      return;
    }
    if (p.trackStock && addQty > 0) {
      final currentInCart = _totalCartQty(p.id);
      final newTotal = currentInCart + addQty;
      if (newTotal > p.stock + 1e-9) {
        _toast(
          'Cannot add — only ${_formatSellQty(p.stock, p.salesUnit)} of "${p.name}" available (${_formatSellQty(currentInCart, p.salesUnit)} already in cart)',
        );
        return;
      }
    }
    setState(() {
      final existing = _cart
          .where((l) => l.productId == p.id && l.deal == null)
          .toList();
      if (existing.isNotEmpty) {
        existing.first.qty =
            _normalizeCartQty(existing.first.qty + addQty);
        existing.first.unitPrice = price;
        existing.first.unitName = p.salesUnit;
        final ctrl = _linePriceCtrls[existing.first.id];
        if (ctrl != null) {
          ctrl.text = price % 1 == 0
              ? price.toStringAsFixed(0)
              : price.toStringAsFixed(2);
        }
      } else {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}',
            productId: p.id,
            name: p.name,
            sku: p.sku,
            qty: addQty,
            unitPrice: price,
            unitName: p.salesUnit,
            productRaw: p.raw,
          ),
        );
      }
    });
    if (!_isWide(context) && mounted && !_isRestaurant) {
      _mobileTab.animateTo(1);
    }
    if (_isRestaurant) {
      _toast('${p.name} · ${_formatSellQty(addQty, p.salesUnit)}');
    } else {
      _toast('${p.name} added');
    }
  }

  void _addCustomLine() {
    final name = _customNameCtrl.text.trim();
    final price = double.tryParse(_customPriceCtrl.text.trim()) ?? 0;
    final qty = double.tryParse(_customQtyCtrl.text.trim()) ?? 1;
    if (name.isEmpty || price <= 0 || qty <= 0) {
      _toast('Enter name, price and qty');
      return;
    }
    setState(() {
      _cart.add(
        CartLine(
          id: 'C${DateTime.now().microsecondsSinceEpoch}',
          productId: 'custom',
          name: name,
          qty: qty,
          unitPrice: price,
          unitName: 'Pcs',
        ),
      );
      _customNameCtrl.clear();
      _customPriceCtrl.clear();
      _customQtyCtrl.text = '1';
    });
  }

  void _clearCart() {
    setState(() {
      _disposeAllPriceCtrls();
      _cart.clear();
      _discountCtrl.text = '0';
      _customerName = null;
      _customerCtrl.clear();
    });
  }

  void _removeCartLine(CartLine line) {
    setState(() {
      _disposePriceCtrl(line.id);
      _cart.remove(line);
    });
  }

  Future<void> _holdSale() async {
    if (_cart.isEmpty || _addingDeal) return;
    final now = DateTime.now();
    final itemsPayload = _cart
        .map(
          (l) => {
            'productId': l.productId,
            'name': l.name,
            'sku': l.sku ?? '',
            'quantity': l.qty,
            'unitPrice': l.unitPrice,
            'total': l.lineTotal,
            'unitName': l.unitName,
            'discountPct': l.discountPct,
            'productRaw': ?l.productRaw,
            if (l.deal != null) 'deal': l.deal!.toJson(),
          },
        )
        .toList();
    await PosDataService.instance.holdSale({
      'label': '#HLD-${now.millisecondsSinceEpoch.toString().substring(7)}',
      'customerName': _customerName ?? 'Walk-in Customer',
      'items': itemsPayload,
      'total': _grandTotal,
    });
    HeldStore.sales.insert(
      0,
      HeldSale(
        id: 'H${now.millisecondsSinceEpoch}',
        label: '#HLD-${now.millisecondsSinceEpoch.toString().substring(7)}',
        customerName: _customerName ?? 'Walk-in Customer',
        createdAt: now,
        items: _cart
            .map(
              (l) => HeldItem(
                name: l.name,
                sku: l.sku ?? '',
                productId: l.productId,
                qty: l.qty,
                unitPrice: l.unitPrice,
                unitName: l.unitName,
                discountPct: l.discountPct,
                productRaw: l.productRaw,
                deal: l.deal,
                fixedTotal: l.fixedTotal,
              ),
            )
            .toList(),
      ),
    );
    if (!mounted) return;
    _toast('Sale held ($_itemCount items) — Held tab me available');
    _clearCart();
  }

  // Kept for later restore (UI currently hidden).
  // ignore: unused_element
  Future<void> _sendToKitchen() async {
    if (!_isRestaurant || _sendingKitchen) return;
    if (_cart.isEmpty) {
      _toast('Add at least one item to the order');
      return;
    }
    final token = AuthController.instance.session?.accessToken ?? '';
    if (token.isEmpty) {
      _toast('Session expired — please sign in again');
      return;
    }
    setState(() => _sendingKitchen = true);
    try {
      final shift = await LocalDb.instance.getActiveShift();
      final lines = _cart
          .map(
            (l) => {
              'productId': l.productId.isEmpty ? null : l.productId,
              'productName': l.name,
              'sku': l.sku ?? '',
              'quantity': l.qty,
              'unitPrice': l.unitPrice,
              'notes': '',
            },
          )
          .toList();
      final res = await PosApiService.instance.createRestaurantOrder(token, {
        'tableLabel': _tableCtrl.text.trim().isEmpty
            ? '1'
            : _tableCtrl.text.trim(),
        'orderType': _orderType,
        'notes': _orderNotesCtrl.text.trim(),
        if (shift?['locationId'] != null) 'locationId': shift!['locationId'],
        if (shift?['id'] != null) 'shiftId': shift!['id'],
        if (shift?['terminalId'] != null) 'terminalId': shift!['terminalId'],
        'clientRequestId': 'pos-m-${DateTime.now().millisecondsSinceEpoch}',
        // Desktop uses `lines`; keep `items` as fallback for older APIs.
        'lines': lines,
        'items': lines,
      });
      if (!mounted) return;
      if (res.success) {
        _clearCart();
        _orderNotesCtrl.clear();
        _toast(res.message.isNotEmpty ? res.message : 'Order sent to kitchen');
      } else {
        _toast(
          res.message.isNotEmpty
              ? res.message
              : 'Failed to send order to kitchen',
        );
      }
    } finally {
      if (mounted) setState(() => _sendingKitchen = false);
    }
  }

  /// Resolve root category id/name for a product (subcategory → parent).
  ({String id, String name}) _rootCategoryOf({
    String categoryId = '',
    String categoryName = '',
    Map<String, dynamic> raw = const {},
  }) {
    var id = categoryId.trim();
    if (id.isEmpty) {
      id = (raw['categoryId'] ?? raw['subcategoryId'] ?? raw['subCategoryId'] ?? '')
          .toString()
          .trim();
    }
    var name = categoryName.trim();
    if (name.isEmpty) {
      name = (raw['categoryName'] ?? '').toString().trim();
    }
    if (id.isNotEmpty) {
      try {
        final c = _liveCategories.firstWhere((x) => x.id == id);
        if (c.parentId != null && c.parentId!.trim().isNotEmpty) {
          try {
            final parent =
                _liveCategories.firstWhere((x) => x.id == c.parentId);
            return (id: parent.id, name: parent.name);
          } catch (_) {
            return (id: c.id, name: c.name);
          }
        }
        return (id: c.id, name: c.name);
      } catch (_) {/* fall through */}
    }
    if (name.isEmpty) name = 'General';
    return (id: id.isEmpty ? 'general' : id, name: name);
  }

  Map<String, dynamic> _saleItemPayload(CartLine l) {
    final raw = l.productRaw ?? const <String, dynamic>{};
    final isCustom = l.productId.isEmpty || l.productId == 'custom';
    final stockUnit =
        (raw['stockUnitName'] ?? raw['stockUnit'] ?? raw['unit'] ?? 'Pcs')
            .toString();
    final salesUnit = l.unitName.trim().isNotEmpty
        ? l.unitName
        : (raw['salesUnitName'] ??
                  raw['unitName'] ??
                  raw['salesUnit'] ??
                  stockUnit)
              .toString();
    final factor = salesConversionFactor(raw);
    final cat = _rootCategoryOf(raw: raw);
    return {
      'productId': isCustom ? null : l.productId,
      'name': l.name,
      'productName': l.name,
      'sku': l.sku ?? '',
      'quantity': l.qty,
      'unitPrice': l.unitPrice,
      'discountPct': l.discountPct,
      'total': l.lineTotal,
      'lineTotal': l.lineTotal,
      'unitName': salesUnit,
      'stockUnitName': stockUnit,
      'salesConversionFactor': factor,
      'conversionFactor': factor,
      'productUnitId': raw['productUnitId'] ?? raw['unitId'],
      'allowFractionalQty':
          raw['allowFractionalQty'] == true ||
          (l.qty - l.qty.roundToDouble()).abs() > 1e-9,
      'isCustom': isCustom,
      'categoryId': cat.id,
      'categoryName': cat.name,
      if (l.deal != null) 'deal': l.deal!.toJson(),
    };
  }

  void _checkout({bool credit = false}) {
    if (_cart.isEmpty || _addingDeal) return;
    final dealGroups = <String, List<CartLine>>{};
    for (final line in _cart) {
      if (line.deal case final deal?) {
        (dealGroups[deal.groupId] ??= []).add(line);
      }
    }
    final dealSnapshot = [
      for (final lines in dealGroups.values)
        {
          ...lines.first.deal!.toJson(),
          'price': lines.fold(0.0, (total, line) => total + line.lineTotal),
        },
    ];
    final totalSnapshot = _grandTotal;
    final itemsSnapshot = _cart.map(_saleItemPayload).toList();
    final subtotalSnapshot = _cart.fold(0.0, (s, l) => s + l.lineTotal);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _CheckoutSheet(
        total: totalSnapshot,
        customer: _customerName,
        creditMode: credit,
        onSubmit: (method, amount) async {
          final isCredit = credit || method == 'Credit';
          final need = _money(totalSnapshot);
          final paid = _money(amount);
          // Allow exact match after 2dp rounding (deal float noise).
          if (!isCredit && paid + 0.001 < need) {
            _toast('Insufficient payment — need ${_pkr(need)}');
            return;
          }
          final dealProductIds = {
            for (final line in _cart)
              if (line.deal != null) line.productId,
          };
          final currentProducts = await MasterSqliteDb.instance.getProductsById(
            dealProductIds,
          );
          if (!mounted) return;
          final checked = <String>{};
          for (final line in _cart) {
            if (!checked.add(line.productId)) continue;
            final inDeal = dealProductIds.contains(line.productId);
            final raw = inDeal
                ? currentProducts[line.productId]
                : line.productRaw;
            if (inDeal && (raw == null || !isDealComponent(raw))) {
              _toast(
                '${line.name} is no longer available. Remove its deal to continue.',
              );
              return;
            }
            if (raw == null) continue;
            final product = _mapProduct(
              raw,
              stock: inDeal ? (raw['stockQuantity'] as num).toDouble() : null,
            );
            final available = product.stock;
            if (product.trackStock &&
                _totalCartQty(line.productId) > available + 1e-9) {
              _toast(
                'Insufficient stock for "${line.name}" — only ${_formatSellQty(available, product.salesUnit)} available',
              );
              return;
            }
          }
          final paidAmount = isCredit ? 0.0 : amount;
          final shift = await LocalDb.instance.getActiveShift();
          final printFlow =
              await PosDataService.instance.getPostSalePrintFlow();
          String? tokenNumber;
          if (printFlow == 'token') {
            try {
              tokenNumber = await PosDataService.instance.allocateTokenNumber();
            } catch (err) {
              debugPrint('[Sale] token allocate failed: $err');
              _toast('Could not allocate token number');
              return;
            }
          }
          debugPrint('SALE shift=$shift');
          debugPrint('SALE locationId=${shift?['locationId']}');
          debugPrint(
            'SALE items=${itemsSnapshot.map((e) => '${e['productId']} | ${e['sku']} | qty ${e['quantity']}').toList()}',
          );
          final res = await PosDataService.instance.completeSale({
            'shiftId': shift?['id'],
            'terminalId': shift?['terminalId'],
            'locationId': shift?['locationId'],
            'customerName': _customerName ?? 'Walk-in Customer',
            'paymentMethod': isCredit ? 'Credit' : method,
            'isCredit': isCredit,
            'total': totalSnapshot,
            'grandTotal': totalSnapshot,
            'subtotal': subtotalSnapshot,
            'discountTotal': (subtotalSnapshot - totalSnapshot).clamp(
              0.0,
              double.infinity,
            ),
            'taxTotal': 0,
            'paidAmount': paidAmount,
            'amountPaid': paidAmount,
            'changeAmount': isCredit
                ? 0.0
                : (amount - totalSnapshot).clamp(0.0, double.infinity),
            'payments': [
              {
                'paymentMethod': isCredit ? 'Credit' : method,
                'amount': isCredit ? totalSnapshot : amount,
                'reference': '',
              },
            ],
            'items': itemsSnapshot,
            if (dealSnapshot.isNotEmpty) 'deals': dealSnapshot,
            'tokenNumber': ?tokenNumber,
          });
          debugPrint('SALE result success=${res.success} message=${res.message}');
          if (!mounted) return;
          if (!res.success) {
            _toast(
              res.message.isNotEmpty
                  ? res.message
                  : 'Sale failed — please try again',
            );
            return;
          }
          final saleMap = res.data is Map
              ? Map<String, dynamic>.from(res.data as Map)
              : <String, dynamic>{};
          final receiptSale = _buildReceiptSale(
            saleMap: saleMap,
            shift: shift,
            customerName: _customerName ?? 'Walk-in Customer',
            paymentMethod: isCredit ? 'Credit' : method,
            subtotal: subtotalSnapshot,
            discount: (subtotalSnapshot - totalSnapshot).clamp(
              0.0,
              double.infinity,
            ),
            total: totalSnapshot,
            paidAmount: paidAmount,
            changeAmount: isCredit
                ? 0.0
                : (amount - totalSnapshot).clamp(0.0, double.infinity),
            items: itemsSnapshot,
          );
          Navigator.pop(context);
          _clearCart();
          _loadCatalog();
          if (!_isWide(context)) _mobileTab.animateTo(0);
          if (!mounted) return;
          if (printFlow == 'token' &&
              (tokenNumber ?? '').toString().trim().isNotEmpty) {
            await _openSaleToken(
              receiptSale,
              (tokenNumber ?? saleMap['tokenNumber'] ?? '').toString(),
            );
          } else {
            await _openSaleReceipt(receiptSale);
          }
        },
      ),
    );
  }

  ReceiptSaleData _buildReceiptSale({
    required Map<String, dynamic> saleMap,
    required Map<String, dynamic>? shift,
    required String customerName,
    required String paymentMethod,
    required double subtotal,
    required double discount,
    required double total,
    required double paidAmount,
    required double changeAmount,
    required List<Map<String, dynamic>> items,
  }) {
    final user = AuthController.instance.currentUser;
    final shiftCashier = shift?['cashier'];
    final cashierFromShift = shiftCashier is Map
        ? (shiftCashier['name'] ?? shiftCashier['email'])
        : null;
    final cashier = (user?['name'] ??
            user?['fullName'] ??
            user?['email'] ??
            cashierFromShift ??
            'Cashier')
        .toString();
    final terminalRaw = shift?['terminal'];
    final terminalName = terminalRaw is Map
        ? (terminalRaw['name'] ?? terminalRaw['code'] ?? 'Terminal').toString()
        : 'Terminal';
    final inv = (saleMap['invoiceNumber'] ?? '').toString().trim();
    return ReceiptSaleData(
      invoiceNumber: inv.isNotEmpty ? inv : 'INV',
      createdAt:
          DateTime.tryParse('${saleMap['createdAt'] ?? ''}') ?? DateTime.now(),
      customerName: customerName,
      cashierName: cashier,
      terminalName: terminalName,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      discount: discount,
      tax: double.tryParse('${saleMap['taxTotal'] ?? 0}') ?? 0,
      total: total,
      amountPaid: paidAmount,
      change: changeAmount,
      items: items
          .map(
            (i) {
              final cat = _rootCategoryOf(
                categoryId: (i['categoryId'] ?? '').toString(),
                categoryName: (i['categoryName'] ?? '').toString(),
              );
              return ReceiptLineItem(
                name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
                sku: (i['sku'] ?? '').toString(),
                qty: double.tryParse('${i['quantity'] ?? i['qty'] ?? 0}') ?? 0,
                unitPrice: double.tryParse('${i['unitPrice'] ?? 0}') ?? 0,
                total:
                    double.tryParse('${i['lineTotal'] ?? i['total'] ?? 0}') ??
                        0,
                categoryId: cat.id,
                categoryName: cat.name,
              );
            },
          )
          .toList(),
    );
  }

  /// Shows post-sale receipt modal — mirrors desktop `openSaleReceipt`.
  Future<void> _openSaleReceipt(ReceiptSaleData sale) async {
    // Always use the locally saved POS Admin template (same as desktop).
    final template = await ReceiptService.instance.loadTemplate();
    final settings = await PosDataService.instance.getPosSettings();
    final autoPrint = settings['autoPrintThermal'] == true;
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        if (autoPrint) {
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 350));
            if (!ctx.mounted) return;
            try {
              final mode = await SalePrintService.instance.salePrintMode();
              if (mode == 'report') {
                await SalePrintService.instance.printA4Reports([
                  {
                    'invoiceNumber': sale.invoiceNumber,
                    'customerName': sale.customerName,
                    'cashierName': sale.cashierName,
                    'paymentMethod': sale.paymentMethod,
                    'createdAt': sale.createdAt.toIso8601String(),
                    'subtotal': sale.subtotal,
                    'discount': sale.discount,
                    'tax': sale.tax,
                    'total': sale.total,
                    'amountPaid': sale.amountPaid,
                    'change': sale.change,
                    'items': [
                      for (final item in sale.items)
                        {
                          'productName': item.name,
                          'sku': item.sku,
                          'quantity': item.qty,
                          'unitPrice': item.unitPrice,
                          'lineTotal': item.total,
                        }
                    ],
                  }
                ]);
              } else {
                await ReceiptService.instance.printThermalReceipt(
                  sale: sale,
                  template: template,
                );
              }
            } catch (err) {
              debugPrint('[Receipt] auto-print failed: $err');
            }
          });
        }
        return DraggableScrollableSheet(
          initialChildSize: 0.92,
          minChildSize: 0.55,
          maxChildSize: 0.98,
          builder: (_, scrollCtrl) {
            return Container(
              decoration: const BoxDecoration(
                color: Color(0xFFF7F7F8),
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Sale receipt',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: SellColors.ink,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () async {
                            final mode =
                                await SalePrintService.instance.salePrintMode();
                            if (mode == 'report') {
                              await SalePrintService.instance.printA4Reports([
                                {
                                  'invoiceNumber': sale.invoiceNumber,
                                  'customerName': sale.customerName,
                                  'cashierName': sale.cashierName,
                                  'paymentMethod': sale.paymentMethod,
                                  'createdAt':
                                      sale.createdAt.toIso8601String(),
                                  'subtotal': sale.subtotal,
                                  'discount': sale.discount,
                                  'tax': sale.tax,
                                  'total': sale.total,
                                  'amountPaid': sale.amountPaid,
                                  'change': sale.change,
                                  'items': [
                                    for (final item in sale.items)
                                      {
                                        'productName': item.name,
                                        'sku': item.sku,
                                        'quantity': item.qty,
                                        'unitPrice': item.unitPrice,
                                        'lineTotal': item.total,
                                      }
                                  ],
                                }
                              ]);
                            } else {
                              await ReceiptService.instance.printThermalReceipt(
                                sale: sale,
                                template: template,
                              );
                            }
                          },
                          icon: const Icon(Icons.print_rounded, size: 18),
                          label: const Text('Print'),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: scrollCtrl,
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      children: [
                        PosReceiptPaper(template: template, sale: sale),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: SellColors.brand,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text(
                              'New sale',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Category-wise tokens — one silent print per root category (no UI sheet).
  Future<void> _openSaleToken(ReceiptSaleData sale, String tokenNumber) async {
    final template = await ReceiptService.instance.loadTemplate();
    final tokenCfg =
        await PosDataService.instance.getRestaurantTokenSettings();
    final printCustomer = tokenCfg['printCustomer'] != false;
    final printKitchen = tokenCfg['printKitchen'] == true;

    // Group cart lines by root category (BBQ / Tandoor / …).
    final groups = <String, List<ReceiptLineItem>>{};
    final groupOrder = <String>[];
    for (final item in sale.items) {
      final key = item.categoryName.trim().isEmpty
          ? 'General'
          : item.categoryName.trim();
      if (!groups.containsKey(key)) {
        groups[key] = [];
        groupOrder.add(key);
      }
      groups[key]!.add(item);
    }
    if (groupOrder.isEmpty) {
      groupOrder.add('General');
      groups['General'] = sale.items;
    }

    var printed = 0;
    for (final cat in groupOrder) {
      final lines = groups[cat] ?? const <ReceiptLineItem>[];
      if (lines.isEmpty) continue;
      final groupTotal = lines.fold<double>(0, (s, i) => s + i.total);
      final catSale = ReceiptSaleData(
        invoiceNumber: sale.invoiceNumber,
        createdAt: sale.createdAt,
        customerName: sale.customerName,
        cashierName: sale.cashierName,
        terminalName: sale.terminalName,
        paymentMethod: sale.paymentMethod,
        subtotal: groupTotal,
        discount: 0,
        tax: 0,
        total: groupTotal,
        amountPaid: groupTotal,
        change: 0,
        items: lines,
      );

      Future<void> printCopy({required bool kitchen}) async {
        try {
          await ReceiptService.instance.printThermalToken(
            tokenNumber: tokenNumber,
            sale: catSale,
            tokenSettings: tokenCfg,
            template: template,
            kitchenCopy: kitchen,
            categoryLabel: cat,
            silent: true,
          );
          printed++;
        } catch (err) {
          debugPrint('[Token] print failed ($cat): $err');
        }
      }

      if (printCustomer) await printCopy(kitchen: false);
      if (printKitchen) await printCopy(kitchen: true);
    }

    if (!mounted) return;
    if (printed > 0) {
      _toast(
        'Token $tokenNumber · $printed slip${printed == 1 ? '' : 's'} printed',
      );
    } else {
      _toast('Token $tokenNumber saved — printer not available');
    }
  }

  Future<double?> _promptProductQty(
    PosProduct p, {
    String mode = 'add',
    double? initialQty,
  }) async {
    final uom = _resolveUom(p);
    final maxQty = p.trackStock ? p.stock : double.infinity;
    if (p.trackStock && maxQty <= 0) {
      _toast('Out of stock: ${p.name}');
      return null;
    }
    final quick = uom.allowFractional
        ? _weightQuickAmounts(uom.salesUnit)
        : const [1.0, 2.0, 3.0, 5.0, 10.0];
    final existing = _cart
        .where((l) => l.productId == p.id && l.deal == null)
        .toList();
    final seed = mode == 'edit'
        ? (initialQty ?? (existing.isNotEmpty ? existing.first.qty : 1))
        : (uom.allowFractional ? null : 1.0);
    final qtyCtrl = TextEditingController(
      text: seed == null
          ? ''
          : (seed % 1 == 0
                ? seed.toStringAsFixed(0)
                : seed.toStringAsFixed(seed * 100 % 1 == 0 ? 1 : 2)),
    );
    return showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: SellColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  mode == 'edit' ? 'Edit quantity' : 'Enter quantity',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: SellColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${_pkr(p.price)} / ${uom.salesUnit}'
                  '${p.trackStock ? ' · Available ${_formatSellQty(maxQty, uom.salesUnit)}' : ''}',
                  style: const TextStyle(color: SellColors.muted, fontSize: 12.5),
                ),
                const SizedBox(height: 16),
                Text(
                  'Quantity (${uom.salesUnit})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: qtyCtrl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: SellColors.bg,
                    suffixText: uom.salesUnit,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    hintText: uom.allowFractional
                        ? 'e.g. 0.5, 1.5, 2'
                        : 'Enter quantity',
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: quick
                      .where((n) => !p.trackStock || n <= maxQty)
                      .map(
                        (n) => ActionChip(
                          label: Text(_formatSellQty(n, uom.salesUnit)),
                          onPressed: () {
                            qtyCtrl.text = n % 1 == 0
                                ? n.toStringAsFixed(0)
                                : n.toStringAsFixed(
                                    n * 100 % 1 == 0 ? 1 : 2,
                                  );
                          },
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      final q = _normalizeCartQty(
                        double.tryParse(qtyCtrl.text.trim()) ?? 0,
                      );
                      if (q <= 0) {
                        _toast('Enter a valid quantity in ${uom.salesUnit}');
                        return;
                      }
                      if (p.trackStock && q > maxQty) {
                        _toast(
                          'Only ${_formatSellQty(maxQty, uom.salesUnit)} available',
                        );
                        return;
                      }
                      Navigator.pop(ctx, q);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SellColors.brand,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      mode == 'edit' ? 'Update quantity' : 'Add to cart',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _editCartLineQty(CartLine line) async {
    final raw = line.productRaw ?? const <String, dynamic>{};
    final product = PosProduct(
      id: line.productId,
      name: line.name,
      sku: line.sku ?? '',
      categoryId: (raw['categoryId'] ?? '').toString(),
      price: line.unitPrice,
      stock: sellableStockQty(raw, MasterSqliteDb.parseStockOf(raw)),
      trackStock: raw['trackInventory'] != false &&
          raw['trackStock'] != false &&
          (raw['itemType'] ?? '').toString().toUpperCase() != 'MENU_ITEM',
      itemType: (raw['itemType'] ?? 'READY_ITEM').toString(),
      salesUnit: line.unitName,
      allowFractionalQty: raw['allowFractionalQty'] == true,
      raw: raw,
    );
    final qty = await _promptProductQty(
      product,
      mode: 'edit',
      initialQty: line.qty,
    );
    if (qty == null) return;
    if (qty <= 0) {
      _removeCartLine(line);
      return;
    }
    if (product.trackStock &&
        _totalCartQty(product.id, excluding: line) + qty >
            product.stock + 1e-9) {
      _toast(
        'Only ${_formatSellQty(product.stock, product.salesUnit)} available',
      );
      return;
    }
    setState(() => line.qty = qty);
  }

  Future<({double qty, double unitPrice})?> _askQtyAndPrice(PosProduct p) async {
    final uom = _resolveUom(p);
    final qtyCtrl = TextEditingController(
      text: uom.allowFractional ? '' : '1',
    );
    final priceCtrl = TextEditingController(
      text: p.price % 1 == 0
          ? p.price.toStringAsFixed(0)
          : p.price.toStringAsFixed(2),
    );
    final maxQty = p.trackStock ? p.stock : double.infinity;
    final quick = uom.allowFractional
        ? _weightQuickAmounts(uom.salesUnit)
        : const [1.0, 2.0, 3.0, 5.0, 10.0];
    return showModalBottomSheet<({double qty, double unitPrice})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: SellColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  p.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${p.sku} · Catalog ${_pkr(p.price)} / ${uom.salesUnit}'
                  '${p.trackStock ? ' · Stock ${_formatSellQty(p.stock, uom.salesUnit)}' : ''}',
                  style: const TextStyle(color: SellColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Sell price (PKR)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: priceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: SellColors.bg,
                    prefixText: 'PKR ',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    hintText: 'Enter any sell price',
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Quantity (${uom.salesUnit})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: qtyCtrl,
                  autofocus: true,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: SellColors.bg,
                    suffixText: uom.salesUnit,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    hintText: uom.allowFractional
                        ? 'e.g. 0.5, 1.5, 2'
                        : (p.trackStock
                            ? 'Max ${_formatSellQty(p.stock, p.salesUnit)} available'
                            : null),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: quick
                      .where((n) => !p.trackStock || n <= maxQty)
                      .map(
                        (n) => ActionChip(
                          label: Text(_formatSellQty(n, uom.salesUnit)),
                          onPressed: () {
                            qtyCtrl.text = n % 1 == 0
                                ? n.toStringAsFixed(0)
                                : n.toStringAsFixed(
                                    n * 100 % 1 == 0 ? 1 : 2,
                                  );
                          },
                        ),
                      )
                      .toList(),
                ),
                if (p.trackStock && maxQty <= 0)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Out of stock',
                      style: TextStyle(color: SellColors.red, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      final q = _normalizeCartQty(
                        double.tryParse(qtyCtrl.text.trim()) ?? 0,
                      );
                      final price =
                          double.tryParse(priceCtrl.text.trim()) ?? p.price;
                      if (q <= 0) {
                        _toast('Enter a valid quantity in ${uom.salesUnit}');
                        return;
                      }
                      if (price < 0) {
                        _toast('Price cannot be negative');
                        return;
                      }
                      if (p.trackStock && q > maxQty) {
                        _toast(
                          'Only ${_formatSellQty(maxQty, uom.salesUnit)} of "${p.name}" available',
                        );
                        return;
                      }
                      Navigator.pop(ctx, (qty: q, unitPrice: price));
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: SellColors.brand,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Add to cart',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleScan(String code) async {
    final trimmed = code.trim();
    final q = trimmed.toLowerCase();
    if (q.isEmpty) return;
    PosProduct? match;
    for (final p in _liveProducts) {
      if (p.barcode.toLowerCase() == q ||
          p.qrCode.toLowerCase() == q ||
          p.sku.toLowerCase() == q) {
        match = p;
        break;
      }
    }
    if (match == null) {
      final found = await PosDataService.instance.findProductByBarcode(trimmed);
      if (!mounted) return;
      if (found != null) {
        match = _mapProduct(found);
      }
    }
    if (match != null &&
        !(_isRestaurant && MjMenuSeed.isLegacyDealProduct(match.raw))) {
      final product = match;
      setState(() {
        _scanOk = true;
        _scanStatus = 'Scanned: ${product.name}';
        _scanCtrl.clear();
      });
      _addToCart(product, 1);
    } else {
      setState(() {
        _scanOk = false;
        _scanStatus = 'No product for code: $trimmed';
      });
    }
  }

  Future<void> _openCameraScanner() async {
    final scanned = await BarcodeScannerPage.scan(
      context,
      title: 'Scan Product Barcode / QR',
      subtitle: 'Point camera at product barcode or QR code to add to cart',
    );
    if (scanned == null || scanned.isEmpty || !mounted) return;
    _handleScan(scanned);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
      ),
    );
  }

  bool _isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 800;

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocaleController.instance,
      builder: (context, _) {
        final wide = _isWide(context);
        final body = wide ? _tabletLayout() : _mobileLayout();

        if (widget.embedded) {
          return ColoredBox(color: SellColors.bg, child: body);
        }

        // Full New Sale page — only category sidebar (no dashboard/modules nav).
        return Scaffold(
          backgroundColor: SellColors.bg,
          appBar: AppBar(
            backgroundColor: SellColors.brand,
            foregroundColor: Colors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              context.t(_isRestaurant ? 'New Order' : 'New Sale'),
            ),
            actions: [
              LanguagePicker(
                compact: true,
                foreground: Colors.white,
                background: Colors.white.withValues(alpha: 0.12),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Center(
                  child: Material(
                    color: SellColors.green.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => ShiftActions.promptCloseShift(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        child: Text(
                          context.t('SHIFT OPEN · CLOSE'),
                          style: const TextStyle(
                            color: Color(0xFF6EE7B7),
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(top: false, child: body),
        );
      },
    );
  }

  Widget _tabletLayout() {
    return Row(
      children: [
        Expanded(flex: 13, child: _productBrowser()),
        Container(width: 1, color: SellColors.line),
        SizedBox(
          width: MediaQuery.sizeOf(context).width >= 1100 ? 400 : 360,
          child: _cartPane(),
        ),
      ],
    );
  }

  Widget _mobileLayout() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          child: TabBar(
            controller: _mobileTab,
            labelColor: SellColors.brand,
            unselectedLabelColor: SellColors.muted,
            indicatorColor: SellColors.brand,
            indicatorWeight: 3,
            tabs: [
              Tab(text: context.t('Browse')),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(context.t('Cart')),
                    if (_cart.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: SellColors.brand,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$_itemCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _mobileTab,
            children: [_productBrowser(), _cartPane()],
          ),
        ),
      ],
    );
  }

  // ── Product browser ─────────────────────────────────────────────────
  Widget _productBrowser() {
    final products = _visibleProducts;
    final wide = _isWide(context);

    final catalogPane = Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: _fieldDeco(
                        hint: _showDeals
                            ? context.t('Search deals')
                            : _isRestaurant
                            ? 'Search menu items or category...'
                            : 'Search by name, SKU or category...',
                        icon: Icons.search_rounded,
                      ),
                    ),
                  ),
                  if (!_isRestaurant) ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 140,
                      child: TextField(
                        controller: _scanCtrl,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 13,
                          color: SellColors.brand,
                        ),
                        decoration: _fieldDeco(
                          hint: 'Barcode / QR',
                          icon: Icons.qr_code_scanner_rounded,
                          tinted: true,
                        ),
                        onSubmitted: _handleScan,
                      ),
                    ),
                    const SizedBox(width: 6),
                    SizedBox(
                      height: 42,
                      child: ElevatedButton.icon(
                        onPressed: _openCameraScanner,
                        icon: const Icon(Icons.camera_alt_rounded, size: 17),
                        label: const Text('Scan'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SellColors.brand,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _scanOk ? SellColors.green : SellColors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _scanStatus,
                      style: TextStyle(
                        fontSize: 12,
                        color: _scanOk ? SellColors.muted : SellColors.red,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(child: _showDeals ? _dealList() : _productGrid(products)),
      ],
    );

    // Full-page New Sale: only this category sidebar (no modules/dashboard nav).
    final double sidebarW = widget.embedded
        ? (wide ? 200.0 : 148.0)
        : (wide ? 260.0 : 168.0);
    return Row(
      children: [
        SizedBox(
          width: sidebarW,
          child: _categorySidebar(compact: !wide && widget.embedded),
        ),
        Container(width: 1, color: SellColors.line),
        Expanded(child: catalogPane),
      ],
    );
  }

  Widget _categorySidebar({required bool compact}) {
    final roots = _rootCats;
    final activeRootId = _topCat?.id;
    final allSelected = _categoryId == null;

    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 12 : 16,
              16,
              compact ? 12 : 16,
              8,
            ),
            child: Text(
              context.t(compact ? 'CATEGORIES' : 'MENU CATEGORIES'),
              style: const TextStyle(
                fontSize: 11,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
                color: SellColors.muted,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                compact ? 8 : 12,
                4,
                compact ? 8 : 12,
                12,
              ),
              children: [
                _categorySideTile(
                  label: context.t('All'),
                  icon: Icons.apps_rounded,
                  active: allSelected,
                  compact: compact,
                  onTap: _goRoot,
                ),
                if (_showDealsNav)
                  _categorySideTile(
                    label: context.t('Deals'),
                    icon: Icons.local_offer_outlined,
                    active: _showDeals,
                    compact: compact,
                    onTap: () => _openCategory(_dealsCategoryId),
                  ),
                for (final c in roots) ...[
                  _categorySideTile(
                    label: c.name,
                    icon: c.icon,
                    image: c.image,
                    active: !allSelected && _categoryId == c.id,
                    compact: compact,
                    onTap: () => _openCategory(c.id),
                  ),
                  // Nested subcategories under the active root (or always when present).
                  if (_childrenOf(c.id).isNotEmpty &&
                      (allSelected || activeRootId == c.id))
                    for (final sub in _childrenOf(c.id))
                      _categorySideTile(
                        label: sub.name,
                        icon: Icons.label_outline_rounded,
                        image: sub.image,
                        active: _categoryId == sub.id,
                        compact: compact,
                        nested: true,
                        onTap: () => _openCategory(sub.id),
                      ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _categorySideTile({
    required String label,
    required IconData icon,
    String image = '',
    required bool active,
    required bool compact,
    bool nested = false,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.only(
        left: nested ? (compact ? 12 : 18) : 0,
        top: 3,
        bottom: 3,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 14,
              vertical: compact ? 10 : 12,
            ),
            decoration: BoxDecoration(
              color: active ? SellColors.brand : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                if (nested)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.subdirectory_arrow_right_rounded,
                      size: 14,
                      color: active ? Colors.white70 : SellColors.muted,
                    ),
                  ),
                if (image.trim().isNotEmpty)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: PosImageView(
                      source: image,
                      borderRadius: BorderRadius.circular(6),
                      fallback: Icon(
                        icon,
                        size: 18,
                        color: active ? Colors.white : SellColors.muted,
                      ),
                    ),
                  )
                else
                  Icon(
                    icon,
                    size: nested ? 16 : 18,
                    color: active ? Colors.white : SellColors.muted,
                  ),
                SizedBox(width: compact ? 10 : 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: nested
                          ? (compact ? 12 : 13)
                          : (compact ? 12.5 : 13.5),
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : SellColors.ink,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dealList() {
    final deals = _deals
        .where((deal) => deal.label.toLowerCase().contains(_search))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (AuthController.instance.canViewNavIndex(8))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _addingDeal || _loadingDeals ? null : _manageDeals,
              icon: const Icon(Icons.edit_outlined),
              label: Text(context.t('Manage deals')),
            ),
          ),
        if (_loadingDeals)
          const LinearProgressIndicator()
        else if (_dealLoadFailed)
          TextButton(
            onPressed: _loadDeals,
            child: Text(context.t('Could not load deals. Retry')),
          )
        else if (deals.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.t(
                _search.isEmpty ? 'No deals created yet' : 'No matching deals',
              ),
            ),
          ),
        for (final deal in deals)
          Card(
            color: Colors.white,
            child: ListTile(
              enabled: !_addingDeal && !_loadingDeals,
              onTap: () => _addDeal(deal),
              title: Text(
                deal.label,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                [
                  for (final item in deal.items)
                    '${_formatSellQty(item.quantity, '')} × ${_dealProducts[item.productId]?['name'] ?? context.t('Unavailable product')}',
                  _pkr(deal.price),
                ].join('\n'),
              ),
              trailing: const Icon(Icons.add_shopping_cart),
            ),
          ),
      ],
    );
  }

  Widget _productGrid(List<PosProduct> products) {
    if (_loadingProducts && products.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (products.isEmpty) {
      return const Center(
        child: Text(
          'No products found',
          style: TextStyle(color: SellColors.muted),
        ),
      );
    }

    return GridView.builder(
      controller: _productScrollCtrl,
      padding: const EdgeInsets.all(14),
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 168,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: _isRestaurant ? 0.58 : 0.72,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) {
        final p = products[i];
        final low = p.trackStock && p.stock <= 10;
        final out = p.trackStock && p.stock <= 0;
        final inCartQty = _cartQtyForProduct(p.id);
        return InkWell(
          onTap: out ? null : () => _onProductTap(p),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: inCartQty > 0
                    ? SellColors.brand
                    : SellColors.line,
                width: inCartQty > 0 ? 1.4 : 1,
              ),
            ),
            padding: const EdgeInsets.all(9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: SellColors.bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: PosImageView(
                      source: p.image,
                      borderRadius: BorderRadius.circular(12),
                      fallback: Center(
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: SellColors.pastelPalette[
                                i % SellColors.pastelPalette.length],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(p.icon, size: 21, color: SellColors.ink),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                    color: SellColors.ink,
                  ),
                ),
                if (!_isRestaurant) ...[
                  const SizedBox(height: 2),
                  Text(
                    p.sku,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(fontSize: 11, color: SellColors.muted),
                  ),
                ],
                const SizedBox(height: 3),
                Text.rich(
                  TextSpan(
                    text: _pkr(p.price),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: SellColors.brand,
                    ),
                    children: _isRestaurant
                        ? [
                            TextSpan(
                              text: ' / ${p.salesUnit}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: SellColors.muted,
                              ),
                            ),
                          ]
                        : const [],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (_isRestaurant && p.isMenuItem)
                  const Text(
                    'Made to order',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF15803D),
                    ),
                  ),
                if (p.trackStock)
                  Text(
                    out
                        ? 'Out of stock'
                        : 'Stock: ${_formatSellQty(p.stock, p.salesUnit)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: out
                          ? SellColors.red
                          : low
                          ? const Color(0xFFF59E0B)
                          : SellColors.green,
                    ),
                  ),
                if (_isRestaurant) ...[
                  const SizedBox(height: 6),
                  if (inCartQty > 0)
                    Builder(
                      builder: (_) {
                        final step = _resolveUom(p).step;
                        return Row(
                          children: [
                            _qtyBtn(Icons.remove, () {
                              _setCartQtyForProduct(p, inCartQty - step);
                            }),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final qty = await _promptProductQty(
                                    p,
                                    mode: 'edit',
                                    initialQty: inCartQty,
                                  );
                                  if (qty == null) return;
                                  _setCartQtyForProduct(p, qty);
                                },
                                child: Text(
                                  inCartQty % 1 == 0
                                      ? inCartQty.toStringAsFixed(0)
                                      : inCartQty.toStringAsFixed(1),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ),
                            _qtyBtn(Icons.add, () {
                              _setCartQtyForProduct(p, inCartQty + step);
                            }),
                          ],
                        );
                      },
                    )
                  else
                    SizedBox(
                      width: double.infinity,
                      height: 30,
                      child: OutlinedButton(
                        onPressed: out ? null : () => _onProductTap(p),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SellColors.brand,
                          side: const BorderSide(color: SellColors.brand),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Add to Dish',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Cart pane ───────────────────────────────────────────────────────
  Widget _cartPane() {
    final groups = <String, List<CartLine>>{};
    for (final line in _cart) {
      (groups[line.deal?.groupId ?? line.id] ??= []).add(line);
    }
    final entries = groups.values.toList();
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Cart ($_itemCount items)',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: SellColors.ink,
                    ),
                  ),
                ),
                if (_cart.isNotEmpty)
                  TextButton(
                    onPressed: _clearCart,
                    child: const Text(
                      'Clear',
                      style: TextStyle(
                        color: SellColors.red,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: SellColors.line),

          // Scrollable middle: restaurant panel + customer + cart lines.
          Expanded(
            child: CustomScrollView(
              slivers: [
                // Restaurant table / dine-in / kitchen notes panel — hidden for now.
                // Customer
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customerCtrl,
                            onSubmitted: (v) {
                              if (v.trim().isEmpty) return;
                              setState(() => _customerName = v.trim());
                            },
                            decoration: _fieldDeco(
                              hint: _customerName ??
                                  'Search customer (name, phone)...',
                              icon: Icons.person_outline_rounded,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          height: 42,
                          child: OutlinedButton(
                            onPressed: () {
                              final n = _customerCtrl.text.trim();
                              if (n.isEmpty) {
                                _toast('Enter customer name');
                                return;
                              }
                              setState(() => _customerName = n);
                              _toast('Customer: $n');
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: SellColors.brand,
                              side: const BorderSide(color: SellColors.brand),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text(
                              '+ Add',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (_customerName != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.person,
                              size: 18,
                              color: SellColors.brand,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _customerName!,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            InkWell(
                              onTap: () => setState(() {
                                _customerName = null;
                                _customerCtrl.clear();
                              }),
                              child: const Icon(Icons.close, size: 18),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                // Custom line
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _customNameCtrl,
                            decoration: _fieldDeco(hint: 'Item name...'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _customPriceCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: _fieldDeco(hint: 'Price'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          width: 52,
                          child: TextField(
                            controller: _customQtyCtrl,
                            keyboardType: TextInputType.number,
                            decoration: _fieldDeco(hint: 'Qty'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        SizedBox(
                          height: 42,
                          child: ElevatedButton(
                            onPressed: _addCustomLine,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SellColors.brand,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: const Text('Add'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                if (_cart.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.shopping_cart_outlined,
                            size: 48,
                            color: SellColors.line,
                          ),
                          SizedBox(height: 10),
                          Text(
                            'Cart is empty',
                            style: TextStyle(color: SellColors.muted),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate((context, i) {
                        if (i.isOdd) return const SizedBox(height: 8);
                        final index = i ~/ 2;
                        final lines = entries[index];
                        return lines.first.deal == null
                            ? _cartLineTile(lines.first)
                            : _cartDealTile(lines);
                      }, childCount: entries.length * 2 - 1),
                    ),
                  ),
              ],
            ),
          ),

          _cartFooter(),
        ],
      ),
    );
  }

  Widget _cartDealTile(List<CartLine> lines) {
    final deal = lines.first.deal!;
    final total = lines.fold(0.0, (sum, line) => sum + line.lineTotal);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SellColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SellColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  deal.label,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _pkr(total),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              IconButton(
                tooltip: context.t('Remove deal'),
                onPressed: () => setState(
                  () => _cart.removeWhere(
                    (line) => line.deal?.groupId == deal.groupId,
                  ),
                ),
                icon: const Icon(Icons.close, size: 18),
              ),
            ],
          ),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${_formatSellQty(line.qty, line.unitName)} × ${line.name}',
              ),
            ),
        ],
      ),
    );
  }

  Widget _cartLineTile(CartLine line) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: SellColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SellColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  line.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              InkWell(
                onTap: () => _removeCartLine(line),
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: SellColors.muted,
                ),
              ),
            ],
          ),
          if (line.sku != null && !_isRestaurant)
            Text(
              line.sku!,
              style: const TextStyle(fontSize: 11, color: SellColors.muted),
            ),
          if (_isRestaurant)
            Text(
              '${line.qty % 1 == 0 ? line.qty.toStringAsFixed(0) : line.qty.toStringAsFixed(1)} ${line.unitName} × ${_pkr(line.unitPrice)}',
              style: const TextStyle(fontSize: 11.5, color: SellColors.muted),
            ),
          const SizedBox(height: 8),
          Builder(
            builder: (_) {
              final uom = _resolveUomFromLine(line);
              final step = uom.step;
              return Row(
                children: [
                  _qtyBtn(Icons.remove, () {
                    final next = _normalizeCartQty(line.qty - step);
                    if (next <= 0) {
                      _removeCartLine(line);
                    } else {
                      setState(() => line.qty = next);
                    }
                  }),
                  InkWell(
                    onTap: () => _editCartLineQty(line),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        line.qty % 1 == 0
                            ? line.qty.toStringAsFixed(0)
                            : line.qty.toStringAsFixed(2),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          decoration: TextDecoration.underline,
                          decorationColor: SellColors.muted,
                        ),
                      ),
                    ),
                  ),
                  _qtyBtn(
                    Icons.add,
                    () => setState(
                      () => line.qty = _normalizeCartQty(line.qty + step),
                    ),
                  ),
                  if (_isRestaurant) ...[
                    const SizedBox(width: 6),
                    Text(
                      line.unitName,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: SellColors.muted,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    _pkr(line.lineTotal),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: SellColors.brand,
                      fontSize: 14,
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Text(
                'Price',
                style: TextStyle(fontSize: 12, color: SellColors.muted),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 88,
                height: 32,
                child: TextField(
                  controller: _priceCtrlFor(line),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: SellColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: SellColors.line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: SellColors.brand),
                    ),
                  ),
                  onChanged: (v) {
                    final parsed = double.tryParse(v.trim());
                    if (parsed == null || parsed < 0) return;
                    setState(() => line.unitPrice = parsed);
                  },
                  onSubmitted: (v) {
                    final parsed = double.tryParse(v.trim()) ?? line.unitPrice;
                    setState(() => line.unitPrice = parsed < 0 ? 0 : parsed);
                  },
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Disc %',
                style: TextStyle(fontSize: 12, color: SellColors.muted),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 56,
                height: 32,
                child: TextField(
                  key: ValueKey('disc-${line.id}-${line.discountPct}'),
                  controller: TextEditingController(
                    text: line.discountPct.toStringAsFixed(0),
                  ),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: SellColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: SellColors.line),
                    ),
                  ),
                  onSubmitted: (v) {
                    setState(() {
                      line.discountPct = (double.tryParse(v) ?? 0).clamp(
                        0,
                        100,
                      );
                    });
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: SellColors.line),
        ),
        child: Icon(icon, size: 18, color: SellColors.ink),
      ),
    );
  }

  Widget _cartFooter() {
    final disabled = _cart.isEmpty || _addingDeal;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SellColors.line)),
      ),
      child: SafeArea(
        top: false,
        minimum: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _totalRow('Items (qty)', '$_itemCount'),
            _totalRow('Subtotal', _pkr(_subtotal)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Text(
                    'Discount',
                    style: TextStyle(color: SellColors.muted, fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                  DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _discountMode,
                      isDense: true,
                      items: const [
                        DropdownMenuItem(value: 'pct', child: Text('%')),
                        DropdownMenuItem(value: 'amount', child: Text('PKR')),
                      ],
                      onChanged: (v) =>
                          setState(() => _discountMode = v ?? 'pct'),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    height: 30,
                    child: TextField(
                      controller: _discountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: SellColors.bg,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '-${_pkr(_orderDiscount)}',
                    style: const TextStyle(
                      color: SellColors.red,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 16),
            _totalRow('Total', _pkr(_grandTotal), bold: true),
            const SizedBox(height: 12),
            // Send to Kitchen — hidden for now.
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: disabled ? null : () => _checkout(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SellColors.brand,
                  disabledBackgroundColor: SellColors.line,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  disabled
                      ? (_isRestaurant ? 'Take payment' : 'Checkout')
                      : (_isRestaurant
                          ? 'Take payment — ${_pkr(_grandTotal)}'
                          : 'Checkout — ${_pkr(_grandTotal)}'),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: disabled
                          ? null
                          : () => _checkout(credit: true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SellColors.teal,
                        disabledBackgroundColor: SellColors.line,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Credit sale',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: OutlinedButton(
                      onPressed: disabled ? null : _holdSale,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SellColors.brand,
                        backgroundColor: const Color(0xFFF1F1F4),
                        side: const BorderSide(color: SellColors.line),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Hold Sale',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 15 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
              color: bold ? SellColors.ink : SellColors.muted,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 18 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: bold ? SellColors.brand : SellColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDeco({
    required String hint,
    IconData? icon,
    bool tinted = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        fontSize: 13,
        color: tinted
            ? SellColors.brand.withValues(alpha: 0.55)
            : SellColors.muted,
      ),
      prefixIcon: icon == null
          ? null
          : Icon(
              icon,
              size: 20,
              color: tinted ? SellColors.brand : SellColors.muted,
            ),
      filled: true,
      fillColor: tinted
          ? SellColors.brand.withValues(alpha: 0.05)
          : SellColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: tinted
              ? SellColors.brand.withValues(alpha: 0.2)
              : SellColors.line,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: tinted
              ? SellColors.brand.withValues(alpha: 0.2)
              : SellColors.line,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SellColors.brand),
      ),
    );
  }
}

// ── Checkout sheet ────────────────────────────────────────────────────
class _CheckoutSheet extends StatefulWidget {
  final double total;
  final String? customer;
  final bool creditMode;
  final Future<void> Function(String paymentMethod, double amount) onSubmit;

  const _CheckoutSheet({
    required this.total,
    required this.customer,
    required this.creditMode,
    required this.onSubmit,
  });

  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  late String _method;
  final _receivedCtrl = TextEditingController();
  bool _submitting = false;

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final tender = _method == 'Cash' ? _received : _money(widget.total);
      await widget.onSubmit(_method, tender);
    } catch (err) {
      debugPrint('[Sale] submit failed: $err');
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not save sale')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _method = widget.creditMode ? 'Credit' : 'Cash';
    _receivedCtrl.text = _money(widget.total).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _receivedCtrl.dispose();
    super.dispose();
  }

  double get _received => _money(double.tryParse(_receivedCtrl.text) ?? 0);
  double get _change =>
      (_received - _money(widget.total)).clamp(0, double.infinity);

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final content = Container(
      height: h * 0.72,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: SellColors.line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.creditMode ? 'Credit sale' : 'Checkout',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            widget.customer ?? 'Walk-in customer',
            style: const TextStyle(color: SellColors.muted),
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEFF6FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                const Text(
                  'Grand total',
                  style: TextStyle(color: SellColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  _pkr(widget.total),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: SellColors.brand,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Payment method',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['Cash', 'Card', 'Credit'].map((m) {
              final sel = _method == m;
              return ChoiceChip(
                label: Text(m),
                selected: sel,
                onSelected: (_) => setState(() => _method = m),
                selectedColor: SellColors.brand,
                labelStyle: TextStyle(
                  color: sel ? Colors.white : SellColors.ink,
                  fontWeight: FontWeight.w700,
                ),
              );
            }).toList(),
          ),
          if (_method == 'Cash') ...[
            const SizedBox(height: 16),
            const Text(
              'Cash received',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _receivedCtrl,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                filled: true,
                fillColor: SellColors.bg,
                prefixText: 'PKR ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() {
                    _receivedCtrl.text = widget.total.toStringAsFixed(2);
                  }),
                  child: const Text('Exact amount'),
                ),
                const Spacer(),
                Text(
                  'Change: ${_pkr(_change)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ],
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _submitting ? null : () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SellColors.brand,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    _submitting ? 'Saving sale…' : 'Submit sale',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
    return PopScope(canPop: !_submitting, child: content);
  }
}
