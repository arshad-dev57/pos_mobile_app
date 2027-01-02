import 'document_preview_screen.dart';
import 'sale_price_history_screen.dart';
import '../widgets/sale_ui.dart';
import '../core/utils/catalog_search.dart';
import '../core/utils/party_search.dart';
import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../widgets/sale_done_sheet.dart';
import '../widgets/share_format_sheet.dart';
import '../services/invoice_share_service.dart';
import 'additional_charges_screen.dart';
import 'invoice_checkout_screen.dart';
import '../widgets/sale_discount_sheet.dart';
import '../services/print_preference_service.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'dart:async';
import 'package:bisonstechs_pos_mobile/widgets/cart_customer_search.dart';
import 'package:bisonstechs_pos_mobile/widgets/sale_add_sheet.dart';
import 'package:bisonstechs_pos_mobile/screens/settings_screen.dart'
    show SettingsScreen;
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

part 'full_sale_item_page.dart';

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
  final double wholesalePrice;
  final double minWholesaleQty;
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
    this.wholesalePrice = 0,
    this.minWholesaleQty = 0,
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
  bool get hasWholesale => wholesalePrice > 0 && minWholesaleQty > 0;
  double priceForQty(double qty) =>
      (hasWholesale && qty >= minWholesaleQty) ? wholesalePrice : price;
}

class CartLine {
  final String id;
  final String productId;
  final String name;
  final String? sku;
  final String? description;
  double qty;
  int count;
  int priceRevision = 0;
  double unitPrice;
  final double retailPrice;
  final double wholesalePrice;
  final double minWholesaleQty;
  bool manualPriceOverride;
  SaleDiscount discount;
  double get discountPct => discount.percent
      ? discount.value
      : lineGross > 0
      ? (discount.amount(lineGross) * 100 / lineGross).clamp(0.0, 100.0)
      : 0;
  set discountPct(double value) => discount = SaleDiscount(value);
  String unitName;
  final Map<String, dynamic>? productRaw;
  final DealSaleReference? deal;
  final double? fixedTotal;

  CartLine({
    required this.id,
    required this.productId,
    required this.name,
    this.sku,
    this.description,
    required this.qty,
    this.count = 0,
    required this.unitPrice,
    double? retailPrice,
    this.wholesalePrice = 0,
    this.minWholesaleQty = 0,
    this.manualPriceOverride = false,
    double discountPct = 0,
    this.unitName = 'Pcs',
    this.productRaw,
    this.deal,
    this.fixedTotal,
  }) : discount = SaleDiscount(discountPct),
       retailPrice = retailPrice ?? unitPrice;

  bool get isWholesaleApplied =>
      !manualPriceOverride &&
      wholesalePrice > 0 &&
      minWholesaleQty > 0 &&
      qty >= minWholesaleQty &&
      (unitPrice - wholesalePrice).abs() < 0.01;

  void applyQtyPricing(double newQty) {
    qty = newQty;
    if (!manualPriceOverride && wholesalePrice > 0 && minWholesaleQty > 0) {
      unitPrice = qty >= minWholesaleQty ? wholesalePrice : retailPrice;
      priceRevision++;
    }
  }

  double get stockQuantity =>
      qty * salesConversionFactor(productRaw ?? const {});

  double get lineGross => qty * unitPrice;
  double get lineTotal =>
      fixedTotal ??
      (discount.percent
          ? lineGross * (1 - discountPct / 100)
          : (lineGross - discount.amount(lineGross)).clamp(
              0.0,
              double.infinity,
            ));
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
  final bool purchase;
  final Map<String, dynamic>? editSale;
  final Map<String, dynamic>? initialCustomer;
  const SellScreen({
    super.key,
    this.embedded = true,
    this.purchase = false,
    this.editSale,
    this.initialCustomer,
  });

  @override
  State<SellScreen> createState() => _SellScreenState();
}

