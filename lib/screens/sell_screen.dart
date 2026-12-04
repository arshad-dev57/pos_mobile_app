import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/database/master_sqlite_db.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/restaurant_screen.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/receipt_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/barcode_scanner_page.dart';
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
    this.image = '',
    this.icon = Icons.inventory_2_outlined,
    this.raw = const {},
  });
}

class CartLine {
  final String id;
  final String productId;
  final String name;
  final String? sku;
  double qty;
  double unitPrice;
  double discountPct;
  final Map<String, dynamic>? productRaw;

  CartLine({
    required this.id,
    required this.productId,
    required this.name,
    this.sku,
    required this.qty,
    required this.unitPrice,
    this.discountPct = 0,
    this.productRaw,
  });

  double get lineGross => qty * unitPrice;
  double get lineTotal => lineGross * (1 - discountPct / 100);
}

// ── Dummy catalog ─────────────────────────────────────────────────────
const _categories = <PosCategory>[];

const _products = <PosProduct>[];

String _pkr(double v) => 'PKR ${v.toStringAsFixed(2)}';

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

  late TabController _mobileTab;

  String? _categoryId; // null = root categories
  String _search = '';
  String _scanStatus = 'Scanner ready — barcode scan karein';
  bool _scanOk = true;
  String _orderType = 'dine_in';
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
        if (mounted) _loadVisibleProducts(reset: true);
      });
    });
    _loadCatalog();
    final recall = HeldStore.pendingRecall;
    if (recall != null) {
      HeldStore.pendingRecall = null;
      for (final item in recall) {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}',
            productId: item.sku,
            name: item.name,
            sku: item.sku.isEmpty ? null : item.sku,
            qty: item.qty,
            unitPrice: item.unitPrice,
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
    super.dispose();
  }

  void _onSyncChanged() {
    if (!mounted) return;
    // Reload only when sync finishes — mid-sync catalog has products without stock.
    if (MasterSyncService.instance.isSyncing) return;
    _loadCatalog();
  }

  void _onProductScroll() {
    if (!_productScrollCtrl.hasClients ||
        _loadingMoreProducts ||
        !_hasMoreProducts) {
      return;
    }
    if (_productScrollCtrl.position.pixels >=
        _productScrollCtrl.position.maxScrollExtent - 300) {
      _loadVisibleProducts(reset: false);
    }
  }

  PosProduct _mapProduct(Map<String, dynamic> p) => PosProduct(
    id: (p['id'] ?? p['_id'] ?? '').toString(),
    name: (p['name'] ?? 'Product').toString(),
    sku: (p['sku'] ?? '').toString(),
    barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
    qrCode: (p['qrCode'] ?? p['qr_code'] ?? '').toString(),
    categoryId: (p['categoryId'] ?? p['subcategoryId'] ?? '').toString(),
    price: double.tryParse('${p['sellingPrice'] ?? p['price'] ?? 0}') ?? 0,
    stock: MasterSqliteDb.parseStockOf(p),
    trackStock: p['trackStock'] != false && p['trackInventory'] != false,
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

  List<String>? _activeCategoryIds() {
    if (_search.isNotEmpty || _categoryId == null) return null;
    final ids = <String>{_categoryId!};
    for (final c in _liveCategories) {
      if (c.parentId == _categoryId) ids.add(c.id);
    }
    return ids.toList();
  }

  Future<void> _loadVisibleProducts({bool reset = false}) async {
    if (_search.isEmpty && _categoryId == null) return;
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
      final mapped = prods
          .map(_mapProduct)
          .where((p) => p.id.isNotEmpty)
          .toList();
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

  Future<void> _loadCatalog() async {
    try {
      final cats = await PosDataService.instance.loadCategories();
      if (!mounted) return;
      setState(() {
        if (cats.isNotEmpty) {
          _liveCategories = cats
              .map(
                (c) => PosCategory(
                  id: (c['id'] ?? c['_id'] ?? '').toString(),
                  name: (c['name'] ?? 'Category').toString(),
                  parentId: c['parentId']?.toString(),
                  image: (c['image'] ?? c['imageUrl'] ?? '').toString(),
                ),
              )
              .where((c) => c.id.isNotEmpty)
              .toList();
        }
      });
      await _loadVisibleProducts(reset: true);
    } catch (_) {
      // keep existing cache/fallback
    }
  }

  // ── Derived ─────────────────────────────────────────────────────────
  List<PosCategory> get _rootCats =>
      _liveCategories.where((c) => c.parentId == null).toList();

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

  // Subcategories always belong to the top category, so they stay visible
  List<PosCategory> get _childCats {
    final top = _topCat;
    if (top == null) return const [];
    return _liveCategories.where((c) => c.parentId == top.id).toList();
  }

  List<PosProduct> get _visibleProducts {
    if (_search.isEmpty && _categoryId == null) return const [];
    return _liveProducts;
  }

  int get _itemCount => _cart.fold(0, (s, l) => s + l.qty.round());
  double get _subtotal => _cart.fold(0.0, (s, l) => s + l.lineTotal);

  double get _orderDiscount {
    final raw = double.tryParse(_discountCtrl.text.trim()) ?? 0;
    if (_discountMode == 'pct') {
      return (_subtotal * raw / 100).clamp(0, _subtotal);
    }
    return raw.clamp(0, _subtotal);
  }

  double get _grandTotal =>
      (_subtotal - _orderDiscount).clamp(0, double.infinity);

  // ── Cart ops ────────────────────────────────────────────────────────
  void _openCategory(String id) {
    setState(() => _categoryId = id);
    _loadVisibleProducts(reset: true);
  }

  void _goRoot() => setState(() {
    _categoryId = null;
    _liveProducts = const [];
  });

  Future<void> _onProductTap(PosProduct p) async {
    debugPrint('PRODUCT TAP id=${p.id} sku=${p.sku} stock=${p.stock}');
    debugPrint('PRODUCT RAW = ${p.raw}');
    if (p.trackStock && p.stock <= 0) {
      _toast('Out of stock: ${p.name}');
      return;
    }
    final qty = await _askQty(p);
    if (qty == null || qty <= 0) return;
    _addToCart(p, qty);
  }

  void _addToCart(PosProduct p, double qty) {
    if (p.trackStock && qty > 0) {
      final existing = _cart.where((l) => l.productId == p.id).toList();
      final currentInCart = existing.isNotEmpty ? existing.first.qty : 0;
      final newTotal = currentInCart + qty;
      if (newTotal > p.stock) {
        _toast(
          'Cannot add — only ${p.stock.toStringAsFixed(0)} unit(s) of "${p.name}" available (${currentInCart.toStringAsFixed(0)} already in cart)',
        );
        return;
      }
    }
    setState(() {
      final existing = _cart.where((l) => l.productId == p.id).toList();
      if (existing.isNotEmpty) {
        existing.first.qty += qty;
      } else {
        _cart.add(
          CartLine(
            id: 'L${DateTime.now().microsecondsSinceEpoch}',
            productId: p.id,
            name: p.name,
            sku: p.sku,
            qty: qty,
            unitPrice: p.price,
            productRaw: p.raw,
          ),
        );
      }
    });
    if (!_isWide(context) && mounted) {
      _mobileTab.animateTo(1);
    }
    _toast('${p.name} added');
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
        ),
      );
      _customNameCtrl.clear();
      _customPriceCtrl.clear();
      _customQtyCtrl.text = '1';
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
      _discountCtrl.text = '0';
      _customerName = null;
      _customerCtrl.clear();
    });
  }

  Future<void> _holdSale() async {
    if (_cart.isEmpty) return;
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
                qty: l.qty,
                unitPrice: l.unitPrice,
              ),
            )
            .toList(),
      ),
    );
    if (!mounted) return;
    _toast('Sale held ($_itemCount items) — Held tab me available');
    _clearCart();
  }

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
        'tableLabel': _tableCtrl.text.trim(),
        'orderType': _orderType,
        'notes': _orderNotesCtrl.text.trim(),
        if (shift?['locationId'] != null) 'locationId': shift!['locationId'],
        if (shift?['id'] != null) 'shiftId': shift!['id'],
        if (shift?['terminalId'] != null) 'terminalId': shift!['terminalId'],
        'clientRequestId': 'pos-m-${DateTime.now().millisecondsSinceEpoch}',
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

  Map<String, dynamic> _saleItemPayload(CartLine l) {
    final raw = l.productRaw ?? const <String, dynamic>{};
    final isCustom = l.productId.isEmpty || l.productId == 'custom';
    final stockUnit =
        (raw['stockUnitName'] ?? raw['stockUnit'] ?? raw['unit'] ?? 'Pcs')
            .toString();
    final salesUnit =
        (raw['salesUnitName'] ??
                raw['unitName'] ??
                raw['salesUnit'] ??
                stockUnit)
            .toString();
    final factor =
        double.tryParse(
          '${raw['salesConversionFactor'] ?? raw['conversionFactor'] ?? 1}',
        ) ??
        1;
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
    };
  }

  void _checkout({bool credit = false}) {
    if (_cart.isEmpty) return;
    final totalSnapshot = _grandTotal;
    final itemsSnapshot = _cart.map(_saleItemPayload).toList();
    final subtotalSnapshot = _cart.fold(0.0, (s, l) => s + l.lineTotal);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CheckoutSheet(
        total: totalSnapshot,
        customer: _customerName,
        creditMode: credit,
        onSubmit: (method, amount) async {
          final isCredit = credit || method == 'Credit';
          if (!isCredit && amount < totalSnapshot) {
            _toast('Insufficient payment — need ${_pkr(totalSnapshot)}');
            return;
          }
          // Stock validation: ensure cart qty does not exceed available stock
          for (final l in _cart) {
            final raw = l.productRaw ?? const <String, dynamic>{};
            final trackStock =
                raw['trackStock'] != false && raw['trackInventory'] != false;
            if (!trackStock) continue;
            final available = MasterSqliteDb.parseStockOf(raw);
            if (l.qty > available && available >= 0) {
              _toast(
                'Insufficient stock for "${l.name}" — only ${available.toStringAsFixed(0)} available',
              );
              return;
            }
          }
          final paidAmount = isCredit ? 0.0 : amount;
          final shift = await LocalDb.instance.getActiveShift();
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
          await _openSaleReceipt(receiptSale);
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
            (i) => ReceiptLineItem(
              name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
              sku: (i['sku'] ?? '').toString(),
              qty: double.tryParse('${i['quantity'] ?? i['qty'] ?? 0}') ?? 0,
              unitPrice: double.tryParse('${i['unitPrice'] ?? 0}') ?? 0,
              total: double.tryParse('${i['lineTotal'] ?? i['total'] ?? 0}') ??
                  0,
            ),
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
              await ReceiptService.instance.printThermalReceipt(
                sale: sale,
                template: template,
              );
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
                          onPressed: () => ReceiptService.instance
                              .printThermalReceipt(
                                sale: sale,
                                template: template,
                              ),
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

  Future<double?> _askQty(PosProduct p) async {
    final ctrl = TextEditingController(text: '1');
    final maxQty = p.trackStock ? p.stock : double.infinity;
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
                  p.name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${p.sku} · ${_pkr(p.price)}'
                  '${p.trackStock ? ' · Stock ${p.stock.toStringAsFixed(0)}' : ''}',
                  style: const TextStyle(color: SellColors.muted, fontSize: 13),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Quantity',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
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
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    hintText: p.trackStock
                        ? 'Max ${p.stock.toStringAsFixed(0)} available'
                        : null,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [1, 2, 3, 5, 10]
                      .where((n) => !p.trackStock || n <= maxQty)
                      .map(
                        (n) => ActionChip(
                          label: Text('$n'),
                          onPressed: () => ctrl.text = '$n',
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
                      final q = double.tryParse(ctrl.text.trim()) ?? 0;
                      if (q <= 0) {
                        _toast('Enter a valid quantity');
                        return;
                      }
                      if (p.trackStock && q > maxQty) {
                        _toast(
                          'Only ${maxQty.toStringAsFixed(0)} unit(s) of "${p.name}" available',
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
    if (match != null) {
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
    final wide = _isWide(context);
    final body = wide ? _tabletLayout() : _mobileLayout();

    if (widget.embedded) {
      return ColoredBox(color: SellColors.bg, child: body);
    }

    return Scaffold(
      backgroundColor: SellColors.bg,
      appBar: AppBar(
        backgroundColor: SellColors.brand,
        foregroundColor: Colors.white,
        title: const Text('New Sale'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: SellColors.green.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'SHIFT OPEN',
                  style: TextStyle(
                    color: Color(0xFF6EE7B7),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: body,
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
              const Tab(text: 'Browse'),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Cart'),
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
    final searching = _search.isNotEmpty;
    final showCats = !searching && _categoryId == null;
    final products = _visibleProducts;
    final children = _childCats;

    return Column(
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
                        hint: _isRestaurant
                            ? 'Search menu items or category...'
                            : 'Search by name, SKU or category...',
                        icon: Icons.search_rounded,
                      ),
                    ),
                  ),
                  if (_isRestaurant) ...[
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RestaurantModuleScreen(
                              initialSection: 'ready',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.room_service_rounded, size: 17),
                      label: const Text('Ready'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFC2410C),
                        side: const BorderSide(color: Color(0xFFFDBA74)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (AuthController.instance.isManagerUser()) ...[
                      const SizedBox(width: 6),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RestaurantModuleScreen(
                                initialSection: 'kds',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.soup_kitchen_rounded, size: 17),
                        label: const Text('KDS'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SellColors.brand,
                          side: const BorderSide(color: SellColors.line),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ] else ...[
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
              if (!showCats && !searching) ...[
                const SizedBox(height: 10),
                _categoryBar(children),
              ],
            ],
          ),
        ),
        Expanded(
          child: showCats
              ? _categoryGrid(_rootCats)
              : _productGrid(products, showBack: !searching),
        ),
      ],
    );
  }

  Widget _categoryBar(List<PosCategory> children) {
    final top = _topCat;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Breadcrumb
        SizedBox(
          height: 28,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Center(child: _crumb('All Categories', onTap: _goRoot)),
              if (top != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: SellColors.muted,
                  ),
                ),
                Center(
                  child: _crumb(
                    top.name,
                    active: true,
                    onTap: () => _openCategory(top.id),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Subcategory chips (small horizontal buttons)
        if (top != null && children.isNotEmpty) ...[
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: children.length + 1,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final bool isAll = i == 0;
                final String id = isAll ? top.id : children[i - 1].id;
                final String label = isAll ? 'All' : children[i - 1].name;
                final bool selected = _categoryId == id;
                return GestureDetector(
                  onTap: () => _openCategory(id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected ? SellColors.brand : SellColors.bg,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? SellColors.brand : SellColors.line,
                      ),
                    ),
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : SellColors.ink,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
  }

  Widget _crumb(
    String label, {
    bool active = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: active ? SellColors.brand : SellColors.muted,
        ),
      ),
    );
  }

  Widget _categoryGrid(List<PosCategory> cats) {
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 150,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemCount: cats.length,
      itemBuilder: (_, i) {
        final c = cats[i];
        final pastel =
            SellColors.pastelPalette[i % SellColors.pastelPalette.length];
        return InkWell(
          onTap: () => _openCategory(c.id),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SellColors.line),
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 44,
                  height: 44,
                  child: PosImageView(
                    source: c.image,
                    borderRadius: BorderRadius.circular(22),
                    fallback: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: pastel,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(c.icon, color: SellColors.ink, size: 22),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: Text(
                    c.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      color: SellColors.ink,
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

  Widget _productGrid(List<PosProduct> products, {required bool showBack}) {
    final extra = showBack ? 1 : 0;
    if (_loadingProducts && products.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (products.isEmpty && !showBack) {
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
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 168,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemCount: products.length + extra,
      itemBuilder: (_, i) {
        if (showBack && i == 0) {
          return InkWell(
            onTap: _goRoot,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: SellColors.line),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.arrow_back_rounded, color: SellColors.brand),
                  SizedBox(height: 8),
                  Text(
                    'All Categories',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  ),
                ],
              ),
            ),
          );
        }
        final p = products[i - extra];
        final low = p.trackStock && p.stock <= 10;
        final out = p.trackStock && p.stock <= 0;
        return InkWell(
          onTap: () => _onProductTap(p),
          borderRadius: BorderRadius.circular(18),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: SellColors.line),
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
                            color:
                                SellColors.pastelPalette[(i - extra) %
                                    SellColors.pastelPalette.length],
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
                const SizedBox(height: 2),
                Text(
                  p.sku,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: SellColors.muted),
                ),
                const SizedBox(height: 3),
                Text(
                  _pkr(p.price),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: SellColors.brand,
                  ),
                ),
                if (p.trackStock)
                  Text(
                    out
                        ? 'Out of stock'
                        : 'Stock: ${p.stock.toStringAsFixed(0)}',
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
              ],
            ),
          ),
        );
      },
    );
  }

  // ── Cart pane ───────────────────────────────────────────────────────
  Widget _cartPane() {
    return ColoredBox(
      color: Colors.white,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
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

          if (_isRestaurant)
            Container(
              color: const Color(0xFFFFF7ED),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 90,
                        child: TextField(
                          controller: _tableCtrl,
                          decoration: _fieldDeco(hint: 'Table #'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          height: 42,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: SellColors.line),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _orderType,
                              isExpanded: true,
                              style: const TextStyle(
                                fontSize: 13,
                                color: SellColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: 'dine_in',
                                  child: Text('Dine in'),
                                ),
                                DropdownMenuItem(
                                  value: 'takeaway',
                                  child: Text('Takeaway'),
                                ),
                                DropdownMenuItem(
                                  value: 'delivery',
                                  child: Text('Delivery'),
                                ),
                              ],
                              onChanged: (v) {
                                if (v != null) setState(() => _orderType = v);
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _orderNotesCtrl,
                    decoration: _fieldDeco(
                      hint: 'Kitchen notes (e.g. extra spicy, no onion)…',
                    ),
                  ),
                ],
              ),
            ),

          // Customer
          Padding(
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
                      hint: _customerName ?? 'Search customer (name, phone)...',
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
          if (_customerName != null)
            Padding(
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
                    const Icon(Icons.person, size: 18, color: SellColors.brand),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _customerName!,
                        style: const TextStyle(fontWeight: FontWeight.w700),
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

          // Custom line
          Padding(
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
                      backgroundColor: SellColors.brand,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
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

          Expanded(
            child: _cart.isEmpty
                ? const Center(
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
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    itemCount: _cart.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _cartLineTile(_cart[i]),
                  ),
          ),

          _cartFooter(),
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
                onTap: () => setState(() => _cart.remove(line)),
                child: const Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: SellColors.muted,
                ),
              ),
            ],
          ),
          if (line.sku != null)
            Text(
              line.sku!,
              style: const TextStyle(fontSize: 11, color: SellColors.muted),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              _qtyBtn(Icons.remove, () {
                setState(() {
                  if (line.qty <= 1) {
                    _cart.remove(line);
                  } else {
                    line.qty -= 1;
                  }
                });
              }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text(
                  line.qty % 1 == 0
                      ? line.qty.toStringAsFixed(0)
                      : line.qty.toStringAsFixed(2),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              _qtyBtn(Icons.add, () => setState(() => line.qty += 1)),
              const Spacer(),
              Text(
                '${line.qty.toStringAsFixed(line.qty % 1 == 0 ? 0 : 2)} × ${_pkr(line.unitPrice)}',
                style: const TextStyle(fontSize: 12, color: SellColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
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
    final disabled = _cart.isEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SellColors.line)),
      ),
      child: SafeArea(
        top: false,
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
            if (_isRestaurant) ...[
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: disabled || _sendingKitchen
                      ? null
                      : _sendToKitchen,
                  icon: const Icon(Icons.soup_kitchen_rounded, size: 18),
                  label: Text(
                    _sendingKitchen ? 'Sending to kitchen…' : 'Send to Kitchen',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFC2410C),
                    disabledBackgroundColor: SellColors.line,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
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
                  disabled ? 'Checkout' : 'Checkout — ${_pkr(_grandTotal)}',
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
  final void Function(String paymentMethod, double amount) onSubmit;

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

  @override
  void initState() {
    super.initState();
    _method = widget.creditMode ? 'Credit' : 'Cash';
    _receivedCtrl.text = widget.total.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _receivedCtrl.dispose();
    super.dispose();
  }

  double get _received => double.tryParse(_receivedCtrl.text) ?? 0;
  double get _change => (_received - widget.total).clamp(0, double.infinity);

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return Container(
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
                  onPressed: () => Navigator.pop(context),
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
                  onPressed: () => widget.onSubmit(
                    _method,
                    _method == 'Cash' ? _received : widget.total,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SellColors.brand,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Submit sale',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}