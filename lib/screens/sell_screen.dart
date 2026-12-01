import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class SellColors {
  static const brand = Color(0xFF014582);
  static const brandDark = Color(0xFF01366A);
  static const accent = Color(0xFF2563EB);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF10B981);
  static const red = Color(0xFFEF4444);
  static const teal = Color(0xFF0F766E);
  static const gold = Color(0xFFF5B642);
}

// ── Models ────────────────────────────────────────────────────────────
class PosCategory {
  final String id;
  final String name;
  final String? parentId;
  final IconData icon;
  const PosCategory({
    required this.id,
    required this.name,
    this.parentId,
    this.icon = Icons.folder_rounded,
  });
}

class PosProduct {
  final String id;
  final String name;
  final String sku;
  final String categoryId;
  final double price;
  final double stock;
  final bool trackStock;
  final IconData icon;
  const PosProduct({
    required this.id,
    required this.name,
    required this.sku,
    required this.categoryId,
    required this.price,
    this.stock = 0,
    this.trackStock = true,
    this.icon = Icons.inventory_2_outlined,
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

  CartLine({
    required this.id,
    required this.productId,
    required this.name,
    this.sku,
    required this.qty,
    required this.unitPrice,
    this.discountPct = 0,
  });

  double get lineGross => qty * unitPrice;
  double get lineTotal => lineGross * (1 - discountPct / 100);
}

// ── Dummy catalog ─────────────────────────────────────────────────────
const _categories = [
  PosCategory(id: 'bev', name: 'Beverages', icon: Icons.local_drink_rounded),
  PosCategory(id: 'snk', name: 'Snacks', icon: Icons.cookie_rounded),
  PosCategory(id: 'gro', name: 'Grocery', icon: Icons.shopping_basket_rounded),
  PosCategory(id: 'dairy', name: 'Dairy', icon: Icons.egg_rounded),
  PosCategory(id: 'pers', name: 'Personal Care', icon: Icons.spa_rounded),
  PosCategory(id: 'elec', name: 'Electronics', icon: Icons.devices_rounded),
  PosCategory(
    id: 'bev-hot',
    name: 'Hot Drinks',
    parentId: 'bev',
    icon: Icons.coffee_rounded,
  ),
  PosCategory(
    id: 'bev-cold',
    name: 'Cold Drinks',
    parentId: 'bev',
    icon: Icons.icecream_rounded,
  ),
];

const _products = [
  PosProduct(
    id: 'p1',
    name: 'Coca Cola 1.5L',
    sku: 'BEV-001',
    categoryId: 'bev-cold',
    price: 180,
    stock: 48,
    icon: Icons.local_drink,
  ),
  PosProduct(
    id: 'p2',
    name: 'Pepsi 1.5L',
    sku: 'BEV-002',
    categoryId: 'bev-cold',
    price: 170,
    stock: 36,
    icon: Icons.local_drink,
  ),
  PosProduct(
    id: 'p3',
    name: 'Nestle Water 1.5L',
    sku: 'BEV-003',
    categoryId: 'bev-cold',
    price: 80,
    stock: 120,
    icon: Icons.water_drop,
  ),
  PosProduct(
    id: 'p4',
    name: 'Tapal Tea 900g',
    sku: 'BEV-101',
    categoryId: 'bev-hot',
    price: 950,
    stock: 22,
    icon: Icons.coffee,
  ),
  PosProduct(
    id: 'p5',
    name: 'Nescafe Classic 50g',
    sku: 'BEV-102',
    categoryId: 'bev-hot',
    price: 620,
    stock: 15,
    icon: Icons.coffee,
  ),
  PosProduct(
    id: 'p6',
    name: 'Lays Classic 50g',
    sku: 'SNK-001',
    categoryId: 'snk',
    price: 60,
    stock: 80,
    icon: Icons.cookie,
  ),
  PosProduct(
    id: 'p7',
    name: 'Kurkure Masala',
    sku: 'SNK-002',
    categoryId: 'snk',
    price: 50,
    stock: 64,
    icon: Icons.cookie,
  ),
  PosProduct(
    id: 'p8',
    name: 'Dairy Milk 38g',
    sku: 'SNK-003',
    categoryId: 'snk',
    price: 120,
    stock: 40,
    icon: Icons.cake,
  ),
  PosProduct(
    id: 'p9',
    name: 'Olpers Milk 1L',
    sku: 'DRY-001',
    categoryId: 'dairy',
    price: 290,
    stock: 28,
    icon: Icons.local_drink,
  ),
  PosProduct(
    id: 'p10',
    name: 'Eggs (Dozen)',
    sku: 'DRY-002',
    categoryId: 'dairy',
    price: 360,
    stock: 18,
    icon: Icons.egg,
  ),
  PosProduct(
    id: 'p11',
    name: 'Surf Excel 1kg',
    sku: 'PER-001',
    categoryId: 'pers',
    price: 680,
    stock: 12,
    icon: Icons.soap,
  ),
  PosProduct(
    id: 'p12',
    name: 'Lifebuoy Soap',
    sku: 'PER-002',
    categoryId: 'pers',
    price: 95,
    stock: 55,
    icon: Icons.soap,
  ),
  PosProduct(
    id: 'p13',
    name: 'USB Cable Type-C',
    sku: 'ELC-001',
    categoryId: 'elec',
    price: 450,
    stock: 30,
    icon: Icons.cable,
  ),
  PosProduct(
    id: 'p14',
    name: 'Earphones Wired',
    sku: 'ELC-002',
    categoryId: 'elec',
    price: 799,
    stock: 14,
    icon: Icons.headphones,
  ),
  PosProduct(
    id: 'p15',
    name: 'Sugar 1kg',
    sku: 'GRO-001',
    categoryId: 'gro',
    price: 210,
    stock: 70,
    icon: Icons.grain,
  ),
  PosProduct(
    id: 'p16',
    name: 'Cooking Oil 1L',
    sku: 'GRO-002',
    categoryId: 'gro',
    price: 580,
    stock: 25,
    icon: Icons.opacity,
  ),
];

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

  late TabController _mobileTab;

  String? _categoryId; // null = root categories
  String _search = '';
  String _scanStatus = 'Scanner ready — barcode scan karein';
  bool _scanOk = true;

  final List<CartLine> _cart = [];
  List<PosCategory> _liveCategories = List.of(_categories);
  List<PosProduct> _liveProducts = List.of(_products);
  String? _customerName;
  String _discountMode = 'pct'; // pct | amount

  @override
  void initState() {
    super.initState();
    _mobileTab = TabController(length: 2, vsync: this);
    _searchCtrl.addListener(() {
      setState(() => _search = _searchCtrl.text.trim().toLowerCase());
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
    _mobileTab.dispose();
    _searchCtrl.dispose();
    _scanCtrl.dispose();
    _customerCtrl.dispose();
    _customNameCtrl.dispose();
    _customPriceCtrl.dispose();
    _customQtyCtrl.dispose();
    _discountCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    try {
      final cats = await PosDataService.instance.loadCategories();
      final prods = await PosDataService.instance.loadProducts();
      if (!mounted) return;
      setState(() {
        if (cats.isNotEmpty) {
          _liveCategories = cats
              .map(
                (c) => PosCategory(
                  id: (c['id'] ?? c['_id'] ?? '').toString(),
                  name: (c['name'] ?? 'Category').toString(),
                  parentId: c['parentId']?.toString(),
                ),
              )
              .where((c) => c.id.isNotEmpty)
              .toList();
        }
        if (prods.isNotEmpty) {
          _liveProducts = prods
              .map(
                (p) => PosProduct(
                  id: (p['id'] ?? p['_id'] ?? '').toString(),
                  name: (p['name'] ?? 'Product').toString(),
                  sku: (p['sku'] ?? p['barcode'] ?? '').toString(),
                  categoryId: (p['categoryId'] ?? '').toString(),
                  price: double.tryParse(
                        '${p['sellingPrice'] ?? p['price'] ?? 0}',
                      ) ??
                      0,
                  stock: double.tryParse(
                        '${p['stockQuantity'] ?? p['quantity'] ?? 0}',
                      ) ??
                      0,
                  trackStock: p['trackStock'] != false,
                ),
              )
              .where((p) => p.id.isNotEmpty)
              .toList();
        }
      });
    } catch (_) {
      // keep existing cache/fallback
    }
  }

  // ── Derived ─────────────────────────────────────────────────────────
  List<PosCategory> get _rootCats =>
      _liveCategories.where((c) => c.parentId == null).toList();

  List<PosCategory> get _childCats => _categoryId == null
      ? const []
      : _liveCategories.where((c) => c.parentId == _categoryId).toList();

  PosCategory? get _currentCat {
    if (_categoryId == null) return null;
    try {
      return _liveCategories.firstWhere((c) => c.id == _categoryId);
    } catch (_) {
      return null;
    }
  }

  List<PosProduct> get _visibleProducts {
    if (_search.isNotEmpty) {
      return _liveProducts
          .where(
            (p) =>
                p.name.toLowerCase().contains(_search) ||
                p.sku.toLowerCase().contains(_search) ||
                _liveCategories.any(
                  (c) =>
                      c.id == p.categoryId &&
                      c.name.toLowerCase().contains(_search),
                ),
          )
          .toList();
    }
    if (_categoryId == null) return const [];

    final ids = <String>{_categoryId!};
    for (final c in _liveCategories) {
      if (c.parentId == _categoryId) ids.add(c.id);
    }
    return _liveProducts.where((p) => ids.contains(p.categoryId)).toList();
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
  void _openCategory(String id) => setState(() => _categoryId = id);

  void _goRoot() => setState(() => _categoryId = null);

  void _goParent() {
    final cat = _currentCat;
    setState(() => _categoryId = cat?.parentId);
  }

  Future<void> _onProductTap(PosProduct p) async {
    if (p.trackStock && p.stock <= 0) {
      _toast('Out of stock: ${p.name}');
      return;
    }
    final qty = await _askQty(p);
    if (qty == null || qty <= 0) return;
    _addToCart(p, qty);
  }

  void _addToCart(PosProduct p, double qty) {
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

  void _checkout({bool credit = false}) {
    if (_cart.isEmpty) return;
    final totalSnapshot = _grandTotal;
    final itemsSnapshot = _cart
        .map(
          (l) => {
            'productId': l.productId,
            'name': l.name,
            'sku': l.sku ?? '',
            'quantity': l.qty,
            'unitPrice': l.unitPrice,
            'discountPct': l.discountPct,
            'total': l.lineTotal,
          },
        )
        .toList();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CheckoutSheet(
        total: totalSnapshot,
        customer: _customerName,
        creditMode: credit,
        onSubmit: () async {
          final shift = await LocalDb.instance.getActiveShift();
          final res = await PosDataService.instance.completeSale({
            'shiftId': shift?['id'],
            'terminalId': shift?['terminalId'],
            'locationId': shift?['locationId'],
            'customerName': _customerName ?? 'Walk-in Customer',
            'paymentMethod': credit ? 'Credit' : 'Cash',
            'isCredit': credit,
            'total': totalSnapshot,
            'amountPaid': credit ? 0 : totalSnapshot,
            'items': itemsSnapshot,
          });
          if (!mounted) return;
          Navigator.pop(context);
          _toast(
            res.message.isNotEmpty
                ? res.message
                : (credit
                    ? 'Credit sale recorded — ${_pkr(totalSnapshot)}'
                    : 'Sale completed — ${_pkr(totalSnapshot)}'),
          );
          _clearCart();
          if (!_isWide(context)) _mobileTab.animateTo(0);
        },
      ),
    );
  }

  Future<double?> _askQty(PosProduct p) async {
    final ctrl = TextEditingController(text: '1');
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
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [1, 2, 3, 5, 10]
                      .map(
                        (n) => ActionChip(
                          label: Text('$n'),
                          onPressed: () => ctrl.text = '$n',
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
                      final q = double.tryParse(ctrl.text.trim()) ?? 0;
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

  void _handleScan(String code) {
    final q = code.trim();
    if (q.isEmpty) return;
    PosProduct? match;
    for (final p in _liveProducts) {
      if (p.sku.toLowerCase() == q.toLowerCase()) {
        match = p;
        break;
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
        _scanStatus = 'No product for barcode: $q';
      });
    }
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
                        hint: 'Search by name, SKU or category...',
                        icon: Icons.search_rounded,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 150,
                    child: TextField(
                      controller: _scanCtrl,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 13,
                        color: SellColors.brand,
                      ),
                      decoration: _fieldDeco(
                        hint: 'Scan barcode',
                        icon: Icons.qr_code_scanner_rounded,
                        tinted: true,
                      ),
                      onSubmitted: _handleScan,
                    ),
                  ),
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
    final cat = _currentCat;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _crumb('All Categories', onTap: _goRoot),
          if (cat != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.chevron_right,
                size: 16,
                color: SellColors.muted,
              ),
            ),
            _crumb(cat.name, active: true, onTap: () {}),
          ],
          if (children.isNotEmpty) ...[
            const SizedBox(width: 10),
            ...children.map(
              (c) => Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(c.name),
                  selected: false,
                  onSelected: (_) => _openCategory(c.id),
                  selectedColor: SellColors.brand,
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ],
      ),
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
        return InkWell(
          onTap: () => _openCategory(c.id),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: SellColors.line, width: 2),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(c.icon, color: SellColors.brand, size: 28),
                ),
                const SizedBox(height: 10),
                Text(
                  c.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: SellColors.ink,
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
    if (products.isEmpty && !showBack) {
      return const Center(
        child: Text(
          'No products found',
          style: TextStyle(color: SellColors.muted),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 168,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.78,
      ),
      itemCount: products.length + extra,
      itemBuilder: (_, i) {
        if (showBack && i == 0) {
          return InkWell(
            onTap: _goParent,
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
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: SellColors.line),
            ),
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: SellColors.bg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      p.icon,
                      size: 36,
                      color: SellColors.brand.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  p.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.25,
                    color: SellColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  p.sku,
                  style: const TextStyle(fontSize: 11, color: SellColors.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _pkr(p.price),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: SellColors.brand,
                  ),
                ),
                if (p.trackStock)
                  Text(
                    out
                        ? 'Out of stock'
                        : 'Stock: ${p.stock.toStringAsFixed(0)}',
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
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: disabled ? null : () => _checkout(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: SellColors.brand,
                  disabledBackgroundColor: SellColors.line,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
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
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
                        side: BorderSide(
                          color: disabled ? SellColors.line : SellColors.brand,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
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
  final VoidCallback onSubmit;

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
                  onPressed: widget.onSubmit,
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