class _SellScreenState extends State<SellScreen>
    with SingleTickerProviderStateMixin {
  final _searchCtrl = TextEditingController();

  final _customerCtrl = TextEditingController();
  final _customNameCtrl = TextEditingController();
  final _customDescCtrl = TextEditingController();
  final _customPriceCtrl = TextEditingController();
  final _customQtyCtrl = TextEditingController(text: '1');
  final _discountCtrl = TextEditingController(text: '0');
  final _tableCtrl = TextEditingController(text: '1');
  final _orderNotesCtrl = TextEditingController();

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

  final String _orderType = 'dine_in';
  bool _sendingKitchen = false;

  bool get _isRestaurant => AuthController.instance.isRestaurantPos;

  final List<CartLine> _cart = [];
  List<PosCategory> _liveCategories = List.of(_categories);
  List<PosProduct> _liveProducts = List.of(_products);
  bool _listView = false;
  final _productScrollCtrl = ScrollController();
  Timer? _searchDebounce;
  bool _loadingProducts = false;
  bool _loadingMoreProducts = false;
  bool _hasMoreProducts = true;
  String? _customerName;
  String? _customerId;
  double? _partyBalance;
  String _customerPhone = '';
  void _customerRecord(Map<String, dynamic> row) {
    _customerPhone = (row['phone'] ?? '').toString().trim();
  }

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
    _loadSaleSettings();
    if (widget.purchase) return;
    _loadCatalog();
    if (widget.editSale != null) return;
    unawaited(PosDataService.instance.refreshProductCatalog());
    if (widget.initialCustomer case final customer?) {
      _customerId = customer['id']?.toString();
      _customerName = customer['name']?.toString();
      _partyBalance = double.tryParse('${customer['accountBalance']}');
      _customerRecord(customer);
      return;
    }
    final recall = HeldStore.pendingRecall;
    if (recall != null) {
      HeldStore.pendingRecall = null;
      _customerId = recall.customerId;
      _customerPhone = recall.customerPhone;
      _customerName =
          recall.customerName == 'Walk-in Customer' && _customerId == null
          ? null
          : recall.customerName;
      for (final item in recall.items) {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}-${_cart.length}',
            productId: item.productId ?? item.sku,
            name: item.name,
            sku: item.sku.isEmpty ? null : item.sku,
            description: item.description.isEmpty ? null : item.description,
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
    _customerCtrl.dispose();
    _customNameCtrl.dispose();
    _customDescCtrl.dispose();
    _customPriceCtrl.dispose();
    _customQtyCtrl.dispose();
    _discountCtrl.dispose();
    _tableCtrl.dispose();
    _orderNotesCtrl.dispose();
    super.dispose();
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
    final salesUnit =
        (p['salesUnitName'] ??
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
      wholesalePrice:
          double.tryParse(
            '${p['wholesalePrice'] ?? p['wholesale_price'] ?? 0}',
          ) ??
          0,
      minWholesaleQty:
          double.tryParse(
            '${p['minWholesaleQty'] ?? p['min_wholesale_qty'] ?? p['wholesaleMinQty'] ?? 0}',
          ) ??
          0,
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
        activeOnly: true,
        query: _search,
        categoryIds: _activeCategoryIds(),
        limit: pageSize,
        offset: offset,
      );
      if (!mounted) return;
      final mapped = prods.map(_mapProduct).where((p) {
        if (p.id.isEmpty || p.raw['isActive'] == false || p.raw['isDeleted'] == true) return false;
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

  PosStockPolicy _stockPolicy = const PosStockPolicy();

  final _originalQty = <String, double>{};
  bool _editReady = false;
  Future<void> _restoreSale(Map<String, dynamic> sale) async {
    double number(dynamic value, [double fallback = 0]) =>
        double.tryParse('$value') ?? fallback;
    final lines = (sale['items'] as List).whereType<Map>();
    final products = await MasterSqliteDb.instance.getProductsById({
      for (final l in lines)
        if (l['productId'] != null) l['productId'].toString(),
    });
    if (!mounted) return;
    for (final l in lines) {
      final id = (l['productId'] ?? '').toString();
      final qty = number(l['quantity'] ?? l['qty']);
      final price = number(l['unitPrice'] ?? l['price']);
      final deal = DealSaleReference.fromJson(l['deal']);
      final product = products[id];
      final unit = (l['unitName'] ?? 'Pcs').toString();
      final factor = number(
        l['conversionFactor'] ??
            l['salesConversionFactor'] ??
            product?['salesConversionFactor'],
        1,
      );
      if (id.isNotEmpty) {
        _originalQty[id] =
            (_originalQty[id] ?? 0) + number(l['baseQuantity'], qty * factor);
      }
      _cart.add(
        CartLine(
          id: 'edit-${_cart.length}',
          productId: id,
          name: (l['productName'] ?? l['name'] ?? 'Item').toString(),
          sku: l['sku']?.toString(),
          description: (l['description'] ?? l['notes'])?.toString(),
          qty: qty,
          unitPrice: price,
          unitName: unit,
          count: int.tryParse('${l['count']}') ?? 0,
          discountPct: number(l['discountPct'] ?? l['discount']),
          deal: deal,
          fixedTotal: deal == null
              ? null
              : number(l['lineTotal'] ?? l['total'], qty * price),
          productRaw: {
            if (product == null) 'trackStock': false,
            ...?product,
            'id': id,
            'name': l['productName'] ?? l['name'],
            'salesUnitName': unit,
            'salesConversionFactor':
                l['conversionFactor'] ??
                l['salesConversionFactor'] ??
                product?['salesConversionFactor'] ??
                1,
            for (final k in [
              'productUnitId',
              'stockUnitName',
              'allowFractionalQty',
              'categoryId',
              'categoryName',
            ])
              if (l[k] != null) k: l[k],
          },
        ),
      );
    }
    final info = sale['deviceInfo'] is Map
        ? sale['deviceInfo'] as Map
        : const {};
    Map section(String key) {
      final value = sale[key] ?? info[key];
      return value is Map ? value : const {};
    }

    final details = section('invoiceDetails');
    final counts = details['lineCounts'];
    if (counts is List && counts.length == _cart.length) {
      for (var i = 0; i < counts.length; i++) {
        _cart[i].count = int.tryParse('${counts[i]}') ?? 0;
      }
    }
    final charges = section('additionalCharges');
    final customer = sale['customer'] is Map
        ? sale['customer'] as Map
        : const {};
    _customerId = sale['customerId']?.toString();
    _customerName = (sale['customerName'] ?? customer['name'])?.toString();
    if (_customerId == null &&
        [
          'walk-in',
          'walk-in customer',
          '',
        ].contains(_customerName?.trim().toLowerCase())) {
      _customerName = null;
    }
    _customerPhone = (sale['customerPhone'] ?? customer['phone'] ?? '')
        .toString();
    _partyBalance = double.tryParse('${details['previousBalance']}');
    final payments = (sale['payments'] as List? ?? []).whereType<Map>();
    String method(Map p) =>
        (p['paymentMethod'] ?? p['method'] ?? 'Cash').toString();
    final received = payments
        .where((p) => method(p).toLowerCase() != 'credit')
        .toList();
    final credit = payments
        .where((p) => method(p).toLowerCase() == 'credit')
        .fold<double>(0, (n, p) => n + number(p['amount']));
    final due = number(
      sale['balanceDue'],
      credit > 0
          ? credit
          : sale['isCredit'] == true || sale['paymentMethod'] == 'Credit'
          ? number(sale['grandTotal'] ?? sale['total']) -
                number(sale['paidAmount'])
          : 0,
    );
    final discount = number(sale['discountTotal'] ?? sale['discountAmount']);
    final draft = InvoiceDraft(credit: due > 0, discount: discount)
      ..billingName=(details['billingName'] ?? _customerName ?? '').toString()
      ..billingNumber=(details['billingNumber'] ?? _customerPhone).toString()
      ..editedDiscount = true
      ..note = (sale['notes'] ?? '').toString()
      ..taxRate = number(
        sale['invoiceTaxRate'] ?? details['invoiceTaxRate'],
        _subtotal > discount
            ? 100 * number(sale['taxTotal']) / (_subtotal - discount)
            : 0,
      )
      ..received = due > 0
          ? received.isEmpty
                ? number(sale['paidAmount'] ?? sale['amountPaid'])
                : received.fold<double>(0, (n, p) => n + number(p['amount']))
          : 0
      ..method = received.isEmpty
          ? (sale['paymentMethod'] == null || sale['paymentMethod'] == 'Credit'
                ? 'Cash'
                : sale['paymentMethod'].toString())
          : method(received.first);
    draft.receivePartial = draft.received > 0;
    if (received.length > 1) {
      draft.secondMethod = method(received[1]);
      draft.secondAmount = number(received[1]['amount']);
    }
    for (final key in PrintPreferenceService.labels.keys) {
      if (charges[key] != null) draft.charges[key] = number(charges[key]);
    }
    if (details['transport'] is Map) {
      for (final e in (details['transport'] as Map).entries) {
        draft.transport[e.key.toString()] = e.value.toString();
      }
    }
    _invoiceDraft = draft;
    setState(() => _editReady = true);
  }

  double _saleLimit(PosProduct product) {
    final original =
        (_originalQty[product.id] ?? 0) / salesConversionFactor(product.raw);
    final available = original > 0 && product.stock < 0 ? 0.0 : product.stock;
    return original +
        _stockPolicy.saleLimit(available, tracked: product.trackStock);
  }

  bool _invoiceMode = false;
  bool _fullSale = false;
  bool _fullTaxEnabled = false;
  Map<String, dynamic> _saleSettings = {};

  Future<void> _chooseSaleMode(bool full) async {
    if (full == _fullSale || widget.editSale != null) return;
    final values = {'saleEntryMode': full ? 'full' : 'mobile'};
    try {
      if (AuthController.instance.session == null) {
        await PosDataService.instance.savePosSettings(values);
      } else {
        await PosDataService.instance.saveCompanySettings(values);
      }
      if (mounted) await _loadSaleSettings();
    } catch (e) {
      if (mounted) _toast('Could not save sale entry mode: $e');
    }
  }

  bool _settingsReady = false;

  Future<void> _loadSaleSettings() async {
    final settings = await PosDataService.instance.getPosSettings();
    if (!mounted) return;
    final full =
        widget.purchase ||
        widget.editSale != null ||
        settings['saleEntryMode'] == 'full';
    final tax = full ? await LocalDb.instance.getTaxContext() : null;
    final invoice =
        settings['salePrintMode'] == 'report' &&
        await PosDataService.instance.getPostSalePrintFlow() != 'token';
    if (!mounted) return;
    setState(() {
      _stockPolicy = PosStockPolicy.fromSettings(settings);
      _fullSale = full;
      _saleSettings = settings;
      _fullTaxEnabled = tax?['enabled'] == true;
      _invoiceMode = full || invoice || widget.editSale != null;
      _settingsReady = true;
    });
    if (widget.editSale case final sale?) {
      try {
        await _restoreSale(sale);
      } catch (_) {
        if (!mounted) return;
        _toast('Could not load sale. Refresh and try again.');
        Navigator.pop(context, false);
      }
    }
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
      });
      // Show the Deals chip when deals are available.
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
        (c) => c.parentId == null && c.name.trim().toLowerCase() != 'deals',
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
  double get _subtotal => _money(_cart.fold(0.0, (s, l) => s + l.lineTotal));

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

  // Compare every line in stock units, then express the sum in the
  // requested unit. A piece and a pack share the same inventory.
  double _totalCartQty(PosProduct product, {CartLine? excluding}) {
    final base = _cart
        .where((l) => l.productId == product.id && l != excluding)
        .fold<double>(0, (n, l) => n + l.stockQuantity);
    return base / salesConversionFactor(product.raw);
  }

  Future<void> _addDeal(PosDeal deal) async {
    if (_addingDeal || _openingCheckout) return;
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
        if (_totalCartQty(product) + item.quantity >
            _saleLimit(product) + 1e-9) {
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
      return;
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

  String _catalogStock(PosProduct product) {
    if (!hasPieceSales(product.raw)) {
      return _formatSellQty(product.stock, product.salesUnit);
    }
    final factor = salesConversionFactor(product.raw);
    final pieces = (product.stock * factor).round();
    final packs = pieces ~/ factor.toInt();
    final loose = pieces % factor.toInt();
    if (pieces <= 0 || packs == 0) return '$pieces Pcs';
    return '$packs ${product.salesUnit}${loose > 0 ? " + $loose Pcs" : ""}';
  }

  Future<PosProduct?> _chooseSaleUnit(PosProduct product, List<PosProduct> alternatives) {
    final choices = [...alternatives, product];
    return showModalBottomSheet<PosProduct>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(catalogUnitEquations([product.raw])
                .where((line) => line.contains(' = '))
                .join(' · ')),
          ),
          for (final choice in choices)
            Builder(builder: (_) {
              final available = _saleLimit(choice) - _totalCartQty(choice);
              final enabled = available + 1e-9 >= (choice.allowFractionalQty ? .001 : 1);
              return ListTile(
                enabled: enabled,
                leading: Icon(choice == product ? Icons.inventory_2_outlined : Icons.sell_outlined),
                title: Text('Sell by ${choice.salesUnit}'),
                subtitle: available.isFinite ? Text(
                  '${_formatSellQty(choice.allowFractionalQty ? available.clamp(0.0, double.infinity).toDouble() : (available + 1e-9).floor().clamp(0, double.infinity).toDouble(), choice.salesUnit)} available',
                ) : null,
                trailing: Text(_pkr(choice.price), style: const TextStyle(fontWeight: FontWeight.bold)),
                onTap: enabled ? () => Navigator.pop(ctx, choice) : null,
              );
            }),
        ],
      ),
    );
  }

  Future<void> _onProductTap(PosProduct p) async {
    if (p.raw['isActive'] == false || p.raw['isDeleted'] == true) {
      _toast('${p.name} is unavailable for sale');
      return;
    }
    final alternatives = alternateSaleUnits(p.raw).map(_mapProduct).toList();
    if (alternatives.isNotEmpty) {
      final choice = await _chooseSaleUnit(p, alternatives);
      if (!mounted || choice == null) return;
      p = choice;
    }
    if (_saleLimit(p) <= 0) {
      _toast('Out of stock: ${p.name}');
      return;
    }
    if (_invoiceMode) {
      final available = _saleLimit(p) - _totalCartQty(p);
      final qty =
          _resolveUom(p).allowFractional && available > 0 && available < 1
          ? available
          : 1.0;
      _addToCart(p, qty);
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

  double _cartQtyForProduct(PosProduct p) {
    final existing = _cart
        .where(
          (l) =>
              l.productId == p.id &&
              l.unitName == p.salesUnit &&
              l.deal == null,
        )
        .toList();
    if (existing.isEmpty) return 0;
    return existing.first.qty;
  }

  void _setCartQtyForProduct(PosProduct p, double qty) {
    final next = _normalizeCartQty(qty);
    if (next <= 0) {
      final existing = _cart
          .where(
            (l) =>
                l.productId == p.id &&
                l.unitName == p.salesUnit &&
                l.deal == null,
          )
          .toList();
      if (existing.isNotEmpty) _removeCartLine(existing.first);
      return;
    }
    final existing = _cart
        .where(
          (l) =>
              l.productId == p.id &&
              l.unitName == p.salesUnit &&
              l.deal == null,
        )
        .toList();
    if (existing.isEmpty) {
      _addToCart(p, next);
      return;
    }
    if (_totalCartQty(p, excluding: existing.first) + next >
        _saleLimit(p) + 1e-9) {
      _toast('Only ${_formatSellQty(p.stock, p.salesUnit)} available');
      return;
    }
    setState(() => existing.first.applyQtyPricing(next));
  }

  void _addToCart(PosProduct p, double qty, {double? unitPrice}) {
    if (!mounted || _openingCheckout || _addingDeal) return;
    final addQty = _normalizeCartQty(qty);
    final price = unitPrice ?? p.priceForQty(addQty);
    if (addQty <= 0) {
      _toast('Enter a valid quantity in ${p.salesUnit}');
      return;
    }
    if (price < 0) {
      _toast('Price cannot be negative');
      return;
    }
    if (_saleLimit(p).isFinite && addQty > 0) {
      final currentInCart = _totalCartQty(p);
      final newTotal = currentInCart + addQty;
      if (newTotal > _saleLimit(p) + 1e-9) {
        _toast(
          'Cannot add — only ${_formatSellQty(p.stock, p.salesUnit)} of "${p.name}" available (${_formatSellQty(currentInCart, p.salesUnit)} already selected)',
        );
        return;
      }
    }
    setState(() {
      final existing = _cart
          .where(
            (l) =>
                l.productId == p.id &&
                l.unitName == p.salesUnit &&
                l.deal == null,
          )
          .toList();
      if (existing.isNotEmpty) {
        final nextQty = _normalizeCartQty(existing.first.qty + addQty);
        if (unitPrice != null) {
          existing.first.qty = nextQty;
          existing.first.manualPriceOverride = true;
          existing.first.unitPrice = price;
          existing.first.priceRevision++;
        } else {
          existing.first.applyQtyPricing(nextQty);
        }
        existing.first.unitName = p.salesUnit;
      } else {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}',
            productId: p.id,
            name: p.name,
            sku: p.sku,
            qty: addQty,
            description:p.raw['description']?.toString(),
            unitPrice: price,
            retailPrice: p.price,
            wholesalePrice: p.wholesalePrice,
            minWholesaleQty: p.minWholesaleQty,
            manualPriceOverride: unitPrice != null,
            unitName: p.salesUnit,
            productRaw: p.raw,
          ),
        );
      }
    });
    // The item count updates immediately. A snackbar would cover View Sale.
    if (_invoiceMode) return;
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
    final desc = _customDescCtrl.text.trim();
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
          description: desc.isEmpty ? null : desc,
          qty: qty,
          unitPrice: price,
          unitName: 'Pcs',
        ),
      );
      _customNameCtrl.clear();
      _customDescCtrl.clear();
      _customPriceCtrl.clear();
      _customQtyCtrl.text = '1';
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
      _invoiceDraft = null;
      _saleFingerprint = _saleRequestId = null;
      _discountCtrl.text = '0';
      _customerName = null;
      _customerId = null;
      _partyBalance = null;
      _customerRecord({});
      _customerCtrl.clear();
    });
  }

  void _removeCartLine(CartLine line) {
    setState(() {
      _cart.remove(line);
      if (_cart.isEmpty && !_fullSale) _invoiceDraft = null;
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
            'description': ?l.description,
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
      if (_customerId != null) 'customerId': _customerId,
      if (_customerPhone.isNotEmpty) 'customerPhone': _customerPhone,
      'items': itemsPayload,
      'total': _grandTotal,
    });
    HeldStore.sales.insert(
      0,
      HeldSale(
        id: 'H${now.millisecondsSinceEpoch}',
        label: '#HLD-${now.millisecondsSinceEpoch.toString().substring(7)}',
        customerName: _customerName ?? 'Walk-in Customer',
        customerId: _customerId,
        customerPhone: _customerPhone,
        createdAt: now,
        items: _cart
            .map(
              (l) => HeldItem(
                name: l.name,
                sku: l.sku ?? '',
                description: l.description ?? '',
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
      id =
          (raw['categoryId'] ??
                  raw['subcategoryId'] ??
                  raw['subCategoryId'] ??
                  '')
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
            final parent = _liveCategories.firstWhere(
              (x) => x.id == c.parentId,
            );
            return (id: parent.id, name: parent.name);
          } catch (_) {
            return (id: c.id, name: c.name);
          }
        }
        return (id: c.id, name: c.name);
      } catch (_) {
        /* fall through */
      }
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
      if ((l.description ?? '').isNotEmpty) 'description': l.description,
      if ((l.description ?? '').isNotEmpty) 'notes': l.description,
      'quantity': l.qty,
      if (l.count > 0) 'count': l.count,
      'baseQuantity': l.stockQuantity,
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

  // Keep the same request ID if the server committed but the response was lost.
  String? _saleFingerprint;
  String? _saleRequestId;
  InvoiceDraft? _invoiceDraft;
  bool _openingCheckout = false;
  Future<void> _checkout({bool credit = false}) async {
    if (_cart.isEmpty || _addingDeal || _openingCheckout) return;
    _openingCheckout = true;
    try {
      await _openCheckout(credit);
    } finally {
      _openingCheckout = false;
    }
  }

  Future<void> _openCheckout(bool credit) async {
    final settings = await PosDataService.instance.getPosSettings();
    final invoice = _invoiceMode;
    final taxContext = invoice ? await LocalDb.instance.getTaxContext() : null;
    if (!mounted || _cart.isEmpty) return;
    if (invoice) {
      await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (routeContext) => StatefulBuilder(
            builder: (_, refresh) => _invoicePage(
              routeContext,
              refresh,
              settings,
              taxContext?['enabled'] == true,
              credit,
            ),
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _CheckoutSheet(
        total: _grandTotal,
        customer: _customerName,
        creditMode: credit,
        onSubmit: (method, amount) =>
            _submitSale(method, amount, credit: credit),
      ),
    );
  }

  Future<void> _submitSale(
    String method,
    double amount, {
    bool credit = false,
    InvoiceDraft? draft,
    bool another = false,
  }) async {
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
    final itemsSnapshot = _cart.map(_saleItemPayload).toList();
    final subtotalSnapshot = _subtotal;
    final totalSnapshot = draft?.total(subtotalSnapshot) ?? _grandTotal;
    final isCredit = draft != null
        ? draft.due(subtotalSnapshot) > 0
        : credit || method == 'Credit';
    final discount = draft?.discount ?? _orderDiscount;
    final invoicePayments = draft?.payments(subtotalSnapshot);
    final paymentLabel = invoicePayments == null
        ? (isCredit ? 'Credit' : method)
        : invoicePayments.map((p) => p['paymentMethod']).join(' + ');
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
    final currentProducts = await MasterSqliteDb.instance.getProductsById({
      for (final line in _cart)
        if (line.productId.isNotEmpty) line.productId,
    });
    if (!mounted) return;
    final checked = <String>{};
    for (final line in _cart) {
      if (!checked.add(line.productId)) continue;
      final inDeal = dealProductIds.contains(line.productId);
      final raw =
          currentProducts[line.productId] ?? (inDeal ? null : line.productRaw);
      if (inDeal && (raw == null || !isDealComponent(raw))) {
        _toast(
          '${line.name} is no longer available. Remove its deal to continue.',
        );
        return;
      }
      if (raw == null) continue;
      if (raw['isActive'] == false || raw['isDeleted'] == true) {
        _toast('${line.name} is inactive. Remove it to continue.');
        return;
      }
      final product = _mapProduct(
        raw,
        stock: inDeal ? (raw['stockQuantity'] as num).toDouble() : null,
      );
      final available = product.stock;
      if (_totalCartQty(product) > _saleLimit(product) + 1e-9) {
        _toast(
          'Insufficient stock for "${line.name}" — only ${_formatSellQty(available, product.salesUnit)} available',
        );
        return;
      }
    }
    final paidAmount =
        draft?.paid(subtotalSnapshot) ?? (isCredit ? 0.0 : amount);
    final shift = await LocalDb.instance.getActiveShift();
    final printFlow = await PosDataService.instance.getPostSalePrintFlow();
    String? tokenNumber;
    if (printFlow == 'token' && widget.editSale == null) {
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
    final payload = <String, dynamic>{
      'shiftId': shift?['id'],
      'terminalId': shift?['terminalId'],
      'locationId': shift?['locationId'],
      'customerName': _customerName ?? 'Walk-in Customer',
      if (_customerId != null) 'customerId': _customerId,
      if (_customerPhone.isNotEmpty) 'customerPhone': _customerPhone,
      'paymentMethod': paymentLabel,
      'isCredit': isCredit,
      'total': totalSnapshot,
      'grandTotal': totalSnapshot,
      'subtotal': subtotalSnapshot,
      'discountTotal': discount,
      'taxTotal': draft?.tax(subtotalSnapshot) ?? 0,
      if (draft != null) ...{
        'additionalCharges': {...draft.charges},
        'invoiceDetails': {
          if(_customerId!=null) 'billingName':draft.billingName.trim(),
          if(_customerId!=null) 'billingNumber':draft.billingNumber.trim(),
          'invoiceTaxRate': draft.taxRate,
          if (_cart.any((line) => line.count > 0))
            'lineCounts': [for (final line in _cart) line.count],
          if (_partyBalance != null) 'previousBalance': _partyBalance,
          if (draft.transport.isNotEmpty) 'transport': {...draft.transport},
          'paymentMethod': paymentLabel,
        },
        'balanceDue': draft.due(subtotalSnapshot),
        'notes': draft.note.trim(),
      },
      'paidAmount': paidAmount,
      'amountPaid': paidAmount,
      'changeAmount': isCredit
          ? 0.0
          : (amount - totalSnapshot).clamp(0.0, double.infinity),
      'payments':
          invoicePayments ??
          [
            {
              'paymentMethod': isCredit ? 'Credit' : method,
              'amount': isCredit ? totalSnapshot : amount,
              'reference': '',
            },
          ],
      'items': itemsSnapshot,
      if (dealSnapshot.isNotEmpty) 'deals': dealSnapshot,
      'tokenNumber': ?tokenNumber,
    };
    final service = PosDataService.instance;
    if (widget.editSale == null) {
      final fingerprint = jsonEncode({...payload, 'tokenNumber': null});
      if (_saleFingerprint != fingerprint) {
        _saleFingerprint = fingerprint;
        _saleRequestId = const Uuid().v4();
      }
      payload['id'] = _saleRequestId;
    }
    final res = widget.editSale == null
        ? await service.completeSale(payload, stockPolicy: _stockPolicy)
        : await service.updateSale(
            widget.editSale!,
            payload,
            stockPolicy: _stockPolicy,
          );
    debugPrint('SALE result success=${res.success} message=${res.message}');
    if (!mounted) return;
    if (!res.success) {
      _toast(
        res.message.isNotEmpty ? res.message : 'Sale failed — please try again',
      );
      return;
    }
    if (widget.editSale != null) {
      Navigator.pop(context, true);
      return;
    }
    final saleMap = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};
    final receiptSale = _buildReceiptSale(
      saleMap: {
        ...saleMap,
        'customerPhone': saleMap['customerPhone'] ?? _customerPhone,
        'invoiceDetails': {
          ...ReceiptSaleData.detailsFrom(payload),
          ...ReceiptSaleData.detailsFrom(saleMap),
        },
        'additionalCharges': {
          ...ReceiptSaleData.chargesFrom(payload),
          ...ReceiptSaleData.chargesFrom(saleMap),
        },
      },
      shift: shift,
      customerName: _customerName ?? 'Walk-in Customer',
      paymentMethod: paymentLabel,
      subtotal: subtotalSnapshot,
      discount: discount,
      total: totalSnapshot,
      paidAmount: paidAmount,
      changeAmount: isCredit
          ? 0.0
          : (amount - totalSnapshot).clamp(0.0, double.infinity),
      items: itemsSnapshot,
    );
    if (!_fullSale) Navigator.pop(context);
    _clearCart();
    _loadCatalog();
    if (!_invoiceMode && !_isWide(context)) _mobileTab.animateTo(0);
    if (!mounted) return;
    if (another) return;
    if (printFlow == 'token' &&
        (tokenNumber ?? '').toString().trim().isNotEmpty) {
      await _openSaleToken(
        receiptSale,
        (tokenNumber ?? saleMap['tokenNumber'] ?? '').toString(),
      );
    } else {
      await _openSaleReceipt(receiptSale);
    }
  }

  Future<List<Map<String, dynamic>>> _findSuppliers(String query) async {
    final suppliers = await PosDataService.instance.loadSuppliers();
    final matches = PartySearch(query);
    return suppliers
        .where(
          (row) => matches.matches(
            [row['name'], row['email'], row['code']],
            phones: [row['phone']],
          ),
        )
        .map((row) => {...row, 'id': row['id'] ?? row['_id']})
        .toList();
  }

  Future<void> _savePurchase(InvoiceDraft draft, bool another) async {
    if (_customerId == null || _cart.isEmpty) return;
    if (_cart.any((line) => line.qty != line.qty.roundToDouble())) {
      _toast('Enter whole stock quantities.');
      return;
    }
    final shift = await LocalDb.instance.getActiveShift();
    final payload = {
      'supplierId': _customerId,
      'payCash': !draft.credit,
      'notes': draft.note,
      'locationId': shift?['locationId'],
      'items': [
        for (final line in _cart)
          {
            'productId': line.productId,
            'quantity': line.qty,
            'unitPrice': line.unitPrice,
            'discount': line.discountPct,
          },
      ],
    };
    final fingerprint = jsonEncode(payload);
    if (fingerprint != _saleFingerprint) {
      _saleFingerprint = fingerprint;
      _saleRequestId = const Uuid().v4();
    }
    final response = await PosDataService.instance.createPurchase({
      ...payload,
      'id': _saleRequestId,
    });
    if (!mounted) return;
    if (!response.success) {
      _toast(
        response.message.isEmpty
            ? 'Could not save purchase invoice.'
            : response.message,
      );
      return;
    }
    _toast('Purchase invoice saved.');
    if (!another) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _cart.clear();
      _customerId = _customerName = null;
      _invoiceDraft = null;
      _saleFingerprint = _saleRequestId = null;
    });
  }

  PosProduct _purchaseProduct(Map<String, dynamic> raw) {
    final unit = (raw['stockUnitName'] ?? raw['stockUnit'] ?? 'Pcs').toString();
    return _mapProduct({
      ...raw,
      'sellingPrice': raw['costPrice'] ?? 0,
      'price': raw['costPrice'] ?? 0,
      'salesUnitName': unit,
      'salesUnit': unit,
      'salesConversionFactor': 1,
      'conversionFactor': 1,
      'allowFractionalQty': false,
      'wholesalePrice': 0,
      'minWholesaleQty': 0,
      'units': [],
      'productUnits': [],
    });
  }

  Widget _invoicePage(
    BuildContext routeContext,
    StateSetter refresh,
    Map<String, dynamic> settings,
    bool taxEnabled,
    bool credit,
  ) {
    final draft = _invoiceDraft ??= (InvoiceDraft(
      credit: widget.purchase || credit,
      discount: _orderDiscount,
    )..billingName=(_customerName ?? '')..billingNumber=_customerPhone);
    if (credit) draft.credit = true;
    if (!draft.editedDiscount) draft.discount = _orderDiscount;
    final original = widget.editSale;
    final number = original == null
        ? 'Assigned on save'
        : (original['invoiceNumber'] ?? original['id']).toString();
    return InvoiceCheckoutScreen(
      key: ObjectKey(draft),
      purchase: widget.purchase,
      searchSuppliers: widget.purchase ? _findSuppliers : null,
      onChargeSettings: (flags) {
        _saleSettings = {..._saleSettings, 'additionalCharges': flags};
      },
      onAddItems: _fullSale ? () => _openFullItem() : null,
      onScan: _fullSale ? () => _openFullItem(scan: true) : null,
      onMobileMode: _fullSale && original == null && !widget.purchase
          ? () => _chooseSaleMode(false)
          : null,
      onDiscount: (i, discount) {
        setState(() => _cart[i].discount = discount);
        refresh(() {});
      },
      lineDiscounts: [for (final line in _cart) line.discount],
      onPrice: (i, price) {
        setState(() {
          final line = _cart[i];
          line.manualPriceOverride = true;
          line.unitPrice = price;
          line.priceRevision++;
        });
        refresh(() {});
      },
      onEdit: (i) async {
        final line = _cart[i];
        if (_fullSale && line.deal == null) {
          await _openFullItem(editing: line);
          return;
        }
        final raw = line.productRaw;
        final product = raw == null
            ? PosProduct(
                id: line.productId,
                name: line.name,
                sku: line.sku ?? '',
                categoryId: '',
                price: line.unitPrice,
                trackStock: false,
                salesUnit: line.unitName,
              )
            : _mapProduct(raw);
        final result = await _askQtyAndPrice(product, editing: line);
        if (!mounted || !routeContext.mounted || result == null) return;
        setState(() {
          line.qty = result.qty;
          if (line.unitPrice != result.unitPrice) {
            line.manualPriceOverride = true;
          }
          line.unitPrice = result.unitPrice;
          line.priceRevision++;
        });
        refresh(() {});
      },
      onStepQty: (i, delta) {
        final line = _cart[i];
        final uom = _resolveUomFromLine(line);
        final step = delta < 0 ? -uom.step : uom.step;
        final next = _normalizeCartQty(line.qty + step);
        if (next <= 0) {
          _removeCartLine(line);
          if (_cart.isEmpty && !_fullSale) {
            _clearCart();
            Navigator.pop(routeContext);
            return;
          }
        } else {
          final raw = line.productRaw;
          if (raw != null && delta > 0) {
            final product = _mapProduct(raw);
            if (_totalCartQty(product, excluding: line) + next >
                _saleLimit(product) + 1e-9) {
              _toast(
                'Only ${_formatSellQty(product.stock, product.salesUnit)} available',
              );
              return;
            }
          }
          setState(() => line.applyQtyPricing(next));
        }
        refresh(() {});
      },
      onRemove: (i) {
        final line = _cart[i];
        final group = line.deal?.groupId;
        if (group == null) {
          _removeCartLine(line);
        } else {
          setState(() => _cart.removeWhere((l) => l.deal?.groupId == group));
        }
        if (_cart.isEmpty && !_fullSale) {
          _clearCart();
          Navigator.pop(routeContext);
        } else {
          refresh(() {});
        }
      },
      draft: draft,
      items: _cart.map(_saleItemPayload).toList(),
      subtotal: _subtotal,
      invoiceNumber: number,
      editDate: original == null
          ? null
          : DateTime.tryParse(
                  '${original['createdAt'] ?? original['date']}',
                )?.toLocal() ??
                DateTime.now(),
      flags: {
        if (!widget.purchase) ...PrintPreferenceService.flags(settings),
        if (original != null)
          for (final e in draft.charges.entries)
            if (e.value != 0) e.key: true,
      },
      taxEnabled: !widget.purchase && (taxEnabled || draft.taxRate != 0),
      canConfigure:
          !widget.purchase && AuthController.instance.canViewNavIndex(14),
      partyBalance: _partyBalance,
      showTransport: !widget.purchase,
      onBalance: (balance) => _partyBalance = balance,
      onRecord: _customerRecord,
      customer: _customerName,
      createCustomer:
          !widget.purchase && AuthController.instance.canViewNavIndex(5)
          ? _createCartCustomer
          : null,
      onCustomer: (name, id) => setState(() {
        _customerName = name;
        _customerId = id;
        if (name == null) _customerRecord({});
        draft.billingName=name ?? '';
        draft.billingNumber=name==null?'':_customerPhone;
        _customerCtrl.clear();
      }),
      onSubmit: (another) => widget.purchase
          ? _savePurchase(draft, another)
          : _submitSale(
              draft.method,
              draft.paid(_subtotal),
              draft: draft,
              another: another,
            ),
    );
  }

  Future<void> _openFullItem({CartLine? editing, bool scan = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullSaleItemPage(
          editing: editing,
          purchase: widget.purchase,
          scan: scan,
          create: !widget.purchase && AuthController.instance.canViewNavIndex(8)
              ? (query) => _showAddSheet(item: true, initialName: query)
              : null,
          product: widget.purchase ? _purchaseProduct : _mapProduct,
          available: (p) => widget.purchase
              ? double.infinity
              : _saleLimit(p) - _totalCartQty(p, excluding: editing),
          save: (line) {
            if (!mounted) return;
            setState(() {
              if (editing == null) {
                _cart.add(line);
              } else {
                final index = _cart.indexOf(editing);
                if (index >= 0) _cart[index] = line;
              }
            });
          },
        ),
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
    final cashier =
        (user?['name'] ??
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
      customerPhone: (saleMap['customerPhone'] ?? '').toString(),
      invoiceDetails: ReceiptSaleData.detailsFrom(saleMap),
      cashierName: cashier,
      terminalName: terminalName,
      paymentMethod: paymentMethod,
      subtotal: subtotal,
      charges: ReceiptSaleData.chargesFrom(saleMap),
      note: (saleMap['notes'] ?? '').toString(),
      discount: discount,
      tax: double.tryParse('${saleMap['taxTotal'] ?? 0}') ?? 0,
      total: total,
      amountPaid: paidAmount,
      change: changeAmount,
      items: items.map((i) {
        final cat = _rootCategoryOf(
          categoryId: (i['categoryId'] ?? '').toString(),
          categoryName: (i['categoryName'] ?? '').toString(),
        );
        return ReceiptLineItem(
          description:(i['description'] ?? i['notes'] ?? '').toString(),
          name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
          sku: (i['sku'] ?? '').toString(),
          unitName: (i['unitName'] ?? 'Pcs').toString(),
          qty: double.tryParse('${i['quantity'] ?? i['qty'] ?? 0}') ?? 0,
          unitPrice: double.tryParse('${i['unitPrice'] ?? 0}') ?? 0,
          total: double.tryParse('${i['lineTotal'] ?? i['total'] ?? 0}') ?? 0,
          categoryId: cat.id,
          categoryName: cat.name,
        );
      }).toList(),
    );
  }

  /// Shows post-sale receipt modal — mirrors desktop `openSaleReceipt`.
  Future<void> _openSaleReceipt(ReceiptSaleData sale) async {
    final settings = await PosDataService.instance.getPosSettings();
    final service = SalePrintService.instance;
    final invoice = settings['salePrintMode'] == 'report';
    final template = invoice
        ? null
        : await ReceiptService.instance.loadTemplate();
    if (!mounted) return;
    final pdf = invoice ? service.buildNewSaleInvoice(sale) : null;

    var sharingInvoice = false;
    Future<void> shareInvoice(BuildContext sheet) async {
      if (sharingInvoice) return;
      sharingInvoice = true;
      try {
        final format = await pickShareFormat(sheet, title: 'Share invoice');
        if (format == null || !sheet.mounted) return;
        final box = sheet.findRenderObject() as RenderBox;
        final origin = box.localToGlobal(Offset.zero) & box.size;
        final bytes = await service.buildNewSaleInvoice(sale);
        if (!sheet.mounted) return;
        await InvoiceShareService.share(bytes, sale.invoiceNumber, origin, partyName:sale.customerName,
            format: format);
      } catch (_) {
        if (mounted) _toast('Could not share the invoice. Your sale is saved.');
      } finally {
        sharingInvoice = false;
      }
    }

    var autoPrint = settings['autoPrintThermal'] == true;

    Future<void> printBill() async {
      try {
        if (pdf != null) {
          await service.printInvoicePdf(
            await pdf,
            InvoiceShareService.partyFilename(sale.customerName),
          );
        } else {
          await ReceiptService.instance.printThermalReceipt(
            sale: sale,
            template: template!,
          );
        }
      } catch (_) {
        if (mounted) _toast('Could not print the bill. Please try again.');
      }
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        if (autoPrint) {
          autoPrint = false;
          WidgetsBinding.instance.addPostFrameCallback((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 350));
            if (ctx.mounted) await printBill();
          });
        }
        if (pdf != null) {
          return SaleDoneSheet(sale: sale, pdf: pdf, onPrint: printBill);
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
                        Expanded(
                          child: Text(
                            'Sale receipt',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: SellColors.ink,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Share invoice',
                          onPressed: () => shareInvoice(ctx),
                          icon: const Icon(Icons.share_outlined),
                        ),
                        TextButton.icon(
                          onPressed: printBill,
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
                        OutlinedButton.icon(
                          onPressed: () => DocumentPreviewScreen.open(
                            ctx,
                            reference: sale.invoiceNumber,
                            partyName: sale.customerName,
                            loadPdf: () => service.buildNewSaleInvoice(sale),
                          ),
                          icon: const Icon(Icons.visibility_outlined),
                          label: const Text('Preview invoice'),
                        ),
                        const SizedBox(height: 8),
                        PosReceiptPaper(template: template!, sale: sale),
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
    final tokenCfg = await PosDataService.instance.getRestaurantTokenSettings();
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
    final maxQty = _saleLimit(p);
    if (maxQty <= 0) {
      _toast('Out of stock: ${p.name}');
      return null;
    }
    final quick = uom.allowFractional
        ? _weightQuickAmounts(uom.salesUnit)
        : const [1.0, 2.0, 3.0, 5.0, 10.0];
    final existing = _cart
        .where(
          (l) =>
              l.productId == p.id &&
              l.unitName == p.salesUnit &&
              l.deal == null,
        )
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
                  '${p.trackStock ? ' · Available ${_formatSellQty(p.stock, uom.salesUnit)}' : ''}',
                  style: const TextStyle(
                    color: SellColors.muted,
                    fontSize: 12.5,
                  ),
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
                      .where((n) => n <= maxQty)
                      .map(
                        (n) => ActionChip(
                          label: Text(_formatSellQty(n, uom.salesUnit)),
                          onPressed: () {
                            qtyCtrl.text = n % 1 == 0
                                ? n.toStringAsFixed(0)
                                : n.toStringAsFixed(n * 100 % 1 == 0 ? 1 : 2);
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
                      if (q <= 0 || (!uom.allowFractional && q % 1 != 0)) {
                        _toast('Enter a valid quantity in ${uom.salesUnit}');
                        return;
                      }
                      if (q > maxQty + 1e-9) {
                        _toast(
                          'Only ${_formatSellQty(p.stock, uom.salesUnit)} available',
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
      trackStock:
          raw['trackInventory'] != false &&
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
    if (_totalCartQty(product, excluding: line) + qty >
        _saleLimit(product) + 1e-9) {
      _toast(
        'Only ${_formatSellQty(product.stock, product.salesUnit)} available',
      );
      return;
    }
    setState(() => line.applyQtyPricing(qty));
  }

  Future<({double qty, double unitPrice})?> _askQtyAndPrice(
    PosProduct p, {
    CartLine? editing,
  }) async {
    final uom = _resolveUom(p);
    final qtyCtrl = TextEditingController(
      text: editing != null
          ? _formatSellQty(editing.qty, '')
          : uom.allowFractional
          ? ''
          : '1',
    );
    final price = editing?.unitPrice ?? p.price;
    final priceCtrl = TextEditingController(
      text: price % 1 == 0
          ? price.toStringAsFixed(0)
          : price.toStringAsFixed(2),
    );
    final maxQty = _saleLimit(p) - _totalCartQty(p, excluding: editing);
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
            child: SingleChildScrollView(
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
                    'Catalog ${_pkr(p.price)} / ${uom.salesUnit}'
                    '${p.trackStock ? ' · Stock ${_formatSellQty(p.stock, uom.salesUnit)}' : ''}',
                    style: const TextStyle(
                      color: SellColors.muted,
                      fontSize: 13,
                    ),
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
                          : (maxQty.isFinite
                                ? 'Max ${_formatSellQty(maxQty, p.salesUnit)} available'
                                : null),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: quick
                        .where((n) => n <= maxQty)
                        .map(
                          (n) => ActionChip(
                            label: Text(_formatSellQty(n, uom.salesUnit)),
                            onPressed: () {
                              qtyCtrl.text = n % 1 == 0
                                  ? n.toStringAsFixed(0)
                                  : n.toStringAsFixed(n * 100 % 1 == 0 ? 1 : 2);
                            },
                          ),
                        )
                        .toList(),
                  ),
                  if (maxQty <= 0)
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
                        if (q <= 0 || (!uom.allowFractional && q % 1 != 0)) {
                          _toast('Enter a valid quantity in ${uom.salesUnit}');
                          return;
                        }
                        if (price < 0) {
                          _toast('Price cannot be negative');
                          return;
                        }
                        if (q > maxQty + 1e-9) {
                          _toast(
                            'Only ${_formatSellQty(p.stock, uom.salesUnit)} of "${p.name}" available',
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
                      child: Text(
                        editing == null ? 'Add to cart' : 'Update item',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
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
      _searchCtrl.clear();
      if (alternateSaleUnits(product.raw).isNotEmpty) {
        await _onProductTap(product);
      } else {
        _addToCart(product, 1);
      }
    } else {
      _toast('No product for code: $trimmed');
    }
  }

  Future<void> _openCameraScanner() async {
    final scanned = await BarcodeScannerPage.scan(
      context,
      title: 'Scan Product Barcode / QR',
      subtitle: 'Point camera at the product barcode or QR code',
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
        if (widget.editSale != null && !_editReady) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (_settingsReady && _fullSale) {
          return _invoicePage(
            context,
            (_) {},
            _saleSettings,
            _fullTaxEnabled,
            false,
          );
        }
        final wide = _isWide(context);
        final body = !_settingsReady
            ? const Center(child: CircularProgressIndicator())
            : _invoiceMode
            ? _productBrowser()
            : wide
            ? _tabletLayout()
            : _mobileLayout();

        if (widget.embedded) {
          return ColoredBox(color: SellColors.bg, child: body);
        }

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            foregroundColor: SellColors.ink,
            centerTitle: false,
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.t(
                    _invoiceMode
                        ? 'Browse'
                        : _isRestaurant
                        ? 'New Order'
                        : 'Mobile POS',
                  ),
                ),
                if (_invoiceMode && _customerName != null)
                  Text(
                    _customerName!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xff08786a),
                    ),
                  ),
              ],
            ),
            actions: [
              SaleMenu(
                tooltip: context.t('Settings'),
                onSelected: (action) async {
                  if (action == 'full' || action == 'mobile') {
                    await _chooseSaleMode(action == 'full');
                  } else if (action == 'charges') {
                    await openChargeSettings(context);
                  } else if (action == 'shift') {
                    ShiftActions.promptCloseShift(context);
                  } else if (action == 'language') {
                    showLanguageSheet(context);
                  } else {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const SettingsScreen(embedded: false),
                      ),
                    );
                    if (mounted) await _loadSaleSettings();
                  }
                },
                full: widget.editSale == null ? false : null,
                canConfigure: AuthController.instance.canViewNavIndex(14),
                extra: {
                  if (AuthController.instance.canViewNavIndex(14))
                    'settings': (
                      Icons.settings_outlined,
                      context.t('Settings'),
                    ),
                  'language': (Icons.language_rounded, context.t('Language')),
                  'shift': (
                    Icons.schedule_rounded,
                    context.t('SHIFT OPEN · CLOSE'),
                  ),
                },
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
            labelColor: _blue,
            unselectedLabelColor: SellColors.muted,
            indicatorColor: _blue,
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
                          color: _blue,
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
  static const _blue = Color(0xFF0075CE);
  static const _lightBlue = Color(0xFFE4F3FF);
  static const _paleBlue = Color(0xFFF4FAFF);
  static const _outline = Color(0xFFDADAE5);

  Future<bool?> _taxEnabled() async {
    final auth = AuthController.instance;
    final key = 'sale_tax_enabled_${auth.activeCompanyId}';
    final db = MasterSqliteDb.instance;
    final token = auth.session?.accessToken ?? '';
    if (token.isNotEmpty) {
      try {
        final res = await PosApiService.instance
            .fetchTaxContext(token)
            .timeout(const Duration(seconds: 3));
        if (res.success && res.data is Map) {
          final enabled = (res.data as Map)['enabled'] != false;
          try {
            await db.setSyncMeta(key, enabled.toString());
          } catch (_) {
            // The current response is usable even if the offline cache fails.
          }
          return enabled;
        }
      } catch (_) {
        // Use the last confirmed company setting when offline.
      }
    }
    return bool.tryParse(await db.getSyncMeta(key) ?? '');
  }

  Future<PosProduct?> _showAddSheet({
    required bool item,
    String initialName = '',
  }) async {
    PosProduct? created;
    final categories = <String, String>{
      for (final root in _rootCats) ...{
        root.id: root.name,
        if (item)
          for (final sub in _childrenOf(root.id))
            sub.id: '${root.name} / ${sub.name}',
      },
    };
    final tax = item ? _taxEnabled() : null;
    String? selected;
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => SaleAddSheet(
        initialName: initialName,
        categories: categories,
        initialCategory: categories.containsKey(_categoryId)
            ? _categoryId
            : null,
        taxEnabled: tax,
        onSave: (values) async {
          final stamp = DateTime.now().microsecondsSinceEpoch;
          final service = PosDataService.instance;
          if (!item) {
            selected = 'local-cat-$stamp';
            final result = await service.saveCategory({
              ...values,
              'id': selected,
            });
            if (!result.success) throw StateError(result.message);
            return;
          }
          selected = values['categoryId'] as String?;
          final category = _liveCategories
              .where((c) => c.id == selected)
              .firstOrNull;
          final parent = _liveCategories
              .where((c) => c.id == category?.parentId)
              .firstOrNull;
          final result = await service.saveProduct({
            'id': 'local-prod-$stamp',
            'sku': 'POS-$stamp',
            'productType': 'Physical',
            'itemType': _isRestaurant ? 'MENU_ITEM' : 'READY_ITEM',
            'isActive': true,
            'showInPos': true,
            'trackInventory': false,
            'trackStock': false,
            'unit': 'Pcs',
            'stockUnit': 'Pcs',
            'salesUnit': 'Pcs',
            'salesConversionFactor': 1,
            ...values,
            'costPrice': 0,
            'stockQuantity': 0,
            'categoryName': parent?.name ?? category?.name ?? '',
            if (parent != null) ...{
              'categoryId': parent.id,
              'subcategoryId': category!.id,
              'subCategoryId': category.id,
              'subCategoryName': category.name,
            },
          });
          if (!result.success) throw StateError(result.message);
          created = _mapProduct(Map<String, dynamic>.from(result.data as Map));
        },
      ),
    );
    if (!mounted || saved != true) return null;
    _searchCtrl.clear();
    _searchDebounce?.cancel();
    setState(() => _categoryId = selected);
    if (_productScrollCtrl.hasClients) _productScrollCtrl.jumpTo(0);
    await _loadCatalog();
    _toast(item ? 'Item saved' : 'Category saved');
    return created;
  }

  Widget _productBrowser() {
    final auth = AuthController.instance;
    final root = _topCat;
    Widget chip(String label, String? id) {
      final active = _categoryId == id;
      return Padding(
        padding: const EdgeInsetsDirectional.only(end: 9),
        child: ChoiceChip(
          label: Text(label),
          selected: active,
          showCheckmark: false,
          backgroundColor: Colors.white,
          selectedColor: _lightBlue,
          labelStyle: TextStyle(
            color: active ? _blue : SellColors.muted,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
          ),
          shape: const StadiumBorder(),
          side: BorderSide(color: active ? _blue : _outline, width: 1.4),
          onSelected: (_) {
            _searchCtrl.clear();
            if (_productScrollCtrl.hasClients) _productScrollCtrl.jumpTo(0);
            if (id == null) {
              _goRoot();
            } else {
              _openCategory(id);
            }
          },
        ),
      );
    }

    return Material(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    style: const TextStyle(fontSize: 14),
                    onSubmitted: _showDeals ? null : _handleScan,
                    decoration: InputDecoration(
                      hintText: context.t(
                        _showDeals ? 'Search deals' : 'Search any item or code',
                      ),
                      hintMaxLines: 1,
                      prefixIcon: const Icon(Icons.search, color: _blue),
                      suffixIcon: _showDeals
                          ? null
                          : IconButton(
                              tooltip: 'Scan barcode or QR',
                              icon: const Icon(
                                Icons.qr_code_scanner,
                                color: _blue,
                              ),
                              onPressed: _openCameraScanner,
                            ),
                      contentPadding: EdgeInsets.zero,
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: _outline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                        borderSide: const BorderSide(color: _blue),
                      ),
                    ),
                  ),
                ),
                if (auth.canViewNavIndex(8)) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _blue,
                      minimumSize: const Size(56, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      side: const BorderSide(color: _outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    onPressed: () => _showAddSheet(item: true),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add, size: 19),
                        Text(
                          context.t('Add'),
                          style: const TextStyle(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      chip(context.t('All'), null),
                      if (_showDealsNav)
                        chip(context.t('Deals'), _dealsCategoryId),
                      for (final c in _rootCats) ...[
                        chip(c.name, c.id),
                        if (root?.id == c.id)
                          for (final sub in _childrenOf(c.id))
                            chip(sub.name, sub.id),
                      ],
                      if (auth.canViewNavIndex(7))
                        ActionChip(
                          avatar: const Icon(Icons.add, color: _blue, size: 18),
                          label: Text(
                            context.t('Add Category'),
                            style: const TextStyle(color: _blue),
                          ),
                          onPressed: () => _showAddSheet(item: false),
                          shape: const StadiumBorder(),
                          side: const BorderSide(color: _outline),
                          backgroundColor: Colors.white,
                        ),
                    ],
                  ),
                ),
              ),
              if (!_showDeals)
                for (final list in [false, true])
                  IconButton(
                    tooltip: list ? 'List view' : 'Card view',
                    isSelected: _listView == list,
                    color: _listView == list ? _blue : SellColors.muted,
                    icon: Icon(
                      list ? Icons.view_list_rounded : Icons.grid_view_rounded,
                    ),
                    onPressed: () {
                      if (_listView == list) return;
                      if (_productScrollCtrl.hasClients) {
                        _productScrollCtrl.jumpTo(0);
                      }
                      setState(() => _listView = list);
                    },
                  ),
            ],
          ),
          Expanded(
            child: _showDeals ? _dealList() : _productGrid(_visibleProducts),
          ),
          if (_invoiceMode && _cart.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              child: FilledButton.icon(
                onPressed: () => _checkout(),
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text('View Sale (${_cart.length})'),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dealList() {
    final deals = _deals
        .where((deal) => matchesCatalog(deal.label, _search))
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

    if (_listView) {
      return ListView.separated(
        controller: _productScrollCtrl,
        itemCount: products.length,
        separatorBuilder: (_, _) => const Divider(height: 1, indent: 78),
        itemBuilder: (_, i) {
          final p = products[i];
          final qty = _cartQtyForProduct(p);
          final out = _saleLimit(p) <= 0;
          return InkWell(
            onTap: out ? null : () => _onProductTap(p),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 52,
                    child: PosImageView(
                      source: p.image,
                      borderRadius: BorderRadius.circular(8),
                      fallback: const Icon(
                        Icons.inventory_2_outlined,
                        color: SellColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          [
                            if ('${p.raw['description'] ?? ''}'
                                .trim()
                                .isNotEmpty)
                              '${p.raw['description']}'.trim(),
                            if (p.trackStock) 'Stock: ${_catalogStock(p)}',
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 12,
                            color: SellColors.muted,
                          ),
                        ),
                        Text(
                          'Rs ${p.price.toStringAsFixed(p.price % 1 == 0 ? 0 : 2)}${hasPieceSales(p.raw) ? " / ${p.salesUnit} · Pcs" : ""}',
                          style: const TextStyle(
                            color: _blue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (qty > 0)
                    TextButton.icon(
                      icon: const Icon(Icons.remove_circle_outline),
                      label: Text(_formatSellQty(qty, '')),
                      onPressed: () =>
                          _setCartQtyForProduct(p, qty - _resolveUom(p).step),
                    ),
                  Icon(
                    out ? Icons.block : Icons.add_circle_outline,
                    color: out ? SellColors.muted : _blue,
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return LayoutBuilder(
      builder: (context, bounds) {
        const columns = 3;
        final width = (bounds.maxWidth - 28 - (columns - 1) * 10) / columns;
        final scale = MediaQuery.textScalerOf(context);
        return GridView.builder(
          controller: _productScrollCtrl,
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 16,
            crossAxisSpacing: 10,
            mainAxisExtent:
                width * 1.4 +
                10 +
                scale.scale(12) * 1.35 +
                scale.scale(14) * 1.35,
          ),
          itemCount: products.length,
          itemBuilder: (_, i) {
            final p = products[i];
            final out = _saleLimit(p) <= 0;
            final qty = _cartQtyForProduct(p);
            final radius = BorderRadius.circular(9);
            return Tooltip(
              message: [
                p.name,
                if ('${p.raw['description'] ?? ''}'.trim().isNotEmpty)
                  '${p.raw['description']}'.trim(),
                if (p.trackStock) 'Stock: ${_catalogStock(p)}',
              ].join(' '),
              child: InkWell(
                onTap: out ? null : () => _onProductTap(p),
                borderRadius: radius,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              borderRadius: radius,
                              border: Border.all(
                                color: qty > 0 ? _blue : _outline,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: PosImageView(
                              source: p.image,
                              fallback: const Center(
                                child: Icon(
                                  Icons.image_rounded,
                                  color: Color(0xFFAFD9FF),
                                  size: 40,
                                ),
                              ),
                            ),
                          ),
                          if (qty > 0)
                            PositionedDirectional(
                              top: 3,
                              start: 3,
                              child: ActionChip(
                                visualDensity: VisualDensity.compact,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                padding: EdgeInsets.zero,
                                labelPadding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                ),
                                label: Text(
                                  '− ${_formatSellQty(qty, '')}',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: _blue,
                                  ),
                                ),
                                onPressed: () => _setCartQtyForProduct(
                                  p,
                                  qty - _resolveUom(p).step,
                                ),
                              ),
                            ),
                          PositionedDirectional(
                            bottom: 0,
                            end: 0,
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: _paleBlue,
                                borderRadius: radius,
                                border: Border.all(
                                  color: out ? SellColors.red : _blue,
                                ),
                              ),
                              child: Icon(
                                out ? Icons.block : Icons.add,
                                semanticLabel: out ? 'Out of stock' : 'Add',
                                color: out ? SellColors.red : _blue,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.35,
                        color: SellColors.ink,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Rs ${p.price.toStringAsFixed(p.price % 1 == 0 ? 0 : 2)}${hasPieceSales(p.raw) ? " / ${p.salesUnit} · Pcs" : ""}',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.35,
                          fontWeight: FontWeight.bold,
                          color: out ? SellColors.red : SellColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ── Cart pane ───────────────────────────────────────────────────────
  Future<Map<String, dynamic>> _createCartCustomer(
    String name,
    String phone,
  ) async {
    final result = await PosDataService.instance.createCustomer({
      'name': name,
      'phone': phone,
    });
    if (!result.success || result.data is! Map) {
      throw StateError(result.message);
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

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
          const Divider(height: 1, color: _outline),

          // Scrollable middle: restaurant panel + customer + cart lines.
          Expanded(
            child: CustomScrollView(
              slivers: [
                // Restaurant table / dine-in / kitchen notes panel — hidden for now.
                // Customer
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
                    child: CartCustomerSearch(
                      controller: _customerCtrl,
                      onBalance: (balance) => _partyBalance = balance,
                      onRecord: _customerRecord,
                      decoration: _fieldDeco(
                        hint: 'Search customer by name, phone or email',
                        icon: Icons.person_outline_rounded,
                      ),
                      search: (query) =>
                          PosDataService.instance.loadCustomers(query: query),
                      createCustomer: AuthController.instance.canViewNavIndex(5)
                          ? _createCartCustomer
                          : null,
                      onSelected: (name, id) => setState(() {
                        _customerName = name;
                        _customerId = id;
                      }),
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
                          color: _lightBlue,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBFDBFE)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.person, size: 18, color: _blue),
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
                                _customerId = null;
                                _partyBalance = null;
                                _customerRecord({});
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
                            controller: _customDescCtrl,
                            decoration: _fieldDeco(hint: 'Description'),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _customPriceCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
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
                              backgroundColor: _blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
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
                            color: _outline,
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
        color: _paleBlue,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _outline),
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
        color: _paleBlue,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      line.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    if (!_isRestaurant)
                      Text(
                        line.unitName,
                        style: const TextStyle(
                          color: SellColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    if (line.isWholesaleApplied)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xffd2f3ea),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Wholesale',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xff008c69),
                          ),
                        ),
                      ),
                  ],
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
          if ((line.description ?? '').isNotEmpty && !_isRestaurant)
            Text(
              line.description!,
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
                      setState(() => line.applyQtyPricing(next));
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
                  _qtyBtn(Icons.add, () {
                    final next = _normalizeCartQty(line.qty + step);
                    if (line.productRaw != null) {
                      final product = _mapProduct(line.productRaw!);
                      if (_totalCartQty(product, excluding: line) + next >
                          _saleLimit(product) + 1e-9) {
                        _toast('Not enough stock for another ${line.unitName}');
                        return;
                      }
                    }
                    setState(() => line.applyQtyPricing(next));
                  }),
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
                      color: _blue,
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
              Flexible(
                child: SizedBox(
                  width: 88,
                  height: 32,
                  child: TextFormField(
                    key: ValueKey('price-${line.id}-${line.priceRevision}'),
                    initialValue: line.unitPrice.toStringAsFixed(
                      line.unitPrice % 1 == 0 ? 0 : 2,
                    ),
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
                        borderSide: const BorderSide(color: _outline),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _outline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: const BorderSide(color: _blue),
                      ),
                    ),
                    onChanged: (v) {
                      final parsed = double.tryParse(v.trim());
                      if (parsed == null || parsed < 0) return;
                      setState(() {
                        line.manualPriceOverride = true;
                        line.unitPrice = parsed;
                      });
                    },
                    onFieldSubmitted: (v) {
                      final parsed =
                          double.tryParse(v.trim()) ?? line.unitPrice;
                      setState(() {
                        line.manualPriceOverride = true;
                        line.unitPrice = parsed < 0 ? 0 : parsed;
                      });
                    },
                  ),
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
                child: TextFormField(
                  key: ValueKey('disc-${line.id}-${line.discountPct}'),
                  initialValue: line.discountPct.toStringAsFixed(0),
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: _outline),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: _outline),
                    ),
                  ),
                  onFieldSubmitted: (v) {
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
          color: _lightBlue,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _blue),
        ),
        child: Icon(icon, size: 18, color: _blue),
      ),
    );
  }

  Widget _cartFooter() {
    final disabled = _cart.isEmpty || _addingDeal;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _outline)),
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
                        fillColor: _paleBlue,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        '-${_pkr(_orderDiscount)}',
                        style: const TextStyle(
                          color: SellColors.red,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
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
                  backgroundColor: _blue,
                  disabledBackgroundColor: _outline,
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
                        backgroundColor: _blue,
                        disabledBackgroundColor: _outline,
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
                        foregroundColor: _blue,
                        backgroundColor: _lightBlue,
                        side: BorderSide(color: disabled ? _outline : _blue),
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
              color: bold ? _blue : SellColors.ink,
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
        color: tinted ? _blue.withValues(alpha: 0.55) : SellColors.muted,
      ),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: tinted ? _blue : SellColors.muted),
      filled: true,
      fillColor: tinted ? _blue.withValues(alpha: 0.05) : _paleBlue,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: tinted ? _blue.withValues(alpha: 0.2) : _outline,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: tinted ? _blue.withValues(alpha: 0.2) : _outline,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _blue),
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
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                Text(
                  widget.creditMode ? 'Credit sale' : 'Checkout',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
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
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(
                        onPressed: () => setState(() {
                          _receivedCtrl.text = widget.total.toStringAsFixed(2);
                        }),
                        child: const Text('Exact amount'),
                      ),

                      Text(
                        'Change: ${_pkr(_change)}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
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
    return PopScope(
      canPop: !_submitting,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(top: false, child: content),
      ),
    );
  }
}
