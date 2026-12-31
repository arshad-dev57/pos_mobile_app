import 'units_screen.dart';
import 'pos_bin_screen.dart';
import '../services/product_share.dart';
import '../widgets/supplier_picker.dart';
import '../widgets/item_options.dart';
import '../core/utils/product_uom.dart';
import 'package:intl/intl.dart';
import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/master_sqlite_db.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/barcode_scanner_page.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';

class ProdColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const amber = Color(0xFFF59E0B);
  static const pillBg = Color(0xFFF1F1F4);
  static const pastelPalette = [
    Color(0xFFBCE3F7),
    Color(0xFFFDF196),
    Color(0xFFC9F2A8),
    Color(0xFFC5B9F5),
    Color(0xFFF9B994),
  ];
}

String _pkr(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = s.split('.');
  final buf = StringBuffer();
  final intPart = parts[0];
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}PKR $buf${parts.length > 1 ? '.${parts[1]}' : ''}';
}

class PosProductItem {
  String unitPriceLabel(String price) {
    if (!hasPieceSales({
      'stockUnitName': stockUnit,
      'salesUnitName': salesUnit,
      'salesConversionFactor': saleFactor,
    })) {
      return price;
    }
    return '$price / $salesUnit (${saleFactor.toInt()} $stockUnit)';
  }

  String id;
  String name;
  String sku;
  String barcode;
  String qrCode;
  String image;
  String productType;

  /// Restaurant: MENU_ITEM | READY_ITEM | INGREDIENT | MODIFIER
  String itemType;
  double saleFactor;
  String salesUnit;
  bool showInPos;
  bool trackInventory;
  bool allowFractionalQty;
  String description;
  String tags;
  double costPrice;
  double sellingPrice;
  double wholesalePrice;
  double minWholesaleQty;
  double landingCost;
  String currency;
  double taxRate;
  String taxType;
  String stockUnit;
  List<String> alternateUnits;
  List<Map<String, dynamic>> assignedUnits;
  double currentStock;
  double minimumStock;
  double maximumStock;
  String categoryId;
  String categoryName;
  String subCategoryId;
  String subCategoryName;
  String brand;
  String modelNumber;
  String supplierId;
  String supplierName;
  String supplierSku;
  int leadTimeDays;
  double reorderPoint;
  String rackLocation;
  String zone;
  String palletNumber;
  String shelfNumber;
  String storageCondition;
  double weight;
  String weightUnit;
  String size;
  String color;
  String material;
  bool hasExpiry;
  bool isBatchManaged;
  bool isSerialManaged;
  bool isExpiryManaged;
  String expiryDate;
  String manufacturingDate;
  String batchNumber;
  int shelfLife;
  bool isBulkManaged;
  bool hasIndividualTracking;
  String bulkUnit;
  double defaultBatchQuantity;

  // Warehouse temp
  String tempMin;
  String tempMax;

  // Physical dimensions & finish
  String dimensionUnit;
  String length;
  String width;
  String height;
  String finish;

  // Shipping
  String hsCode;
  String countryOfOrigin;
  String shippingClass;
  String freightClass;
  String stackingLimit;
  bool dangerousGoods;
  String unNumber;
  String handlingInstructions;

  // Custom / Warranty & Return
  String warrantyPeriod;
  String warrantyUnit;
  bool isReturnable;
  int returnDays;
  String notes;
  bool isActive;

  PosProductItem({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode = '',
    this.qrCode = '',
    this.image = '',
    this.productType = 'Finished Good',
    this.itemType = 'READY_ITEM',
    this.saleFactor = 1,
    this.salesUnit = 'Pcs',
    this.showInPos = true,
    this.trackInventory = true,
    this.allowFractionalQty = false,
    this.description = '',
    this.tags = '',
    this.costPrice = 0,
    this.sellingPrice = 0,
    this.wholesalePrice = 0,
    this.minWholesaleQty = 0,
    this.landingCost = 0,
    this.currency = 'PKR',
    this.taxRate = 0,
    this.taxType = 'Exclusive',
    this.stockUnit = 'Pcs',
    this.alternateUnits = const [],
    this.assignedUnits = const [],
    this.currentStock = 0,
    this.minimumStock = 5,
    this.maximumStock = 500,
    this.categoryId = '',
    this.categoryName = '',
    this.subCategoryId = '',
    this.subCategoryName = '',
    this.brand = '',
    this.modelNumber = '',
    this.supplierId = '',
    this.supplierName = '',
    this.supplierSku = '',
    this.leadTimeDays = 0,
    this.reorderPoint = 10,
    this.rackLocation = '',
    this.zone = '',
    this.palletNumber = '',
    this.shelfNumber = '',
    this.storageCondition = 'Ambient',
    this.tempMin = '',
    this.tempMax = '',
    this.weight = 0,
    this.weightUnit = 'KG',
    this.dimensionUnit = 'CM',
    this.length = '',
    this.width = '',
    this.height = '',
    this.size = '',
    this.color = '',
    this.material = '',
    this.finish = '',
    this.hasExpiry = false,
    this.isBatchManaged = false,
    this.isSerialManaged = false,
    this.isExpiryManaged = false,
    this.expiryDate = '',
    this.manufacturingDate = '',
    this.batchNumber = '',
    this.shelfLife = 0,
    this.isBulkManaged = false,
    this.hasIndividualTracking = false,
    this.bulkUnit = 'Box',
    this.defaultBatchQuantity = 0,
    this.hsCode = '',
    this.countryOfOrigin = 'Pakistan',
    this.shippingClass = '',
    this.freightClass = '',
    this.stackingLimit = '',
    this.dangerousGoods = false,
    this.unNumber = '',
    this.handlingInstructions = '',
    this.warrantyPeriod = '',
    this.warrantyUnit = 'Months',
    this.isReturnable = true,
    this.returnDays = 7,
    this.notes = '',
    this.isActive = true,
  });
}

final _products = <PosProductItem>[];

class ProductsScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const ProductsScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  static const int _pageSize = 200;

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _searchDebounce;
  String _search = '';
  String _statusFilter = 'all';
  String? _categoryFilter;
  String _categoryFilterName = 'Category';
  final _statusBusy = <String>{};
  final _selected = <String>{};
  String _stockFilter = 'all'; // all | in_stock | low | out
  int _loadGen = 0;
  bool _loading = false;
  bool _loadingMore = false;
  bool _hasMore = true;
  Map<String, int> _stats = const {
    'all': 0,
    'in_stock': 0,
    'low': 0,
    'out': 0,
    'total_qty': 0,
  };

  bool get _wide => MediaQuery.sizeOf(context).width >= 900;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    MasterSyncService.instance.addListener(_onSyncChanged);
    _bootstrapCatalog();
  }

  Future<void> _bootstrapCatalog() async {
    unawaited(PosDataService.instance.syncProductPhotos());
    await _loadProducts(reset: true);
    if (mounted) unawaited(PosDataService.instance.refreshProductCatalog());
  }

  void _onSyncChanged() {
    if (!mounted) return;
    if (MasterSyncService.instance.isSyncing) return;
    _loadProducts(reset: true);
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients || _loadingMore || !_hasMore) return;
    if (_scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 300) {
      _loadProducts(reset: false);
    }
  }

  PosProductItem _mapRow(Map<String, dynamic> p) {
    final cat = p['category'] is Map ? p['category'] as Map : null;
    final sup = p['supplier'] is Map ? p['supplier'] as Map : null;
    return PosProductItem(
      id: (p['id'] ?? p['_id'] ?? '').toString(),
      name: (p['name'] ?? 'Item').toString(),
      sku: (p['sku'] ?? '').toString(),
      barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
      qrCode: (p['qrCode'] ?? p['qr_code'] ?? '').toString(),
      image:
          (p['mainImage'] ??
                  p['image'] ??
                  (p['images'] is List && (p['images'] as List).isNotEmpty
                      ? (p['images'] as List).first
                      : '') ??
                  '')
              .toString(),
      description: (p['description'] ?? '').toString(),
      costPrice:
          double.tryParse(
            '${p['costPrice'] ?? p['cost'] ?? p['cost_price'] ?? 0}',
          ) ??
          0,
      sellingPrice:
          double.tryParse('${p['sellingPrice'] ?? p['price'] ?? 0}') ?? 0,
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
      taxRate: double.tryParse('${p['taxRate'] ?? 0}') ?? 0,
      currentStock: MasterSqliteDb.parseStockOf(p),
      minimumStock:
          double.tryParse('${p['minStock'] ?? p['minimumStock'] ?? 5}') ?? 5,
      stockUnit: (p['stockUnitName'] ?? p['stockUnit'] ?? p['unit'] ?? 'Pcs')
          .toString(),
      assignedUnits: configuredProductUnits(p)
          .map((unit) => Map<String, dynamic>.from(unit))
          .toList(),
      alternateUnits: catalogUnitEquations([p])
          .where((equation) => equation.contains(' = '))
          .toList(),
      itemType: (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase(),
      saleFactor: salesConversionFactor(p),
      salesUnit:
          (p['salesUnitName'] ??
                  p['salesUnit'] ??
                  p['unitName'] ??
                  p['unit'] ??
                  p['stockUnit'] ??
                  'Pcs')
              .toString(),
      showInPos: p['showInPos'] != false,
      trackInventory: p['trackInventory'] != false && p['trackStock'] != false,
      allowFractionalQty: p['allowFractionalQty'] == true,
      categoryId: (p['categoryId'] ?? cat?['id'] ?? '').toString(),
      categoryName: (cat?['name'] ?? p['categoryName'] ?? '').toString(),
      subCategoryId: (p['subcategoryId'] ?? p['subCategoryId'] ?? '')
          .toString(),
      subCategoryName: (p['subCategoryName'] ?? p['subcategoryName'] ?? '')
          .toString(),
      supplierId: (p['supplierId'] ?? sup?['id'] ?? '').toString(),
      supplierName: (sup?['name'] ?? p['supplierName'] ?? '').toString(),
      hasExpiry: p['hasExpiry'] == true,
      isExpiryManaged: p['isExpiryManaged'] == true,
      expiryDate: (p['expiryDate'] ?? '').toString(),
      batchNumber: (p['batchNumber'] ?? '').toString(),
      isActive: p['isActive'] != false,
    );
  }

  Future<void> _loadProducts({bool reset = false}) async {
    int gen = _loadGen;
    if (reset) {
      gen = ++_loadGen;
      _loading = true;
      _loadingMore = false;
    } else {
      if (_loading || _loadingMore || !_hasMore) return;
      _loadingMore = true;
    }
    if (mounted) setState(() {});

    try {
      final offset = reset ? 0 : _products.length;
      final rows = await PosDataService.instance.loadProducts(
        query: _search,
        stockFilter: _stockFilter,
        categoryId: _categoryFilter,
        activeOnly: _statusFilter == 'active',
        inactiveOnly: _statusFilter == 'inactive',
        limit: _pageSize,
        offset: offset,
      );
      final stats = await PosDataService.instance.getProductStats();
      if (!mounted || gen != _loadGen) return;
      final mapped = rows.map(_mapRow).toList();
      setState(() {
        if (reset) {
          _products
            ..clear()
            ..addAll(mapped);
        } else {
          _products.addAll(mapped);
        }
        _hasMore = rows.length >= _pageSize;
        _stats = stats;
      });
    } finally {
      if (gen == _loadGen) {
        _loading = false;
        _loadingMore = false;
        if (mounted) setState(() {});
      }
    }
  }

  @override
  void dispose() {
    MasterSyncService.instance.removeListener(_onSyncChanged);
    _searchDebounce?.cancel();
    _scrollCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PosProductItem> get _visible => _products;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);
  static const _filters = {
    'all': 'All',
    'in_stock': 'In Stock',
    'low': 'Low Stock',
    'out': 'Out of Stock',
  };
  static final _money = NumberFormat("'Rs '#,##0.00", 'en_US');
  bool _searching = false;

  void _searchItems(String value) {
    _search = value.trim().toLowerCase();
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
      _loadProducts(reset: true);
    });
  }

  Future<void> _chooseStock() async {
    FocusScope.of(context).unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Stock filter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              for (final e in _filters.entries)
                ListTile(
                  selected: e.key == _stockFilter,
                  selectedColor: _blue,
                  leading: Icon(
                    e.key == _stockFilter
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(e.value),
                  trailing: Text('${_stats[e.key] ?? 0}'),
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _stockFilter) return;
    if (_scrollCtrl.hasClients) _scrollCtrl.jumpTo(0);
    _searchDebounce?.cancel();
    setState(() => _stockFilter = choice);
    await _loadProducts(reset: true);
  }

  Future<void> _chooseCategory() async {
    final rows = await PosDataService.instance.loadCategories();
    if (!mounted) return;
    final categories = <(String, String)>[
      ('', 'All categories'),
      for (final row in rows)
        if (row['id'] != null && row['isActive'] != false)
          (row['id'].toString(), (row['name'] ?? 'Category').toString()),
    ];
    var query = '';
    final selected = await showModalBottomSheet<(String, String)>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (context, update) {
          final matches = categories
              .where((entry) => entry.$2.toLowerCase().contains(query)).toList();
          return Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.viewInsetsOf(context).bottom),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .42,
              child: Column(
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Search categories', prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) => update(() => query = value.trim().toLowerCase()),
                  ),
                  Expanded(child: ListView.builder(
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final entry = matches[index];
                      return ListTile(
                        title: Text(entry.$2),
                        selected: entry.$1 == (_categoryFilter ?? ''),
                        onTap: () => Navigator.pop(sheet, entry),
                      );
                    },
                  )),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _categoryFilter = selected.$1.isEmpty ? null : selected.$1;
      _categoryFilterName = _categoryFilter == null ? 'Category' : selected.$2;
    });
    await _loadProducts(reset: true);
  }

  Future<void> _toggleProductStatus(PosProductItem product) async {
    if (!_statusBusy.add(product.id)) return;
    final active = !product.isActive;
    try {
      final synced = await PosDataService.instance.changeProductStatus(product.id, active);
      if (!mounted) return;
      await _loadProducts(reset: true);
      if (mounted) {
        final label = active ? 'Item activated' : 'Item deactivated';
        _toast(synced ? label : '$label on this device. Sync pending.');
      }
    } catch (error) {
      if (mounted) _toast(error.toString());
    } finally {
      _statusBusy.remove(product.id);
    }
  }

  void _toggleSelect(String id) {
    setState(
      () => _selected.contains(id) ? _selected.remove(id) : _selected.add(id),
    );
  }

  Future<void> _applyBulkStatus(bool active) async {
    final ids = _selected.toList();
    var synced = 0, local = 0, failed = 0;
    for (final id in ids) {
      try {
        final ok = await PosDataService.instance.changeProductStatus(
          id,
          active,
        );
        ok ? synced++ : local++;
      } catch (_) {
        failed++;
      }
    }
    if (!mounted) return;
    setState(_selected.clear);
    await _loadProducts(reset: true);
    final label = active ? 'activated' : 'deactivated';
    _toast(
      '${synced + local} item(s) $label'
      '${local > 0 ? ' · $local saved on device (sync pending)' : ''}'
      '${failed > 0 ? ' · $failed failed' : ''}',
    );
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    surfaceTintColor: Colors.white,
    shadowColor: Colors.black38,
    elevation: 3,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  @override
  Widget build(BuildContext context) {
    Widget total(String label, int value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _hint, fontSize: 12)),
        Text(
          '$value',
          style: const TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: BackButton(onPressed: widget.onBack),
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                onChanged: _searchItems,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Name, SKU or barcode',
                  hintStyle: TextStyle(fontSize: 14),
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Items',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
        actions: [
          IconButton(
            tooltip: 'Units',
            icon: const Icon(Icons.straighten),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => const UnitsScreen(),
            )),
          ),
          IconButton(
            tooltip: 'Items Bin',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => const PosBinScreen(kind: 'items'),
              ));
              if (mounted) await _loadProducts(reset: true);
            },
          ),
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close : Icons.search, color: _hint),
            onPressed: () {
              if (_searching) {
                _searchCtrl.clear();
                _searchItems('');
              }
              setState(() => _searching = !_searching);
            },
          ),
          IconButton(
            tooltip: 'Scan QR / Barcode',
            icon: const Icon(Icons.qr_code_scanner_rounded, color: _blue),
            onPressed: _openScanLookup,
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          _selected.isNotEmpty || MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: () => _openProductForm(null),
              icon: const Icon(Icons.add),
              label: const Text(
                'Add Item',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Color(0xffe3e8ef)),
                  ),
                ),
                child: Row(
                  children: [
                    const SizedBox(width: 6),
                    Text(
                      '${_selected.length} selected',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xff008c69),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _applyBulkStatus(true),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Activate'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xffbf3650),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () => _applyBulkStatus(false),
                      icon: const Icon(Icons.remove_circle_outline, size: 18),
                      label: const Text('Deactivate'),
                    ),
                    IconButton(
                      tooltip: 'Clear selection',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => setState(_selected.clear),
                      icon: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
              ),
            ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff89c8ff), Color(0xffe5f3ff)],
            stops: [0, .12],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
              child: _panel(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      total('Total Items', _stats['all'] ?? 0),
                      total('Total Qty', _stats['total_qty'] ?? 0),
                      TextButton.icon(
                        onPressed: _chooseCategory,
                        icon: const Icon(Icons.category_outlined, size: 16),
                        label: Text(_categoryFilterName),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Item status',
                        initialValue: _statusFilter,
                        onSelected: (value) {
                          setState(() => _statusFilter = value);
                          _loadProducts(reset: true);
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: 'all', child: Text('All statuses')),
                          PopupMenuItem(value: 'active', child: Text('Active')),
                          PopupMenuItem(value: 'inactive', child: Text('Inactive')),
                        ],
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Text(switch (_statusFilter) {
                            'active' => 'Active',
                            'inactive' => 'Inactive',
                            _ => 'Status',
                          }, style: const TextStyle(color: _blue)),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xffedf6ff),
                          foregroundColor: _blue,
                          minimumSize: const Size(0, 32),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: _chooseStock,
                        icon: const Icon(Icons.tune, size: 16),
                        label: Text(
                          _stockFilter == 'all'
                              ? 'Stock'
                              : _filters[_stockFilter]!,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (MasterSyncService.instance.isSyncing ||
                (_loading && _products.isNotEmpty))
              const LinearProgressIndicator(minHeight: 2),
            Expanded(child: _wide ? _tableView() : _cardList()),
          ],
        ),
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inventory_2_outlined, size: 48, color: ProdColors.line),
            const SizedBox(height: 10),
            Text(
              _products.isEmpty
                  ? 'No items found'
                  : 'No items match this search or filter.',
              style: const TextStyle(color: ProdColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cardList() {
    final rows = _visible;
    if (_loading && rows.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (rows.isEmpty) return _empty();
    return RefreshIndicator(
      onRefresh: () async {
        await PosDataService.instance.refreshProductCatalog();
        if (mounted) await _loadProducts(reset: true);
      },
      child: ListView.separated(
        controller: _scrollCtrl,
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
        itemCount: rows.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 11),
        itemBuilder: (_, i) {
          if (i >= rows.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: _loadingMore
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : TextButton(
                        onPressed: () => _loadProducts(reset: false),
                        child: const Text('Load more items'),
                      ),
              ),
            );
          }
          return _productCard(rows[i]);
        },
      ),
    );
  }

  Widget _productCard(PosProductItem p) {
    final out = p.currentStock <= 0;
    final low = !out && p.currentStock <= 5;
    final stockColor = out
        ? const Color(0xffc23853)
        : low
        ? const Color(0xffa86400)
        : const Color(0xff008c69);
    final stockBg = out
        ? const Color(0xffffe6eb)
        : low
        ? const Color(0xfffff3dd)
        : const Color(0xffd2f3ea);
    const detail = TextStyle(fontSize: 12, color: _hint);
    final meta = [
      if (p.sku.isNotEmpty) p.sku,
      if (p.categoryName.isNotEmpty) p.categoryName,
      if (p.taxRate > 0) 'Tax ${_fmtNum(p.taxRate)}%',
      ...p.alternateUnits,
    ].join(' · ');
    final sel = _selected.contains(p.id);
    return _panel(
      InkWell(
        onTap: () => _selected.isEmpty ? _openProductForm(p) : _toggleSelect(p.id),
        onLongPress: () => _toggleSelect(p.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox.square(
                    dimension: 46,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: PosImageView(
                            source: p.image,
                            borderRadius: BorderRadius.circular(10),
                            fallback: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xffedf6ff),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.inventory_2_outlined,
                                color: _blue,
                                size: 22,
                              ),
                            ),
                          ),
                        ),
                        if (_selected.isNotEmpty)
                          Positioned(
                            top: -3,
                            left: -3,
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                color: sel ? _blue : Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: sel ? _blue : _hint,
                                  width: 1.5,
                                ),
                              ),
                              child: sel
                                  ? const Icon(
                                      Icons.check,
                                      size: 13,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              p.unitPriceLabel(_money.format(p.sellingPrice)),
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (p.wholesalePrice > 0 && p.minWholesaleQty > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xffd2f3ea),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  'WS ${_money.format(p.wholesalePrice)} (${_fmtNum(p.minWholesaleQty)}+)',
                                  style: const TextStyle(
                                    color: Color(0xff008c69),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  InkWell(
                    onTap: () => _toggleProductStatus(p),
                    borderRadius: BorderRadius.circular(20),
                    child: Tooltip(
                      message: p.isActive
                          ? 'Tap to deactivate'
                          : 'Tap to activate',
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: p.isActive
                              ? const Color(0xffd2f3ea)
                              : const Color(0xffffe6eb),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          child: Text(
                            p.isActive ? 'Active' : 'Inactive',
                            style: TextStyle(
                              color: p.isActive
                                  ? const Color(0xff008c69)
                                  : const Color(0xffbf3650),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (meta.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    meta,
                    style: detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    if (p.trackInventory)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: stockBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          out
                              ? 'Out of stock'
                              : 'Stock: ${_fmtNum(p.currentStock)} ${p.stockUnit}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: stockColor,
                          ),
                        ),
                      )
                    else
                      const Text('Stock not tracked', style: detail),
                    const Spacer(),
                    Builder(
                      builder: (ctx) => IconButton(
                        tooltip: 'Share item',
                        icon: const Icon(Icons.share_outlined, size: 20),
                        color: _hint,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => shareProduct(
                          ctx,
                          p.name,
                          p.unitPriceLabel(_pkr(p.sellingPrice)),
                          p.image,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Edit Item',
                      icon: const Icon(Icons.edit_outlined, size: 20),
                      color: _hint,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _openProductForm(p),
                    ),
                    IconButton(
                      tooltip: 'Delete Item',
                      icon: const Icon(Icons.delete_outline_rounded, size: 20),
                      color: _hint,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _deleteProduct(p),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tableView() {
    final rows = _visible;
    if (rows.isEmpty) return _empty();
    return SingleChildScrollView(
      controller: _scrollCtrl,
      padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
      child: Container(
        decoration: BoxDecoration(
          color: ProdColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ProdColors.line),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(ProdColors.bg),
            columns: const [
              DataColumn(label: Text('SKU')),
              DataColumn(label: Text('Name')),
              DataColumn(label: Text('Category')),
              DataColumn(label: Text('Supplier')),
              DataColumn(label: Text('Price'), numeric: true),
              DataColumn(label: Text('Wholesale'), numeric: true),
              DataColumn(label: Text('Tax'), numeric: true),
              DataColumn(label: Text('Stock'), numeric: true),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Actions')),
            ],
            rows: [
              for (final p in rows)
                DataRow(
                  cells: [
                    DataCell(
                      Text(
                        p.sku,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        p.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DataCell(
                      Text(p.categoryName.isEmpty ? '—' : p.categoryName),
                    ),
                    DataCell(
                      Text(p.supplierName.isEmpty ? '—' : p.supplierName),
                    ),
                    DataCell(Text(p.unitPriceLabel(_pkr(p.sellingPrice)))),
                    DataCell(
                      Text(
                        p.wholesalePrice > 0 && p.minWholesaleQty > 0
                            ? '${_pkr(p.wholesalePrice)} (${_fmtNum(p.minWholesaleQty)}+)'
                            : '—',
                        style: TextStyle(
                          color: p.wholesalePrice > 0 && p.minWholesaleQty > 0
                              ? const Color(0xff008c69)
                              : ProdColors.muted,
                          fontWeight:
                              p.wholesalePrice > 0 && p.minWholesaleQty > 0
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    DataCell(
                      Text(
                        p.taxRate > 0
                            ? '${p.taxRate.toStringAsFixed(1)}%'
                            : '—',
                      ),
                    ),
                    DataCell(
                      Tooltip(
                        message: p.alternateUnits.join(' · '),
                        child: Text([
                          '${_fmtNum(p.currentStock)} ${p.stockUnit}',
                          ...p.alternateUnits,
                        ].join(' · ')),
                      ),
                    ),
                    DataCell(
                      _badge(
                        p.isActive ? 'Active · Deactivate' : 'Inactive · Activate',
                        p.isActive ? ProdColors.green : ProdColors.red,
                      ),
                      onTap: () => _toggleProductStatus(p),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Builder(
                            builder: (ctx) => IconButton(
                              tooltip: 'Share item',
                              icon: const Icon(Icons.share_outlined, size: 20),
                              onPressed: () => shareProduct(
                                ctx,
                                p.name,
                                p.unitPriceLabel(_pkr(p.sellingPrice)),
                                p.image,
                              ),
                            ),
                          ),
                          _iconBtn(
                            Icons.edit_outlined,
                            () => _openProductForm(p),
                            ProdColors.ink,
                          ),
                          _iconBtn(
                            Icons.delete_outline_rounded,
                            () => _deleteProduct(p),
                            ProdColors.red,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _iconBtn(IconData icon, VoidCallback onTap, Color color) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 34,
        height: 34,
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Future<void> _openScanLookup() async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Scan QR / Barcode',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration:
              _fieldDeco(
                hint: 'Scan or type barcode, QR, or SKU...',
                icon: Icons.qr_code_scanner_rounded,
              ).copyWith(
                suffixIcon: IconButton(
                  tooltip: 'Open camera scanner',
                  icon: const Icon(
                    Icons.camera_alt_rounded,
                    color: ProdColors.brand,
                  ),
                  onPressed: () async {
                    final scanned = await BarcodeScannerPage.scan(ctx);
                    if (scanned != null && scanned.isNotEmpty && ctx.mounted) {
                      Navigator.pop(ctx, scanned);
                    }
                  },
                ),
              ),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: ProdColors.brand,
              foregroundColor: Colors.white,
            ),
            child: const Text('Find'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), ctrl.dispose);
    if (code == null || code.isEmpty || !mounted) return;
    final found = await PosDataService.instance.findProductByBarcode(code);
    if (!mounted) return;
    if (found != null) {
      _openProductForm(_mapRow(found));
    } else {
      _searchCtrl.text = code;
      setState(() {
        _searching = true;
        _search = code.toLowerCase();
      });
      await _loadProducts(reset: true);
      _toast('No exact match — filtered by "$code"');
    }
  }

  // ── Full-page Product Form (mirrors desktop products.js) ────────────
  Future<void> _openProductForm(PosProductItem? existing) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProductFormPage(existing: existing)),
    );
    if (saved == true && mounted) {
      await _loadProducts(reset: true);
      _toast(existing == null ? 'Item added' : 'Item updated');
    }
  }

  void _deleteProduct(PosProductItem p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete item?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text('Move “${p.name}” (${p.sku}) to the company Bin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await PosDataService.instance.deleteProduct(p.id);
                if (!mounted) return;
                await _loadProducts(reset: true);
                if (mounted) _toast('Item moved to Bin');
              } catch (error) {
                if (mounted) _toast(error.toString());
              }
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: ProdColors.red),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: ProdColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: ProdColors.muted),
      filled: true,
      fillColor: ProdColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ProdColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ProdColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: ProdColors.brand),
      ),
    );
  }
}

class ProductFormPage extends StatefulWidget {
  final PosProductItem? existing;
  const ProductFormPage({super.key, this.existing});

  @override
  State<ProductFormPage> createState() => _ProductFormPageState();
}

class _ProductFormPageState extends State<ProductFormPage> {
  static const _ink = Color(0xff393c50);
  static const _hint = Color(0xff797f95);
  static const _blue = Color(0xff146bb5);
  static const _blueTint = Color(0xffedf6ff);
  static const _bgTop = Color(0xff89c8ff);
  static const _bgBottom = Color(0xffe5f3ff);
  static const _line = Color(0xffdce6f2);
  static const _fieldBg = Color(0xfff7faff);
  static const _green = Color(0xff008c69);
  static const _greenBg = Color(0xffd2f3ea);
  static const _red = Color(0xffed1539);
  static const _redBg = Color(0xffffebee);

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _costSaleCtrl;
  late final TextEditingController _sellCtrl;
  late final TextEditingController _sellStockCtrl;
  bool _priceSyncing = false;
  late final TextEditingController _wholesalePriceCtrl;
  late final TextEditingController _wholesaleMinQtyCtrl;
  late final TextEditingController _taxRateCtrl;
  late final TextEditingController _curStockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _batchCtrl;

  late String _prodType;
  late String _itemType;
  late final ItemOptions _options;
  late bool _showInPos;
  late bool _isActive;
  late bool _allowFractionalQty;

  bool get _isRestaurant => AuthController.instance.isRestaurantPos;
  bool get _isMenuItem =>
      _isRestaurant && _itemType.toUpperCase() == 'MENU_ITEM';
  late String _categoryId;
  late String _category;
  late String _subCategoryId;
  late String _subCategory;
  late String _supplierId;
  late String _supplier;
  late String _image;
  List<Map<String, String>> _categories = [];
  final Map<String, List<Map<String, String>>> _subCategoriesByCatId = {};
  List<SupplierChoice> _suppliers = [];
  late final Future<List<SupplierChoice>> _supplierLookup = _loadProductSuppliers();
  late bool _hasExpiry;
  late bool _isExpiryManaged;
  late bool _wholesaleEnabled;
  bool _saving = false;
  bool _addingCategory = false;

  bool get _isNew => widget.existing == null;

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  void _onPriceChanged(
    TextEditingController source,
    TextEditingController target, {
    required bool multiply,
  }) {
    if (_priceSyncing) return;
    final v = double.tryParse(source.text.trim());
    final f = _options.factor;
    _priceSyncing = true;
    target.text = v != null && f > 0
        ? (multiply ? v * f : v / f).toStringAsFixed(2)
        : '';
    _priceSyncing = false;
  }

  void _resyncDerivedPrices() {
    final f = _options.factor;
    final stockCost = double.tryParse(_costCtrl.text.trim());
    final saleSell = double.tryParse(_sellCtrl.text.trim());
    _priceSyncing = true;
    _costSaleCtrl.text = stockCost != null && f > 0
        ? (stockCost * f).toStringAsFixed(2)
        : '';
    _sellStockCtrl.text = saleSell != null && f > 0
        ? (saleSell / f).toStringAsFixed(2)
        : '';
    _priceSyncing = false;
  }

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _skuCtrl = TextEditingController(text: p?.sku ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _costCtrl = TextEditingController(
      text: p != null && p.costPrice > 0 ? _fmtNum(p.costPrice) : '',
    );
    _sellCtrl = TextEditingController(
      text: p != null && p.sellingPrice > 0 ? _fmtNum(p.sellingPrice) : '',
    );
    _wholesaleEnabled =
        p != null && p.wholesalePrice > 0 && p.minWholesaleQty > 0;
    _wholesalePriceCtrl = TextEditingController(
      text: p != null && p.wholesalePrice > 0 ? _fmtNum(p.wholesalePrice) : '',
    );
    _wholesaleMinQtyCtrl = TextEditingController(
      text: p != null && p.minWholesaleQty > 0
          ? _fmtNum(p.minWholesaleQty)
          : '6',
    );
    _taxRateCtrl = TextEditingController(
      text: p != null && p.taxRate > 0 ? _fmtNum(p.taxRate) : '0',
    );
    _curStockCtrl = TextEditingController(text: _fmtNum(p?.currentStock ?? 0));
    _minStockCtrl = TextEditingController(
      text: p != null ? _fmtNum(p.minimumStock) : '5',
    );
    _expiryCtrl = TextEditingController(text: p?.expiryDate ?? '');
    _batchCtrl = TextEditingController(text: p?.batchNumber ?? '');

    _prodType = p?.productType ?? 'Finished Good';
    _itemType =
        (p?.itemType ??
                (AuthController.instance.isRestaurantPos
                    ? 'MENU_ITEM'
                    : 'READY_ITEM'))
            .toUpperCase();
    _options = ItemOptions(
      stock: p?.stockUnit ?? 'Pcs',
      sale: p?.salesUnit ?? p?.stockUnit ?? 'Pcs',
      factor: p?.saleFactor,
      code: p?.barcode ?? '',
      qrCode: p?.qrCode ?? '',
    );
    _costSaleCtrl = TextEditingController();
    _sellStockCtrl = TextEditingController();
    _resyncDerivedPrices();
    _showInPos = p?.showInPos ?? true;
    _isActive = p?.isActive ?? true;
    _allowFractionalQty = p?.allowFractionalQty ?? false;

    _categoryId = p?.categoryId ?? '';
    _category = p?.categoryName ?? '';
    _subCategoryId = p?.subCategoryId ?? '';
    _subCategory = p?.subCategoryName ?? '';
    _supplierId = p?.supplierId ?? '';
    _supplier = p?.supplierName ?? '';
    _image = p?.image ?? '';
    _hasExpiry = p?.hasExpiry ?? false;
    _isExpiryManaged = p?.isExpiryManaged ?? false;
    _loadLookups();
  }

  @override
  void dispose() {
    _options.dispose();
    for (final c in [
      _nameCtrl,
      _skuCtrl,
      _descCtrl,
      _costCtrl,
      _costSaleCtrl,
      _sellCtrl,
      _sellStockCtrl,
      _wholesalePriceCtrl,
      _wholesaleMinQtyCtrl,
      _taxRateCtrl,
      _curStockCtrl,
      _minStockCtrl,
      _expiryCtrl,
      _batchCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String _genSku() {
    final raw = _nameCtrl.text
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase();
    final prefix = raw.isEmpty
        ? 'PRD'
        : raw.substring(0, raw.length.clamp(0, 6));
    final tail = DateTime.now().millisecondsSinceEpoch.toString();
    return '$prefix-${tail.substring(tail.length - 6)}';
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) {
      _toast('Please fix the highlighted fields');
      return;
    }
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0;
    final sell = double.tryParse(_sellCtrl.text.trim()) ?? 0;

    setState(() => _saving = true);

    final target =
        widget.existing ??
        PosProductItem(
          id: 'local-prod-${DateTime.now().millisecondsSinceEpoch}',
          name: name,
          sku: sku,
        );
    target.name = name;
    target.sku = sku;
    target.barcode = _options.barcode.text.trim();
    target.qrCode = _options.qr.text.trim();
    target.image = _image;
    target.productType = _prodType;
    target.itemType = _isRestaurant ? _itemType.toUpperCase() : 'READY_ITEM';
    target.salesUnit = _options.sale;
    target.stockUnit = _options.stock;
    target.saleFactor = _options.factor;
    target.trackInventory = ![
      'MENU_ITEM',
      'MODIFIER',
    ].contains(target.itemType);
    target.showInPos =
        !_isRestaurant || (target.itemType != 'INGREDIENT' && _showInPos);
    target.allowFractionalQty = _allowFractionalQty;
    target.description = _descCtrl.text.trim();
    target.costPrice = cost;
    target.sellingPrice = sell;
    target.wholesalePrice = _wholesaleEnabled
        ? (double.tryParse(_wholesalePriceCtrl.text.trim()) ?? 0)
        : 0;
    target.minWholesaleQty = _wholesaleEnabled
        ? (double.tryParse(_wholesaleMinQtyCtrl.text.trim()) ?? 0)
        : 0;
    target.taxRate = double.tryParse(_taxRateCtrl.text.trim()) ?? 0;
    if (_isNew) {
      target.currentStock = double.tryParse(_curStockCtrl.text.trim()) ?? 0;
    }
    target.isActive = _isActive;
    target.minimumStock = double.tryParse(_minStockCtrl.text.trim()) ?? 0;
    target.categoryId = _categoryId;
    target.categoryName = _category;
    target.subCategoryId = _subCategoryId;
    target.subCategoryName = _subCategory;
    target.supplierId = _supplierId;
    target.supplierName = _supplier;
    target.hasExpiry = _hasExpiry;
    target.isExpiryManaged = _hasExpiry ? _isExpiryManaged : false;
    target.expiryDate = _hasExpiry ? _expiryCtrl.text.trim() : '';
    target.batchNumber = _hasExpiry ? _batchCtrl.text.trim() : '';

    try {
      final res = await PosDataService.instance.saveProduct({
        'id': target.id,
        'name': target.name,
        'sku': target.sku,
        'barcode': target.barcode,
        'qrCode': target.qrCode,
        'image': target.image,
        'mainImage': target.image,
        'description': target.description,
        'productType': target.productType,
        'itemType': target.itemType,
        'showInPos': target.showInPos,
        'trackInventory': target.trackInventory,
        'trackStock': target.trackInventory,
        'costPrice': target.costPrice,
        'sellingPrice': target.sellingPrice,
        'wholesalePrice': target.wholesalePrice,
        'minWholesaleQty': target.minWholesaleQty,
        'taxRate': target.taxRate,
        'stockQuantity': target.currentStock,
        'minStock': target.minimumStock,
        'unit': target.stockUnit,
        'stockUnit': target.stockUnit,
        'stockUnitName': target.stockUnit,
        'salesUnit': target.salesUnit,
        'salesUnitName': target.salesUnit,
        'salesConversionFactor': target.saleFactor,
        'conversionFactor': target.saleFactor,
        'allowFractionalQty': target.allowFractionalQty,
        if (target.categoryId.isNotEmpty) 'categoryId': target.categoryId,
        if (target.subCategoryId.isNotEmpty)
          'subcategoryId': target.subCategoryId,
        'categoryName': target.categoryName,
        'subCategoryName': target.subCategoryName,
        'supplierId': target.supplierId.isEmpty ? null : target.supplierId,
        'supplierName': target.supplierName,
        'hasExpiry': target.hasExpiry,
        'isExpiryManaged': target.isExpiryManaged,
        'expiryDate': target.expiryDate,
        'batchNumber': target.batchNumber,
        'isActive': target.isActive,
      });
      if (!mounted) return;
      if (!res.success) {
        setState(() => _saving = false);
        _toast(
          res.message.isNotEmpty
              ? res.message
              : 'Could not save item — try again',
        );
        return;
      }
      if (_isNew) _products.insert(0, target);
      _toast(_isNew ? 'Item saved' : 'Item updated');
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('Save failed — ${err.toString()}');
    }
  }

  Future<List<SupplierChoice>> _loadProductSuppliers() async {
    try {
      final rows = await PosDataService.instance.loadSuppliers();
      return rows.map((row) => <String, String>{
        'id': (row['id'] ?? row['_id'] ?? '').toString(),
        'name': (row['name'] ?? row['companyName'] ?? '').toString(),
        'phone': (row['phone'] ?? '').toString(),
        'code': (row['code'] ?? '').toString(),
        'email': (row['email'] ?? '').toString(),
      }).where((row) => row['name']!.isNotEmpty && row['id']!.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  Future<SupplierChoice> _createProductSupplier(String name, String phone) async {
    final result = await PosDataService.instance.saveSupplier({'name': name, 'phone': phone});
    if (!result.success) throw StateError(result.message);
    final supplier = result.data as Map;
    final id = (supplier['id'] ?? supplier['_id'] ?? '').toString();
    if (id.isEmpty) throw StateError('Supplier ID is missing.');
    final choice = {'id': id, 'name': name, 'phone': phone};
    _suppliers = [..._suppliers.where((row) => row['id'] != id), choice];
    return choice;
  }

  Future<void> _loadLookups() async {
    try {
      final cats = await PosDataService.instance.loadCategories();
      final supList = await _supplierLookup;
      if (!mounted) return;

      final rootCats = <Map<String, String>>[];
      final subsMap = <String, List<Map<String, String>>>{};
      for (final c in cats) {
        final id = (c['id'] ?? c['_id'] ?? '').toString().trim();
        final name = (c['name'] ?? '').toString().trim();
        final parentId = (c['parentId'] ?? c['parent_id'] ?? '')
            .toString()
            .trim();
        if (id.isEmpty || name.isEmpty) continue;
        if (parentId.isEmpty) {
          rootCats.add({'id': id, 'name': name});
        } else {
          subsMap.putIfAbsent(parentId, () => []).add({'id': id, 'name': name});
        }
      }

      setState(() {
        _categories = rootCats;
        _subCategoriesByCatId
          ..clear()
          ..addAll(subsMap);
        _suppliers = {
          for (final supplier in [...supList, ..._suppliers]) supplier['id']: supplier,
        }.values.toList();

        if (_categoryId.isNotEmpty && _category.isEmpty) {
          final match = _categories.where((c) => c['id'] == _categoryId);
          if (match.isNotEmpty) _category = match.first['name']!;
        } else if (_category.isNotEmpty && _categoryId.isEmpty) {
          final match = _categories.where(
            (c) => c['name']!.toLowerCase() == _category.toLowerCase(),
          );
          if (match.isNotEmpty) _categoryId = match.first['id']!;
        }

        final subsForCat = _subCategoriesByCatId[_categoryId] ?? const [];
        if (_subCategoryId.isNotEmpty && _subCategory.isEmpty) {
          final match = subsForCat.where((s) => s['id'] == _subCategoryId);
          if (match.isNotEmpty) _subCategory = match.first['name']!;
        } else if (_subCategory.isNotEmpty && _subCategoryId.isEmpty) {
          final match = subsForCat.where(
            (s) => s['name']!.toLowerCase() == _subCategory.toLowerCase(),
          );
          if (match.isNotEmpty) _subCategoryId = match.first['id']!;
        }

        if (_supplierId.isNotEmpty && _supplier.isEmpty) {
          final match = _suppliers.where((s) => s['id'] == _supplierId);
          if (match.isNotEmpty) _supplier = match.first['name']!;
        } else if (_supplier.isNotEmpty && _supplierId.isEmpty) {
          final match = _suppliers.where(
            (s) => s['name']!.toLowerCase() == _supplier.toLowerCase(),
          );
          if (match.isNotEmpty) _supplierId = match.first['id']!;
        }
      });
    } catch (_) {
      // ignore lookup failures offline
    }
  }

  Future<void> _quickAddCategory({required bool isSub}) async {
    if (_addingCategory) return;
    if (isSub && _categoryId.isEmpty) {
      _toast('Select a category first');
      return;
    }
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          isSub ? 'Add sub-category' : 'Add category',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: _boxDeco().copyWith(hintText: 'Name *'),
          onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            style: ElevatedButton.styleFrom(
              backgroundColor: _blue,
              foregroundColor: Colors.white,
            ),
            child: const Text('Add & select'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), ctrl.dispose);
    if (name == null || name.isEmpty) {
      if (name != null) _toast('Category name is required');
      return;
    }

    setState(() => _addingCategory = true);
    try {
      final newId = 'local-cat-${DateTime.now().millisecondsSinceEpoch}';
      final payload = <String, dynamic>{
        'id': newId,
        'name': name,
        if (isSub && _categoryId.isNotEmpty) 'parentId': _categoryId,
      };
      final res = await PosDataService.instance.saveCategory(payload);
      if (!mounted) return;
      if (!res.success) {
        _toast(
          res.message.isNotEmpty
              ? res.message
              : 'Could not save category — try again',
        );
        return;
      }

      setState(() {
        if (isSub) {
          final list = _subCategoriesByCatId.putIfAbsent(_categoryId, () => []);
          if (!list.any(
            (s) => s['name']!.toLowerCase() == name.toLowerCase(),
          )) {
            list.add({'id': newId, 'name': name});
          }
          _subCategoryId = newId;
          _subCategory = name;
        } else {
          if (!_categories.any(
            (c) => c['name']!.toLowerCase() == name.toLowerCase(),
          )) {
            _categories.add({'id': newId, 'name': name});
          }
          _categoryId = newId;
          _category = name;
          _subCategoryId = '';
          _subCategory = '';
        }
      });
      _toast(isSub ? 'Sub-category added' : 'Category added');
    } catch (err) {
      if (!mounted) return;
      _toast('Category save failed — ${err.toString()}');
    } finally {
      if (mounted) setState(() => _addingCategory = false);
    }
  }

  Future<void> _pickDate(TextEditingController ctrl) async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(ctrl.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null) return;
    final iso =
        '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    setState(() => ctrl.text = iso);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 2200),
      ),
    );
  }

  List<Map<String, String>> _uniqueById(List<Map<String, String>> rows) {
    final seen = <String>{};
    final out = <Map<String, String>>[];
    for (final row in rows) {
      final id = (row['id'] ?? '').trim();
      if (id.isEmpty || !seen.add(id)) continue;
      out.add(row);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _uniqueById([
      ..._categories,
      if (_categoryId.isNotEmpty &&
          !_categories.any((c) => c['id'] == _categoryId))
        {
          'id': _categoryId,
          'name': _category.isEmpty ? _categoryId : _category,
        },
    ]);
    final subsList = _uniqueById([
      ...(_categoryId.isNotEmpty
          ? (_subCategoriesByCatId[_categoryId] ??
                const <Map<String, String>>[])
          : const <Map<String, String>>[]),
      if (_subCategoryId.isNotEmpty &&
          !(_subCategoriesByCatId[_categoryId] ?? const []).any(
            (s) => s['id'] == _subCategoryId,
          ))
        {
          'id': _subCategoryId,
          'name': _subCategory.isEmpty ? _subCategoryId : _subCategory,
        },
    ]);
    final costVal = double.tryParse(_costCtrl.text.trim()) ?? 0;
    final sellVal = double.tryParse(_sellCtrl.text.trim()) ?? 0;
    final profit = sellVal - costVal * _options.factor;
    final marginPct = sellVal > 0 ? (profit / sellVal) * 100 : 0.0;

    return Scaffold(
      backgroundColor: _bgBottom,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        titleSpacing: 0,
        centerTitle: false,
        title: Text(
          _isNew ? 'Add Item' : 'Edit Item',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: _ink,
          ),
        ),
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _sectionCard(
                      icon: Icons.inventory_2_outlined,
                      title: 'Basic Information',
                      subtitle: 'Name, SKU, item type, and product photo',
                      children: [
                        _imagePickerCard(),
                        ItemCodes(_options),
                        _field(
                          'Item Name *',
                          _nameCtrl,
                          hint: 'e.g. Chicken Burger, Mineral Water 500ml',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Item name is required'
                              : null,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _field(
                                'SKU *',
                                _skuCtrl,
                                hint: 'Unique item code',
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                    ? 'SKU is required'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: SizedBox(
                                height: 46,
                                child: OutlinedButton.icon(
                                  onPressed: () =>
                                      setState(() => _skuCtrl.text = _genSku()),
                                  icon: const Icon(
                                    Icons.autorenew_rounded,
                                    size: 16,
                                  ),
                                  label: const Text('Auto'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _blue,
                                    backgroundColor: _blueTint,
                                    side: const BorderSide(color: _line),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        _dropdown(
                          'Product Type',
                          _prodType,
                          const ['Finished Good', 'Raw Material', 'Service'],
                          (v) =>
                              setState(() => _prodType = v ?? 'Finished Good'),
                        ),
                        if (_isRestaurant) ...[
                          _dropdown(
                            'Restaurant Item Type',
                            _itemType,
                            const [
                              'MENU_ITEM',
                              'READY_ITEM',
                              'INGREDIENT',
                              'MODIFIER',
                            ],
                            (v) => setState(() {
                              _itemType = (v ?? 'MENU_ITEM').toUpperCase();
                              if (_itemType == 'INGREDIENT') {
                                _showInPos = false;
                              } else if (_itemType == 'MENU_ITEM') {
                                _showInPos = true;
                              }
                            }),
                            itemLabel: (val) => switch (val) {
                              'MENU_ITEM' => 'Menu Item (made to order)',
                              'READY_ITEM' => 'Ready Item (resale / drinks)',
                              'INGREDIENT' => 'Ingredient (raw material)',
                              'MODIFIER' => 'Modifier (add-on)',
                              _ => val,
                            },
                          ),
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: _fieldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _line),
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              child: SwitchListTile.adaptive(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                activeThumbColor: Colors.white,
                                activeTrackColor: _blue,
                                title: const Text(
                                  'Show in POS',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                ),
                                subtitle: const Text(
                                  'Hide ingredients from cashier screen',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: _hint,
                                  ),
                                ),
                                value: _showInPos && _itemType != 'INGREDIENT',
                                onChanged: _itemType == 'INGREDIENT'
                                    ? null
                                    : (v) => setState(() => _showInPos = v),
                              ),
                            ),
                          ),
                        ],
                        _field(
                          'Description',
                          _descCtrl,
                          lines: 2,
                          hint: 'Optional notes or short description',
                          bottomPadding: 0,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _sectionCard(
                      icon: Icons.payments_outlined,
                      title: 'Pricing & Stock',
                      subtitle:
                          'Cost per stock unit and selling price per sale unit',
                      children: [
                        ItemUnits(
                          _options,
                          _sellCtrl,
                          assignedUnits: widget.existing?.assignedUnits ?? const [],
                          onChanged: () {
                            _resyncDerivedPrices();
                            setState(() {});
                          },
                        ),
                        if (_options.stock != _options.sale) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Cost / ${_options.stock}',
                                  _costCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) {
                                    _onPriceChanged(
                                      _costCtrl,
                                      _costSaleCtrl,
                                      multiply: true,
                                    );
                                    setState(() {});
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Sell / ${_options.stock}',
                                  _sellStockCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) {
                                    _onPriceChanged(
                                      _sellStockCtrl,
                                      _sellCtrl,
                                      multiply: true,
                                    );
                                    setState(() {});
                                  },
                                ),
                              ),
                            ],
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Cost / ${_options.sale}',
                                  _costSaleCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) {
                                    _onPriceChanged(
                                      _costSaleCtrl,
                                      _costCtrl,
                                      multiply: false,
                                    );
                                    setState(() {});
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Price / ${_options.sale} *',
                                  _sellCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) {
                                    _onPriceChanged(
                                      _sellCtrl,
                                      _sellStockCtrl,
                                      multiply: false,
                                    );
                                    setState(() {});
                                  },
                                  validator: (v) {
                                    final val =
                                        double.tryParse((v ?? '').trim()) ?? 0;
                                    if (val <= 0) return 'Must be > 0';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Cost / ${_options.stock}',
                                  _costCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Price / ${_options.sale} *',
                                  _sellCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  onChanged: (_) => setState(() {}),
                                  validator: (v) {
                                    final val =
                                        double.tryParse((v ?? '').trim()) ?? 0;
                                    if (val <= 0) return 'Must be > 0';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        if (sellVal > 0)
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: profit >= 0 ? _greenBg : _redBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: profit >= 0
                                    ? _green.withValues(alpha: 0.3)
                                    : _red.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Estimated Profit',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: profit >= 0 ? _green : _red,
                                  ),
                                ),
                                Text(
                                  '${_pkr(profit)} (${marginPct.toStringAsFixed(1)}%)',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: profit >= 0 ? _green : _red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SwitchListTile.adaptive(
                          title: const Text('Active item'),
                          subtitle: const Text(
                            'Available for sale when active',
                          ),
                          value: _isActive,
                          onChanged: (value) =>
                              setState(() => _isActive = value),
                        ),
                        _field(
                          'Tax Rate (%)',
                          _taxRateCtrl,
                          hint: '0',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: _fieldBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _line),
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile.adaptive(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              activeThumbColor: Colors.white,
                              activeTrackColor: _blue,
                              title: const Text(
                                'Enable Wholesale Price',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _ink,
                                ),
                              ),
                              subtitle: const Text(
                                'Apply wholesale rate automatically when sale qty meets minimum',
                                style: TextStyle(fontSize: 11.5, color: _hint),
                              ),
                              value: _wholesaleEnabled,
                              onChanged: (v) => setState(() {
                                _wholesaleEnabled = v;
                                if (v &&
                                    _wholesaleMinQtyCtrl.text.trim().isEmpty) {
                                  _wholesaleMinQtyCtrl.text = '6';
                                }
                              }),
                            ),
                          ),
                        ),
                        if (_wholesaleEnabled) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _field(
                                  'Wholesale Price *',
                                  _wholesalePriceCtrl,
                                  hint: '0',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  validator: (v) {
                                    if (!_wholesaleEnabled) return null;
                                    final val =
                                        double.tryParse((v ?? '').trim()) ?? 0;
                                    if (val <= 0) return 'Must be > 0';
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Min Wholesale Qty *',
                                  _wholesaleMinQtyCtrl,
                                  hint: 'e.g. 6',
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  validator: (v) {
                                    if (!_wholesaleEnabled) return null;
                                    final val =
                                        double.tryParse((v ?? '').trim()) ?? 0;
                                    if (val <= 0) return 'Must be > 0';
                                    return null;
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (_isMenuItem)
                          Material(
                            type: MaterialType.transparency,
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              activeThumbColor: Colors.white,
                              activeTrackColor: _blue,
                              title: const Text(
                                'Allow decimal qty (e.g. 1.5 Kg)',
                                style: TextStyle(fontSize: 13, color: _ink),
                              ),
                              value: _allowFractionalQty,
                              onChanged: (v) =>
                                  setState(() => _allowFractionalQty = v),
                            ),
                          )
                        else
                          _field(
                            'Current Stock (${_options.stock})',
                            _curStockCtrl,
                            readOnly: !_isNew,
                            keyboard: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        _field(
                          'Minimum Stock (Low-stock Alert)',
                          _minStockCtrl,
                          hint: '5',
                          keyboard: TextInputType.number,
                          bottomPadding: 0,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _sectionCard(
                      icon: Icons.category_outlined,
                      title: 'Category & Supplier',
                      subtitle: 'Classify item and link preferred supplier',
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _idDropdown(
                                'Category',
                                valueId:
                                    categories.any(
                                      (c) => c['id'] == _categoryId,
                                    )
                                    ? _categoryId
                                    : null,
                                options: categories,
                                hint: 'Select category...',
                                onChanged: (id) {
                                  setState(() {
                                    _categoryId = id ?? '';
                                    final match = categories.where(
                                      (c) => c['id'] == _categoryId,
                                    );
                                    _category = match.isNotEmpty
                                        ? (match.first['name'] ?? '')
                                        : '';
                                    _subCategory = '';
                                    _subCategoryId = '';
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: SizedBox(
                                width: 46,
                                height: 46,
                                child: OutlinedButton(
                                  onPressed: _addingCategory
                                      ? null
                                      : () => _quickAddCategory(isSub: false),
                                  style: OutlinedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    foregroundColor: _blue,
                                    backgroundColor: _blueTint,
                                    side: const BorderSide(color: _line),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: _addingCategory
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _blue,
                                          ),
                                        )
                                      : const Icon(Icons.add_rounded),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: _idDropdown(
                                'Sub-Category',
                                valueId:
                                    subsList.any(
                                      (s) => s['id'] == _subCategoryId,
                                    )
                                    ? _subCategoryId
                                    : null,
                                options: subsList,
                                hint: _categoryId.isEmpty
                                    ? 'Select category first'
                                    : 'Select sub-category...',
                                onChanged: (id) {
                                  setState(() {
                                    _subCategoryId = id ?? '';
                                    final match = subsList.where(
                                      (s) => s['id'] == _subCategoryId,
                                    );
                                    _subCategory = match.isNotEmpty
                                        ? (match.first['name'] ?? '')
                                        : '';
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: SizedBox(
                                width: 46,
                                height: 46,
                                child: OutlinedButton(
                                  onPressed:
                                      _categoryId.isEmpty || _addingCategory
                                      ? null
                                      : () => _quickAddCategory(isSub: true),
                                  style: OutlinedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    foregroundColor: _blue,
                                    backgroundColor: _blueTint,
                                    side: const BorderSide(color: _line),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: _addingCategory
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: _blue,
                                          ),
                                        )
                                      : const Icon(Icons.add_rounded),
                                ),
                              ),
                            ),
                          ],
                        ),
                        InkWell(
                          onTap: () async {
                            final choice = await pickSupplier(
                              context,
                              _suppliers,
                              _supplierId,
                              create: _createProductSupplier,
                              loading: _supplierLookup,
                            );
                            if (choice == null || !mounted) return;
                            setState(() {
                              _supplier = choice['name'] ?? '';
                              _supplierId = choice['id'] ?? '';
                            });
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Supplier',
                              border: OutlineInputBorder(),
                              suffixIcon: Icon(Icons.chevron_right),
                            ),
                            child: Text(
                              _supplier.isEmpty
                                  ? 'Select supplier (optional)...'
                                  : _supplier,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _sectionCard(
                      icon: Icons.event_available_outlined,
                      title: 'Expiry & Batch',
                      subtitle: 'Optional expiry date and batch tracking',
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: _fieldBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _line),
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            borderRadius: BorderRadius.circular(10),
                            clipBehavior: Clip.antiAlias,
                            child: SwitchListTile.adaptive(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              activeThumbColor: Colors.white,
                              activeTrackColor: _blue,
                              title: const Text(
                                'Track Expiry & Batch',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: _ink,
                                ),
                              ),
                              subtitle: const Text(
                                'Enable for perishable or batch-tracked items',
                                style: TextStyle(fontSize: 11.5, color: _hint),
                              ),
                              value: _hasExpiry,
                              onChanged: (v) => setState(() {
                                _hasExpiry = v;
                                if (!v) _isExpiryManaged = false;
                              }),
                            ),
                          ),
                        ),
                        if (_hasExpiry) ...[
                          const SizedBox(height: 12),
                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: _fieldBg,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: _line),
                            ),
                            child: Material(
                              type: MaterialType.transparency,
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              child: SwitchListTile.adaptive(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                activeThumbColor: Colors.white,
                                activeTrackColor: _blue,
                                title: const Text(
                                  'Expiry Managed Alerts',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: _ink,
                                  ),
                                ),
                                value: _isExpiryManaged,
                                onChanged: (v) =>
                                    setState(() => _isExpiryManaged = v),
                              ),
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _dateField(
                                  'Expiry Date',
                                  _expiryCtrl,
                                  () => _pickDate(_expiryCtrl),
                                  bottomPadding: 0,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Batch Number',
                                  _batchCtrl,
                                  hint: 'e.g. B-101',
                                  bottomPadding: 0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: _line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _ink,
                    minimumSize: const Size.fromHeight(48),
                    side: const BorderSide(color: _line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _line,
                    minimumSize: const Size.fromHeight(48),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _isNew ? 'Save Item' : 'Update Item',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required List<Widget> children,
  }) {
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      surfaceTintColor: Colors.white,
      shadowColor: Colors.black38,
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _blueTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _line),
                  ),
                  child: Icon(icon, size: 18, color: _blue),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: _ink,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 11.5, color: _hint),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: _line),
            ),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _imagePickerCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _fieldBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 60,
            height: 60,
            child: PosImageView(
              source: _image,
              borderRadius: BorderRadius.circular(10),
              fallback: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _line),
                ),
                child: const Icon(Icons.inventory_2_outlined, color: _hint),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Item Photo',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        final path = await PosImageHelper.pickImageWithSheet(
                          context,
                          hasExisting: _image.isNotEmpty,
                        );
                        if (path != null && mounted) {
                          setState(() => _image = path);
                        }
                      },
                      icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                      label: Text(
                        _image.isEmpty ? 'Camera / Gallery' : 'Change Photo',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _blue,
                        side: const BorderSide(color: _line),
                        backgroundColor: Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (_image.isNotEmpty)
                      TextButton(
                        onPressed: () => setState(() => _image = ''),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          'Remove',
                          style: TextStyle(color: _red, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    String? hint,
    TextInputType? keyboard,
    int lines = 1,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
    double bottomPadding = 12,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextFormField(
            controller: ctrl,
            keyboardType: keyboard,
            maxLines: lines,
            readOnly: readOnly,
            onChanged: onChanged,
            validator: validator,
            decoration: _boxDeco().copyWith(hintText: hint),
          ),
        ],
      ),
    );
  }

  Widget _dateField(
    String label,
    TextEditingController ctrl,
    VoidCallback onPick, {
    double bottomPadding = 12,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextField(
            controller: ctrl,
            readOnly: true,
            onTap: onPick,
            decoration: _boxDeco().copyWith(
              hintText: 'YYYY-MM-DD',
              suffixIcon: IconButton(
                onPressed: onPick,
                icon: const Icon(Icons.calendar_today_outlined, size: 18),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<String> items,
    ValueChanged<String?> onChanged, {
    String? hint,
    String Function(String)? itemLabel,
    double bottomPadding = 12,
  }) {
    final unique = <String>[];
    for (final item in items) {
      final v = item.trim();
      if (v.isEmpty || unique.contains(v)) continue;
      unique.add(v);
    }
    final safeValue = (value != null && unique.contains(value)) ? value : null;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            key: ValueKey('$label-$safeValue-${unique.length}'),
            initialValue: safeValue,
            isDense: true,
            isExpanded: true,
            hint: hint == null
                ? null
                : Text(hint, overflow: TextOverflow.ellipsis),
            decoration: _boxDeco(),
            items: [
              for (final item in unique)
                DropdownMenuItem(
                  value: item,
                  child: Text(
                    itemLabel != null ? itemLabel(item) : item,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  /// Category / subcategory dropdown keyed by id (duplicate names OK).
  Widget _idDropdown(
    String label, {
    required String? valueId,
    required List<Map<String, String>> options,
    required ValueChanged<String?> onChanged,
    String? hint,
  }) {
    final safeValue =
        (valueId != null && options.any((o) => o['id'] == valueId))
        ? valueId
        : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            key: ValueKey('$label-$safeValue-${options.length}'),
            initialValue: safeValue,
            isDense: true,
            isExpanded: true,
            hint: hint == null
                ? null
                : Text(hint, overflow: TextOverflow.ellipsis),
            decoration: _boxDeco(),
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o['id'],
                  child: Text(
                    (o['name'] ?? o['id'] ?? '').toString(),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco() {
    return InputDecoration(
      filled: true,
      fillColor: _fieldBg,
      isDense: true,
      hintStyle: const TextStyle(color: _hint, fontSize: 13.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _blue, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _red, width: 1.5),
      ),
    );
  }
}
