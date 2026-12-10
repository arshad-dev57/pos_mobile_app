import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/master_sqlite_db.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/mj_menu_seed.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/barcode_scanner_page.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';

const _restaurantSoldByUnits = [
  'Pcs',
  'Plate',
  'Half Plate',
  'Portion',
  'Karhai',
  'Kg',
  'g',
  'Litre',
  'ml',
  'Box',
  'Dozen',
];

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
  String id;
  String name;
  String sku;
  String barcode;
  String qrCode;
  String image;
  String productType;
  /// Restaurant: MENU_ITEM | READY_ITEM | INGREDIENT | MODIFIER
  String itemType;
  String salesUnit;
  bool showInPos;
  bool trackInventory;
  bool allowFractionalQty;
  String description;
  String tags;
  double costPrice;
  double sellingPrice;
  double landingCost;
  String currency;
  double taxRate;
  String taxType;
  String stockUnit;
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
    this.salesUnit = 'Pcs',
    this.showInPos = true,
    this.trackInventory = true,
    this.allowFractionalQty = false,
    this.description = '',
    this.tags = '',
    this.costPrice = 0,
    this.sellingPrice = 0,
    this.landingCost = 0,
    this.currency = 'PKR',
    this.taxRate = 0,
    this.taxType = 'Exclusive',
    this.stockUnit = 'Pcs',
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
  const ProductsScreen({super.key, this.embedded = true});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  static const int _pageSize = 200;

  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _searchDebounce;
  String _search = '';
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

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
    MasterSyncService.instance.addListener(_onSyncChanged);
    _bootstrapCatalog();
  }

  Future<void> _bootstrapCatalog() async {
    await MjMenuSeed.ensureSeeded();
    if (!mounted) return;
    await _loadProducts(reset: true);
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
      name: (p['name'] ?? 'Product').toString(),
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
      currentStock: MasterSqliteDb.parseStockOf(p),
      minimumStock:
          double.tryParse('${p['minStock'] ?? p['minimumStock'] ?? 5}') ?? 5,
      stockUnit: (p['unit'] ?? p['stockUnit'] ?? p['stockUnitName'] ?? 'Pcs')
          .toString(),
      itemType: (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase(),
      salesUnit: (p['salesUnitName'] ??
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

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        _toolbar(),
        Expanded(child: _wide ? _tableView() : _cardList()),
      ],
    );
    if (widget.embedded) {
      return ColoredBox(color: ProdColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: ProdColors.bg,
      appBar: AppBar(
        backgroundColor: ProdColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Products'),
      ),
      body: body,
    );
  }

  Widget _toolbar() {
    final allCount = _stats['all'] ?? _products.length;
    final inCount = _stats['in_stock'] ?? 0;
    final lowCount = _stats['low'] ?? 0;
    final outCount = _stats['out'] ?? 0;
    final totalQty = _stats['total_qty'] ?? 0;
    final syncing = MasterSyncService.instance.isSyncing;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Products',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: ProdColors.ink,
                          ),
                        ),
                        if (syncing) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$allCount items • Total Qty: $totalQty',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: ProdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: _openScanLookup,
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 17),
                label: Text(_wide ? 'Scan QR/Barcode' : 'Scan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ProdColors.brand,
                  backgroundColor: ProdColors.pillBg,
                  side: const BorderSide(color: ProdColors.line),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 38),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: () => _openProductForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Product'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ProdColors.brand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            decoration: _fieldDeco(
              hint: 'Search by name, SKU, or barcode...',
              icon: Icons.search_rounded,
            ),
            onChanged: (v) {
              _search = v.trim().toLowerCase();
              _searchDebounce?.cancel();
              _searchDebounce = Timer(const Duration(milliseconds: 200), () {
                if (mounted) _loadProducts(reset: true);
              });
            },
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _filterChip('All ($allCount)', 'all'),
              _filterChip('In Stock ($inCount)', 'in_stock'),
              _filterChip('Low Stock ($lowCount)', 'low'),
              _filterChip('Out of Stock ($outCount)', 'out'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _stockFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) {
        if (_stockFilter == value) return;
        setState(() => _stockFilter = value);
        _loadProducts(reset: true);
      },
      selectedColor: ProdColors.brand,
      backgroundColor: ProdColors.pillBg,
      side: const BorderSide(color: ProdColors.line),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: active ? Colors.white : ProdColors.ink,
      ),
      visualDensity: VisualDensity.compact,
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
                  ? 'No products found'
                  : 'No products match this search or filter.',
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
        // Local reload only — use Settings → Get from Cloud for API refresh.
        await _loadProducts(reset: true);
      },
      child: ListView.separated(
        controller: _scrollCtrl,
        padding: const EdgeInsets.all(14),
        itemCount: rows.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          if (i >= rows.length) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: _loadingMore
                    ? const CircularProgressIndicator(strokeWidth: 2)
                    : TextButton(
                        onPressed: () => _loadProducts(reset: false),
                        child: const Text('Load more products'),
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
    final stockColor = p.currentStock <= 0
        ? ProdColors.red
        : (p.currentStock <= p.minimumStock
              ? ProdColors.amber
              : ProdColors.green);
    final pastel =
        ProdColors.pastelPalette[(p.name.isEmpty ? 0 : p.name.codeUnitAt(0)) %
            ProdColors.pastelPalette.length];
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openProductForm(p),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ProdColors.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: ProdColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 44,
              height: 44,
              child: PosImageView(
                source: p.image,
                borderRadius: BorderRadius.circular(12),
                fallback: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: pastel,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: ProdColors.ink,
                    size: 21,
                  ),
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
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ProdColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${p.sku}${p.categoryName.isNotEmpty ? ' · ${p.categoryName}' : ''}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: ProdColors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _badge(_pkr(p.sellingPrice), ProdColors.brand),
                      _badge(
                        '${_fmtNum(p.currentStock)} ${p.stockUnit}',
                        stockColor,
                      ),
                      if (p.taxRate > 0)
                        _badge(
                          'Tax ${p.taxRate.toStringAsFixed(0)}%',
                          ProdColors.muted,
                        ),
                      _badge(
                        p.isActive ? 'Active' : 'Inactive',
                        p.isActive ? ProdColors.green : ProdColors.red,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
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
          ],
        ),
      ),
    );
  }

  Widget _tableView() {
    final rows = _visible;
    if (rows.isEmpty) return _empty();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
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
                    DataCell(Text(_pkr(p.sellingPrice))),
                    DataCell(
                      Text(
                        p.taxRate > 0
                            ? '${p.taxRate.toStringAsFixed(1)}%'
                            : '—',
                      ),
                    ),
                    DataCell(
                      _badge(
                        '${_fmtNum(p.currentStock)} ${p.stockUnit}',
                        p.currentStock <= 0
                            ? ProdColors.red
                            : (p.currentStock <= p.minimumStock
                                  ? ProdColors.amber
                                  : ProdColors.green),
                      ),
                    ),
                    DataCell(
                      _badge(
                        p.isActive ? 'Active' : 'Inactive',
                        p.isActive ? ProdColors.green : ProdColors.red,
                      ),
                    ),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
      setState(() => _search = code.toLowerCase());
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
      _toast(existing == null ? 'Product added' : 'Product updated');
    }
  }

  void _deleteProduct(PosProductItem p) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete product?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text('Delete “${p.name}” (${p.sku})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _products.remove(p));
              PosDataService.instance.deleteProduct(p.id);
              _toast('Product deleted');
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
  late final TextEditingController _nameCtrl;
  late final TextEditingController _skuCtrl;
  late final TextEditingController _barcodeCtrl;
  late final TextEditingController _qrCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _tagsCtrl;
  late final TextEditingController _costCtrl;
  late final TextEditingController _sellCtrl;
  late final TextEditingController _landingCtrl;
  late final TextEditingController _taxRateCtrl;
  late final TextEditingController _curStockCtrl;
  late final TextEditingController _minStockCtrl;
  late final TextEditingController _maxStockCtrl;
  late final TextEditingController _brandCtrl;
  late final TextEditingController _modelCtrl;
  late final TextEditingController _suppSkuCtrl;
  late final TextEditingController _leadCtrl;
  late final TextEditingController _reorderCtrl;
  late final TextEditingController _palletCtrl;
  late final TextEditingController _shelfCtrl;
  late final TextEditingController _tempMinCtrl;
  late final TextEditingController _tempMaxCtrl;
  late final TextEditingController _weightCtrl;
  late final TextEditingController _lengthCtrl;
  late final TextEditingController _widthCtrl;
  late final TextEditingController _heightCtrl;
  late final TextEditingController _colorCtrl;
  late final TextEditingController _materialCtrl;
  late final TextEditingController _finishCtrl;
  late final TextEditingController _expiryCtrl;
  late final TextEditingController _mfgDateCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _shelfLifeCtrl;
  late final TextEditingController _defBatchQtyCtrl;
  late final TextEditingController _hsCodeCtrl;
  late final TextEditingController _freightClassCtrl;
  late final TextEditingController _stackLimitCtrl;
  late final TextEditingController _unNumberCtrl;
  late final TextEditingController _handlingCtrl;
  late final TextEditingController _warrantyPeriodCtrl;
  late final TextEditingController _returnDaysCtrl;
  late final TextEditingController _notesCtrl;

  late String _prodType;
  late String _itemType;
  late String _salesUnit;
  late bool _showInPos;
  late bool _allowFractionalQty;
  late String _currency;
  late String _taxType;
  late String _stockUnit;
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
  List<Map<String, String>> _suppliers = [];
  late String _rack;
  late String _zone;
  late String _storageCond;
  late String _weightUnit;
  late String _dimensionUnit;
  late String _size;
  late String _bulkUnit;
  late String _countryOfOrigin;
  late String _shippingClass;
  late String _warrantyUnit;
  late bool _hasExpiry;
  late bool _isBatch;
  late bool _isSerial;
  late bool _isExpiryManaged;
  late bool _isBulkManaged;
  late bool _hasIndividualTracking;
  late bool _dangerousGoods;
  late bool _isReturnable;
  int _activeTab = 0;
  bool _saving = false;
  bool _addingCategory = false;

  bool get _isNew => widget.existing == null;
  bool get _wide => MediaQuery.sizeOf(context).width >= 700;

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _nameCtrl = TextEditingController(text: p?.name ?? '');
    _skuCtrl = TextEditingController(text: p?.sku ?? '');
    _barcodeCtrl = TextEditingController(text: p?.barcode ?? '');
    _qrCtrl = TextEditingController(text: p?.qrCode ?? '');
    _descCtrl = TextEditingController(text: p?.description ?? '');
    _tagsCtrl = TextEditingController(text: p?.tags ?? '');
    _costCtrl = TextEditingController(
      text: p != null && p.costPrice > 0 ? _fmtNum(p.costPrice) : '',
    );
    _sellCtrl = TextEditingController(
      text: p != null && p.sellingPrice > 0 ? _fmtNum(p.sellingPrice) : '',
    );
    _landingCtrl = TextEditingController(
      text: p != null && p.landingCost > 0 ? _fmtNum(p.landingCost) : '',
    );
    _taxRateCtrl = TextEditingController(
      text: p != null && p.taxRate > 0 ? _fmtNum(p.taxRate) : '0',
    );
    _curStockCtrl = TextEditingController(text: _fmtNum(p?.currentStock ?? 0));
    _minStockCtrl = TextEditingController(
      text: p != null ? _fmtNum(p.minimumStock) : '5',
    );
    _maxStockCtrl = TextEditingController(
      text: p != null ? _fmtNum(p.maximumStock) : '500',
    );
    _brandCtrl = TextEditingController(text: p?.brand ?? '');
    _modelCtrl = TextEditingController(text: p?.modelNumber ?? '');
    _suppSkuCtrl = TextEditingController(text: p?.supplierSku ?? '');
    _leadCtrl = TextEditingController(
      text: p != null && p.leadTimeDays > 0 ? '${p.leadTimeDays}' : '',
    );
    _reorderCtrl = TextEditingController(
      text: p != null ? _fmtNum(p.reorderPoint) : '10',
    );
    _palletCtrl = TextEditingController(text: p?.palletNumber ?? '');
    _shelfCtrl = TextEditingController(text: p?.shelfNumber ?? '');
    _tempMinCtrl = TextEditingController(text: p?.tempMin ?? '');
    _tempMaxCtrl = TextEditingController(text: p?.tempMax ?? '');
    _weightCtrl = TextEditingController(
      text: p != null && p.weight > 0 ? _fmtNum(p.weight) : '',
    );
    _lengthCtrl = TextEditingController(text: p?.length ?? '');
    _widthCtrl = TextEditingController(text: p?.width ?? '');
    _heightCtrl = TextEditingController(text: p?.height ?? '');
    _colorCtrl = TextEditingController(text: p?.color ?? '');
    _materialCtrl = TextEditingController(text: p?.material ?? '');
    _finishCtrl = TextEditingController(text: p?.finish ?? '');
    _expiryCtrl = TextEditingController(text: p?.expiryDate ?? '');
    _mfgDateCtrl = TextEditingController(text: p?.manufacturingDate ?? '');
    _batchCtrl = TextEditingController(text: p?.batchNumber ?? '');
    _shelfLifeCtrl = TextEditingController(
      text: p != null && p.shelfLife > 0 ? '${p.shelfLife}' : '',
    );
    _defBatchQtyCtrl = TextEditingController(
      text: p != null && p.defaultBatchQuantity > 0
          ? _fmtNum(p.defaultBatchQuantity)
          : '',
    );
    _hsCodeCtrl = TextEditingController(text: p?.hsCode ?? '');
    _freightClassCtrl = TextEditingController(text: p?.freightClass ?? '');
    _stackLimitCtrl = TextEditingController(text: p?.stackingLimit ?? '');
    _unNumberCtrl = TextEditingController(text: p?.unNumber ?? '');
    _handlingCtrl = TextEditingController(text: p?.handlingInstructions ?? '');
    _warrantyPeriodCtrl = TextEditingController(text: p?.warrantyPeriod ?? '');
    _returnDaysCtrl = TextEditingController(
      text: p != null ? '${p.returnDays}' : '7',
    );
    _notesCtrl = TextEditingController(text: p?.notes ?? '');

    _prodType = p?.productType ?? 'Finished Good';
    _itemType = (p?.itemType ??
            (AuthController.instance.isRestaurantPos
                ? 'MENU_ITEM'
                : 'READY_ITEM'))
        .toUpperCase();
    _salesUnit = p?.salesUnit ?? p?.stockUnit ?? 'Pcs';
    _showInPos = p?.showInPos ?? true;
    _allowFractionalQty = p?.allowFractionalQty ?? false;
    _currency = p?.currency ?? 'PKR';
    _taxType = p?.taxType ?? 'Exclusive';
    _stockUnit = p?.stockUnit ?? 'Pcs';
    _categoryId = p?.categoryId ?? '';
    _category = p?.categoryName ?? '';
    _subCategoryId = p?.subCategoryId ?? '';
    _subCategory = p?.subCategoryName ?? '';
    _supplierId = p?.supplierId ?? '';
    _supplier = p?.supplierName ?? '';
    _image = p?.image ?? '';
    _loadLookups();
    _rack = p?.rackLocation ?? '';
    _zone = p?.zone ?? '';
    _storageCond = p?.storageCondition ?? 'Ambient';
    _weightUnit = p?.weightUnit ?? 'KG';
    _dimensionUnit = p?.dimensionUnit ?? 'CM';
    _size = p?.size ?? '';
    _bulkUnit = p?.bulkUnit ?? 'Box';
    _countryOfOrigin = p?.countryOfOrigin ?? 'Pakistan';
    _shippingClass = p?.shippingClass ?? '';
    _warrantyUnit = p?.warrantyUnit ?? 'Months';
    _hasExpiry = p?.hasExpiry ?? false;
    _isBatch = p?.isBatchManaged ?? false;
    _isSerial = p?.isSerialManaged ?? false;
    _isExpiryManaged = p?.isExpiryManaged ?? false;
    _isBulkManaged = p?.isBulkManaged ?? false;
    _hasIndividualTracking = p?.hasIndividualTracking ?? false;
    _dangerousGoods = p?.dangerousGoods ?? false;
    _isReturnable = p?.isReturnable ?? true;
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _skuCtrl,
      _barcodeCtrl,
      _qrCtrl,
      _descCtrl,
      _tagsCtrl,
      _costCtrl,
      _sellCtrl,
      _landingCtrl,
      _taxRateCtrl,
      _curStockCtrl,
      _minStockCtrl,
      _maxStockCtrl,
      _brandCtrl,
      _modelCtrl,
      _suppSkuCtrl,
      _leadCtrl,
      _reorderCtrl,
      _palletCtrl,
      _shelfCtrl,
      _tempMinCtrl,
      _tempMaxCtrl,
      _weightCtrl,
      _lengthCtrl,
      _widthCtrl,
      _heightCtrl,
      _colorCtrl,
      _materialCtrl,
      _finishCtrl,
      _expiryCtrl,
      _mfgDateCtrl,
      _batchCtrl,
      _shelfLifeCtrl,
      _defBatchQtyCtrl,
      _hsCodeCtrl,
      _freightClassCtrl,
      _stackLimitCtrl,
      _unNumberCtrl,
      _handlingCtrl,
      _warrantyPeriodCtrl,
      _returnDaysCtrl,
      _notesCtrl,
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
    final name = _nameCtrl.text.trim();
    final sku = _skuCtrl.text.trim();
    final cost = double.tryParse(_costCtrl.text.trim()) ?? 0;
    final sell = double.tryParse(_sellCtrl.text.trim()) ?? 0;
    if (name.isEmpty) {
      setState(() => _activeTab = 0);
      _toast('Product name is required');
      return;
    }
    if (sku.isEmpty) {
      setState(() => _activeTab = 0);
      _toast('SKU is required');
      return;
    }
    if (sell <= 0) {
      setState(() => _activeTab = 1);
      _toast('Selling price must be > 0');
      return;
    }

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
    target.barcode = _barcodeCtrl.text.trim();
    target.qrCode = _qrCtrl.text.trim();
    target.image = _image;
    target.productType = _prodType;
    target.itemType = _isRestaurant ? _itemType.toUpperCase() : 'READY_ITEM';
    if (_isRestaurant) {
      if (target.itemType == 'MENU_ITEM') {
        target.salesUnit = _salesUnit;
        target.stockUnit = _salesUnit;
        target.trackInventory = false;
        target.showInPos = _showInPos;
      } else if (target.itemType == 'INGREDIENT') {
        target.salesUnit = _stockUnit;
        target.stockUnit = _stockUnit;
        target.trackInventory = true;
        target.showInPos = false;
      } else if (target.itemType == 'MODIFIER') {
        target.salesUnit = _stockUnit;
        target.stockUnit = _stockUnit;
        target.trackInventory = false;
        target.showInPos = _showInPos;
      } else {
        target.salesUnit = _stockUnit;
        target.stockUnit = _stockUnit;
        target.trackInventory = true;
        target.showInPos = _showInPos;
      }
    } else {
      target.salesUnit = _stockUnit;
      target.stockUnit = _stockUnit;
      target.trackInventory = true;
      target.showInPos = true;
    }
    target.allowFractionalQty = _allowFractionalQty;
    target.description = _descCtrl.text.trim();
    target.tags = _tagsCtrl.text.trim();
    target.costPrice = cost;
    target.sellingPrice = sell;
    target.landingCost = double.tryParse(_landingCtrl.text.trim()) ?? 0;
    target.currency = _currency;
    target.taxRate = double.tryParse(_taxRateCtrl.text.trim()) ?? 0;
    target.taxType = _taxType;
    if (_isNew) {
      target.currentStock = double.tryParse(_curStockCtrl.text.trim()) ?? 0;
    }
    target.minimumStock = double.tryParse(_minStockCtrl.text.trim()) ?? 0;
    target.maximumStock = double.tryParse(_maxStockCtrl.text.trim()) ?? 0;
    target.categoryId = _categoryId;
    target.categoryName = _category;
    target.subCategoryId = _subCategoryId;
    target.subCategoryName = _subCategory;
    target.brand = _brandCtrl.text.trim();
    target.modelNumber = _modelCtrl.text.trim();
    target.supplierId = _supplierId;
    target.supplierName = _supplier;
    target.supplierSku = _suppSkuCtrl.text.trim();
    target.leadTimeDays = int.tryParse(_leadCtrl.text.trim()) ?? 0;
    target.reorderPoint = double.tryParse(_reorderCtrl.text.trim()) ?? 0;
    target.rackLocation = _rack;
    target.zone = _zone;
    target.palletNumber = _palletCtrl.text.trim();
    target.shelfNumber = _shelfCtrl.text.trim();
    target.storageCondition = _storageCond;
    target.tempMin = _tempMinCtrl.text.trim();
    target.tempMax = _tempMaxCtrl.text.trim();
    target.weight = double.tryParse(_weightCtrl.text.trim()) ?? 0;
    target.weightUnit = _weightUnit;
    target.dimensionUnit = _dimensionUnit;
    target.length = _lengthCtrl.text.trim();
    target.width = _widthCtrl.text.trim();
    target.height = _heightCtrl.text.trim();
    target.size = _size;
    target.color = _colorCtrl.text.trim();
    target.material = _materialCtrl.text.trim();
    target.finish = _finishCtrl.text.trim();
    target.hasExpiry = _hasExpiry;
    target.isBatchManaged = _isBatch;
    target.isSerialManaged = _isSerial;
    target.isExpiryManaged = _isExpiryManaged;
    target.expiryDate = _expiryCtrl.text.trim();
    target.manufacturingDate = _mfgDateCtrl.text.trim();
    target.batchNumber = _batchCtrl.text.trim();
    target.shelfLife = int.tryParse(_shelfLifeCtrl.text.trim()) ?? 0;
    target.isBulkManaged = _isBulkManaged;
    target.hasIndividualTracking = _hasIndividualTracking;
    target.bulkUnit = _bulkUnit;
    target.defaultBatchQuantity =
        double.tryParse(_defBatchQtyCtrl.text.trim()) ?? 0;
    target.hsCode = _hsCodeCtrl.text.trim();
    target.countryOfOrigin = _countryOfOrigin;
    target.shippingClass = _shippingClass;
    target.freightClass = _freightClassCtrl.text.trim();
    target.stackingLimit = _stackLimitCtrl.text.trim();
    target.dangerousGoods = _dangerousGoods;
    target.unNumber = _unNumberCtrl.text.trim();
    target.handlingInstructions = _handlingCtrl.text.trim();
    target.warrantyPeriod = _warrantyPeriodCtrl.text.trim();
    target.warrantyUnit = _warrantyUnit;
    target.isReturnable = _isReturnable;
    target.returnDays = int.tryParse(_returnDaysCtrl.text.trim()) ?? 7;
    target.notes = _notesCtrl.text.trim();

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
        'stockQuantity': target.currentStock,
        'minStock': target.minimumStock,
        'unit': target.stockUnit,
        'stockUnit': target.stockUnit,
        'stockUnitName': target.stockUnit,
        'salesUnit': target.salesUnit,
        'salesUnitName': target.salesUnit,
        'salesConversionFactor': 1,
        'allowFractionalQty': target.allowFractionalQty,
        if (target.categoryId.isNotEmpty) 'categoryId': target.categoryId,
        if (target.subCategoryId.isNotEmpty)
          'subcategoryId': target.subCategoryId,
        'categoryName': target.categoryName,
        'subCategoryName': target.subCategoryName,
        if (target.supplierId.isNotEmpty) 'supplierId': target.supplierId,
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
              : 'Could not save product — try again',
        );
        return;
      }
      if (_isNew) _products.insert(0, target);
      _toast(_isNew ? 'Product saved' : 'Product updated');
      Navigator.of(context).pop(true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('Save failed — ${err.toString()}');
    }
  }

  Future<void> _loadLookups() async {
    try {
      final cats = await PosDataService.instance.loadCategories();
      final sups = await PosDataService.instance.loadSuppliers();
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

      final supList = <Map<String, String>>[];
      for (final s in sups) {
        final id = (s['id'] ?? s['_id'] ?? '').toString().trim();
        final name = (s['name'] ?? s['companyName'] ?? '').toString().trim();
        if (id.isEmpty || name.isEmpty) continue;
        supList.add({'id': id, 'name': name});
      }

      setState(() {
        _categories = rootCats;
        _subCategoriesByCatId
          ..clear()
          ..addAll(subsMap);
        _suppliers = supList;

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
              backgroundColor: ProdColors.brand,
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
          final list =
              _subCategoriesByCatId.putIfAbsent(_categoryId, () => []);
          if (!list
              .any((s) => s['name']!.toLowerCase() == name.toLowerCase())) {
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

  Future<void> _pickDate(
    TextEditingController ctrl, {
    bool autoCalcExpiry = false,
  }) async {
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
    setState(() {
      ctrl.text = iso;
      if (autoCalcExpiry) _autoFillExpiry();
    });
  }

  void _autoFillExpiry() {
    final mfg = DateTime.tryParse(_mfgDateCtrl.text.trim());
    final days = int.tryParse(_shelfLifeCtrl.text.trim()) ?? 0;
    if (mfg != null && days > 0) {
      final exp = mfg.add(Duration(days: days));
      _expiryCtrl.text =
          '${exp.year}-${exp.month.toString().padLeft(2, '0')}-${exp.day.toString().padLeft(2, '0')}';
    }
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
        {'id': _categoryId, 'name': _category.isEmpty ? _categoryId : _category},
    ]);
    final subsList = _uniqueById([
      ...(_categoryId.isNotEmpty
          ? (_subCategoriesByCatId[_categoryId] ?? const <Map<String, String>>[])
          : const <Map<String, String>>[]),
      if (_subCategoryId.isNotEmpty &&
          !(_subCategoriesByCatId[_categoryId] ?? const [])
              .any((s) => s['id'] == _subCategoryId))
        {
          'id': _subCategoryId,
          'name':
              _subCategory.isEmpty ? _subCategoryId : _subCategory,
        },
    ]);
    final supplierNames = <String>[];
    for (final s in _suppliers) {
      final name = s['name'] ?? '';
      if (name.isNotEmpty && !supplierNames.contains(name)) {
        supplierNames.add(name);
      }
    }
    if (_supplier.isNotEmpty && !supplierNames.contains(_supplier)) {
      supplierNames.insert(0, _supplier);
    }
    const tabLabels = [
      'Basic Info',
      'Pricing & Stock',
      'Category & Supplier',
      'Warehouse',
      'Physical',
      'Expiry & Batch',
      'Shipping',
      'Barcode',
      'Custom',
    ];

    return Scaffold(
      backgroundColor: ProdColors.bg,
      appBar: AppBar(
        backgroundColor: ProdColors.brand,
        foregroundColor: Colors.white,
        title: Text(_isNew ? 'Add Product' : 'Edit Product'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: tabLabels.length,
                separatorBuilder: (_, _) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final active = _activeTab == i;
                  return ChoiceChip(
                    label: Text(tabLabels[i]),
                    selected: active,
                    selectedColor: ProdColors.brand,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.white : ProdColors.ink,
                    ),
                    onSelected: (_) => setState(() => _activeTab = i),
                  );
                },
              ),
            ),
          ),
          const Divider(height: 1, color: ProdColors.line),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: ProdColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_activeTab == 0) ...[
                          _field('Product Name *', _nameCtrl),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(child: _field('SKU *', _skuCtrl)),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _skuCtrl.text = _genSku()),
                                  child: const Text('Auto'),
                                ),
                              ),
                            ],
                          ),
                          _codeCard(
                            title: 'Barcode',
                            subtitle:
                                'Scan an existing product barcode, or auto-generate from SKU. This number is used on sales.',
                            fieldLabel: 'Barcode number',
                            ctrl: _barcodeCtrl,
                            isQr: false,
                          ),
                          _codeCard(
                            title: 'Product QR',
                            subtitle:
                                'Scan an existing QR, or auto-generate from SKU. This number is used on sales.',
                            fieldLabel: 'QR number',
                            ctrl: _qrCtrl,
                            isQr: true,
                          ),
                          _dropdown(
                            'Product Type',
                            _prodType,
                            const ['Finished Good', 'Raw Material', 'Service'],
                            (v) => setState(
                              () => _prodType = v ?? 'Finished Good',
                            ),
                          ),
                          if (_isRestaurant) ...[
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Padding(
                                    padding: EdgeInsets.only(bottom: 6),
                                    child: Text(
                                      'Item Type (Restaurant)',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DropdownButtonFormField<String>(
                                    initialValue: _itemType,
                                    isDense: true,
                                    decoration: _boxDeco(),
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'MENU_ITEM',
                                        child: Text(
                                          'Menu Item (made to order)',
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'READY_ITEM',
                                        child: Text(
                                          'Ready Item (resale / drinks)',
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'INGREDIENT',
                                        child: Text(
                                          'Ingredient (raw material)',
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'MODIFIER',
                                        child: Text('Modifier (add-on)'),
                                      ),
                                    ],
                                    onChanged: (v) => setState(() {
                                      _itemType =
                                          (v ?? 'MENU_ITEM').toUpperCase();
                                      if (_itemType == 'INGREDIENT') {
                                        _showInPos = false;
                                      } else if (_itemType == 'MENU_ITEM') {
                                        _showInPos = true;
                                      }
                                    }),
                                  ),
                                ],
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.only(bottom: 10),
                              child: Text(
                                'Menu Item = made to order (Plate/Pcs). Ready = drinks/resale. Ingredient = hidden from POS.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: ProdColors.muted,
                                ),
                              ),
                            ),
                            Material(
                              color: Colors.transparent,
                              child: SwitchListTile.adaptive(
                                contentPadding: EdgeInsets.zero,
                                title: const Text(
                                  'Show in POS',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                value:
                                    _showInPos && _itemType != 'INGREDIENT',
                                onChanged: _itemType == 'INGREDIENT'
                                    ? null
                                    : (v) => setState(() => _showInPos = v),
                              ),
                            ),
                          ],
                          _field('Description', _descCtrl, lines: 2),
                          _field('Tags (comma separated)', _tagsCtrl),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Product Image',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(10),
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: ProdColors.bg,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: ProdColors.line),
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
                                        border: Border.all(
                                          color: ProdColors.line,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.inventory_2_outlined,
                                        color: ProdColors.muted,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          final path =
                                              await PosImageHelper.pickImageWithSheet(
                                                context,
                                                hasExisting: _image.isNotEmpty,
                                              );
                                          if (path != null && mounted) {
                                            setState(() => _image = path);
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.add_a_photo_outlined,
                                          size: 16,
                                        ),
                                        label: Text(
                                          _image.isEmpty
                                              ? 'Camera / Gallery'
                                              : 'Change Photo',
                                        ),
                                      ),
                                      if (_image.isNotEmpty)
                                        TextButton(
                                          onPressed: () =>
                                              setState(() => _image = ''),
                                          child: const Text(
                                            'Remove',
                                            style: TextStyle(
                                              color: ProdColors.red,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ] else if (_activeTab == 1) ...[
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Cost Price *',
                                  _costCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Selling Price *',
                                  _sellCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Landing Cost',
                                  _landingCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dropdown(
                                  'Currency *',
                                  _currency,
                                  const ['PKR', 'USD', 'EUR', 'GBP'],
                                  (v) => setState(() => _currency = v ?? 'PKR'),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Tax Rate (%)',
                                  _taxRateCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dropdown(
                                  'Tax Type',
                                  _taxType,
                                  const ['Exclusive', 'Inclusive'],
                                  (v) => setState(
                                    () => _taxType = v ?? 'Exclusive',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_isMenuItem) ...[
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFBBF7D0),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Sold by *',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Customer is charged per this unit. Example: Burger → Pcs, Biryani → Plate.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: ProdColors.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _dropdown(
                                    'Sold by',
                                    _restaurantSoldByUnits.contains(_salesUnit)
                                        ? _salesUnit
                                        : 'Pcs',
                                    _restaurantSoldByUnits,
                                    (v) => setState(() {
                                      _salesUnit = v ?? 'Pcs';
                                      _stockUnit = _salesUnit;
                                      final u = _salesUnit
                                          .trim()
                                          .toUpperCase()
                                          .replaceAll(RegExp(r'[^A-Z0-9]'), '');
                                      final weightLike = RegExp(
                                            r'^(KG|KGS|G|GS|GRAM|GRAMS|KILOGRAM|KILOGRAMS|LTR|L|LITRE|LITER|LITRES|LITERS|ML)$',
                                          ).hasMatch(u) ||
                                          u.contains('KILO') ||
                                          u.contains('GRAM') ||
                                          u.contains('LITR') ||
                                          u.contains('MILLI') ||
                                          u.contains('KARHAI') ||
                                          u.contains('KARAHI');
                                      if (weightLike) {
                                        _allowFractionalQty = true;
                                      }
                                    }),
                                  ),
                                  Material(
                                    color: Colors.transparent,
                                    child: SwitchListTile.adaptive(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text(
                                        'Allow decimal qty (e.g. 1.5 Kg)',
                                        style: TextStyle(fontSize: 13),
                                      ),
                                      value: _allowFractionalQty,
                                      onChanged: (v) => setState(
                                        () => _allowFractionalQty = v,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else
                            Row(
                              children: [
                                Expanded(
                                  child: _dropdown(
                                    'Stock Unit',
                                    _isRestaurant
                                        ? (_restaurantSoldByUnits
                                                .contains(_stockUnit)
                                            ? _stockUnit
                                            : 'Pcs')
                                        : _stockUnit,
                                    _isRestaurant
                                        ? _restaurantSoldByUnits
                                        : const [
                                            'Pcs',
                                            'KG',
                                            'Meter',
                                            'Box',
                                          ],
                                    (v) => setState(
                                      () => _stockUnit = v ?? 'Pcs',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _field(
                                    'Current Stock',
                                    _curStockCtrl,
                                    readOnly: !_isNew,
                                    keyboard:
                                        const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (_isMenuItem)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Menu items do not track finished stock — recipe ingredients are used at kitchen send.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: ProdColors.muted,
                                ),
                              ),
                            ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Minimum Stock',
                                  _minStockCtrl,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Maximum Stock',
                                  _maxStockCtrl,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                        ] else if (_activeTab == 2) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: _idDropdown(
                                  'Category *',
                                  valueId: categories.any(
                                          (c) => c['id'] == _categoryId)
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
                                padding: const EdgeInsets.only(bottom: 12),
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: OutlinedButton(
                                    onPressed: _addingCategory
                                        ? null
                                        : () =>
                                            _quickAddCategory(isSub: false),
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: _addingCategory
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.add_rounded),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: _idDropdown(
                                  'Sub-Category',
                                  valueId: subsList.any(
                                          (s) => s['id'] == _subCategoryId)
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
                                padding: const EdgeInsets.only(bottom: 12),
                                child: SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: OutlinedButton(
                                    onPressed: _categoryId.isEmpty ||
                                            _addingCategory
                                        ? null
                                        : () =>
                                            _quickAddCategory(isSub: true),
                                    style: OutlinedButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                    ),
                                    child: _addingCategory
                                        ? const SizedBox(
                                            width: 18,
                                            height: 18,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(Icons.add_rounded),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(child: _field('Brand', _brandCtrl)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field('Model Number', _modelCtrl),
                              ),
                            ],
                          ),
                          _dropdown(
                            'Supplier *',
                            supplierNames.contains(_supplier)
                                ? _supplier
                                : null,
                            supplierNames,
                            (v) => setState(() {
                              _supplier = v ?? '';
                              final match = _suppliers.where(
                                (s) => s['name'] == _supplier,
                              );
                              _supplierId = match.isNotEmpty
                                  ? match.first['id']!
                                  : '';
                            }),
                            hint: 'Select supplier...',
                          ),
                          _field('Supplier SKU', _suppSkuCtrl),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Lead Time (Days)',
                                  _leadCtrl,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Reorder Point',
                                  _reorderCtrl,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                        ] else if (_activeTab == 3) ...[
                          // Warehouse Tab
                          Row(
                            children: [
                              Expanded(
                                child: _dropdown(
                                  'Rack Location',
                                  _rack.isEmpty ? null : _rack,
                                  const ['A1', 'A2', 'B1', 'B2'],
                                  (v) => setState(() => _rack = v ?? ''),
                                  hint: 'Select rack...',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dropdown(
                                  'Zone',
                                  _zone.isEmpty ? null : _zone,
                                  const ['Zone A', 'Zone B', 'Zone C'],
                                  (v) => setState(() => _zone = v ?? ''),
                                  hint: 'Select zone...',
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field('Pallet Number', _palletCtrl),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field('Shelf Number', _shelfCtrl),
                              ),
                            ],
                          ),
                          _dropdown(
                            'Storage Condition',
                            _storageCond,
                            const ['Ambient', 'Cold', 'Frozen'],
                            (v) =>
                                setState(() => _storageCond = v ?? 'Ambient'),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Temp Min (°C)',
                                  _tempMinCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Temp Max (°C)',
                                  _tempMaxCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                        signed: true,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ] else if (_activeTab == 4) ...[
                          // Physical Tab
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Weight',
                                  _weightCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dropdown(
                                  'Weight Unit',
                                  _weightUnit,
                                  const ['KG', 'LB', 'Gram'],
                                  (v) =>
                                      setState(() => _weightUnit = v ?? 'KG'),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _dropdown(
                                  'Dimension Unit',
                                  _dimensionUnit,
                                  const ['CM', 'MM', 'Inch', 'Meter'],
                                  (v) => setState(
                                    () => _dimensionUnit = v ?? 'CM',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Length',
                                  _lengthCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Width',
                                  _widthCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Height',
                                  _heightCtrl,
                                  keyboard:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _dropdown(
                                  'Size',
                                  _size.isEmpty ? null : _size,
                                  const ['S', 'M', 'L', 'XL'],
                                  (v) => setState(() => _size = v ?? ''),
                                  hint: 'Select size...',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: _field('Color', _colorCtrl)),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field('Material', _materialCtrl),
                              ),
                              const SizedBox(width: 10),
                              Expanded(child: _field('Finish', _finishCtrl)),
                            ],
                          ),
                        ] else if (_activeTab == 5) ...[
                          // Expiry & Batch Tab
                          _groupBox('Tracking Flags', [
                            Wrap(
                              spacing: 8,
                              children: [
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Has Expiry',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _hasExpiry,
                                    onChanged: (v) =>
                                        setState(() => _hasExpiry = v ?? false),
                                  ),
                                ),
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Batch Managed',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _isBatch,
                                    onChanged: (v) =>
                                        setState(() => _isBatch = v ?? false),
                                  ),
                                ),
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Serial Managed',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _isSerial,
                                    onChanged: (v) =>
                                        setState(() => _isSerial = v ?? false),
                                  ),
                                ),
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Expiry Managed',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _isExpiryManaged,
                                    onChanged: (v) => setState(
                                      () => _isExpiryManaged = v ?? false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ]),
                          Row(
                            children: [
                              Expanded(
                                child: _dateField(
                                  'Expiry Date',
                                  _expiryCtrl,
                                  () => _pickDate(_expiryCtrl),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dateField(
                                  'Manufacturing Date',
                                  _mfgDateCtrl,
                                  () => _pickDate(
                                    _mfgDateCtrl,
                                    autoCalcExpiry: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field('Batch Number', _batchCtrl),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Shelf Life (Days)',
                                  _shelfLifeCtrl,
                                  keyboard: TextInputType.number,
                                  onChanged: (_) => setState(_autoFillExpiry),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          _groupBox('Bulk Management (Cotton/Fabric)', [
                            Wrap(
                              spacing: 8,
                              children: [
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Bulk Managed',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _isBulkManaged,
                                    onChanged: (v) => setState(
                                      () => _isBulkManaged = v ?? false,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: _wide ? 240 : double.infinity,
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Individual Tracking',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _hasIndividualTracking,
                                    onChanged: (v) => setState(
                                      () => _hasIndividualTracking = v ?? false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: _dropdown(
                                    'Bulk Unit',
                                    _bulkUnit,
                                    const ['Bale', 'Box', 'Roll', 'Pallet'],
                                    (v) =>
                                        setState(() => _bulkUnit = v ?? 'Box'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _field(
                                    'Default Batch Quantity',
                                    _defBatchQtyCtrl,
                                    keyboard: TextInputType.number,
                                  ),
                                ),
                              ],
                            ),
                          ]),
                        ] else if (_activeTab == 6) ...[
                          // Shipping Tab
                          Row(
                            children: [
                              Expanded(child: _field('HS Code', _hsCodeCtrl)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _dropdown(
                                  'Country of Origin',
                                  _countryOfOrigin,
                                  const [
                                    'Pakistan',
                                    'China',
                                    'USA',
                                    'Turkey',
                                    'India',
                                  ],
                                  (v) => setState(
                                    () => _countryOfOrigin = v ?? 'Pakistan',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _dropdown(
                                  'Shipping Class',
                                  _shippingClass.isEmpty
                                      ? null
                                      : _shippingClass,
                                  const [
                                    'Standard',
                                    'Fragile',
                                    'Heavy',
                                    'Express',
                                  ],
                                  (v) =>
                                      setState(() => _shippingClass = v ?? ''),
                                  hint: 'Select class...',
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  'Freight Class',
                                  _freightClassCtrl,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  'Stacking Limit',
                                  _stackLimitCtrl,
                                  keyboard: TextInputType.number,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field('UN Number', _unNumberCtrl),
                              ),
                            ],
                          ),
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Dangerous Goods',
                              style: TextStyle(fontSize: 13.5),
                            ),
                            value: _dangerousGoods,
                            onChanged: (v) =>
                                setState(() => _dangerousGoods = v ?? false),
                          ),
                          _field('Handling Instructions', _handlingCtrl),
                        ] else if (_activeTab == 7) ...[
                          // Barcode & QR Tab
                          _barcodeTab(),
                        ] else ...[
                          // Custom Tab
                          _groupBox('Warranty & Return', [
                            Row(
                              children: [
                                Expanded(
                                  child: _field(
                                    'Warranty Period',
                                    _warrantyPeriodCtrl,
                                    keyboard: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _dropdown(
                                    'Warranty Unit',
                                    _warrantyUnit,
                                    const ['Days', 'Months', 'Years'],
                                    (v) => setState(
                                      () => _warrantyUnit = v ?? 'Months',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                Expanded(
                                  child: CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: const Text(
                                      'Is Returnable',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    value: _isReturnable,
                                    onChanged: (v) => setState(
                                      () => _isReturnable = v ?? true,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: _field(
                                    'Return Days',
                                    _returnDaysCtrl,
                                    keyboard: TextInputType.number,
                                  ),
                                ),
                              ],
                            ),
                          ]),
                          _groupBox('Additional Notes', [
                            _field('Notes', _notesCtrl, lines: 3),
                          ]),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: ProdColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _saving ? null : () => Navigator.of(context).pop(false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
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
                  onPressed: _saving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ProdColors.brand,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: ProdColors.line,
                    minimumSize: const Size.fromHeight(48),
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
                          _isNew ? 'Save Product' : 'Update Product',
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

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType? keyboard,
    int lines = 1,
    bool readOnly = false,
    ValueChanged<String>? onChanged,
  }) {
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
          TextField(
            controller: ctrl,
            keyboardType: keyboard,
            maxLines: lines,
            readOnly: readOnly,
            onChanged: onChanged,
            decoration: _boxDeco(),
          ),
        ],
      ),
    );
  }

  Widget _dateField(
    String label,
    TextEditingController ctrl,
    VoidCallback onPick,
  ) {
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

  Widget _groupBox(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProdColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ProdColors.line),
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: ProdColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _codeCard({
    required String title,
    required String subtitle,
    required String fieldLabel,
    required TextEditingController ctrl,
    required bool isQr,
  }) {
    final val = ctrl.text.trim();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProdColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ProdColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: ProdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final scanned = await BarcodeScannerPage.scan(
                    context,
                    title: isQr ? 'Scan Product QR' : 'Scan Product Barcode',
                    subtitle: isQr
                        ? 'Point camera at the product QR code'
                        : 'Point camera at the product barcode',
                  );
                  if (scanned == null || scanned.isEmpty || !mounted) return;
                  setState(() => ctrl.text = scanned);
                },
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 16),
                label: const Text('Scan'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ProdColors.brand,
                  side: const BorderSide(color: ProdColors.brand),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 34),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              OutlinedButton.icon(
                onPressed: () {
                  if (_skuCtrl.text.trim().isEmpty) {
                    _skuCtrl.text = _genSku();
                  }
                  setState(() {
                    ctrl.text = '${isQr ? 'QR' : 'BC'}-${_skuCtrl.text.trim()}';
                  });
                },
                icon: const Icon(Icons.autorenew_rounded, size: 16),
                label: const Text('Auto'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: ProdColors.brand,
                  side: const BorderSide(color: ProdColors.brand),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  minimumSize: const Size(0, 34),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: ctrl,
            onChanged: (_) => setState(() {}),
            decoration: _boxDeco().copyWith(
              labelText: fieldLabel,
              hintText: isQr
                  ? 'Scan or auto-generate a QR number'
                  : 'Scan or auto-generate a barcode',
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: ProdColors.line),
            ),
            child: Column(
              children: [
                if (val.isNotEmpty) ...[
                  Text(
                    val,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Ready for POS / sales scanning',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: ProdColors.green,
                    ),
                  ),
                ] else
                  Text(
                    isQr
                        ? 'Scan a QR or auto-generate from SKU'
                        : 'Scan a barcode or auto-generate from SKU',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: ProdColors.muted,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _barcodeTab() {
    final bc = _barcodeCtrl.text.trim().isNotEmpty
        ? _barcodeCtrl.text.trim()
        : _skuCtrl.text.trim();
    final qr = _qrCtrl.text.trim();
    final sku = _skuCtrl.text.trim();

    final barcodePanel = _codePanel(
      heading: 'BARCODE',
      code: bc,
      formatLabel: 'CODE128',
      emptyLabel: 'No barcode assigned',
      codeRowLabel: 'Barcode No.',
      sku: sku,
      onAuto: () {
        if (_skuCtrl.text.trim().isEmpty) _skuCtrl.text = _genSku();
        setState(() => _barcodeCtrl.text = 'BC-${_skuCtrl.text.trim()}');
      },
      onPrint: () => _toast(
        bc.isEmpty ? 'No barcode to print' : 'Barcode $bc sent to printer',
      ),
    );

    final qrPanel = _codePanel(
      heading: 'QR CODE',
      code: qr,
      formatLabel: 'QR Code',
      emptyLabel: 'No QR code assigned',
      codeRowLabel: 'QR Code',
      sku: sku,
      onAuto: () {
        if (_skuCtrl.text.trim().isEmpty) _skuCtrl.text = _genSku();
        setState(() => _qrCtrl.text = 'QR-${_skuCtrl.text.trim()}');
      },
      onPrint: () =>
          _toast(qr.isEmpty ? 'No QR code to print' : 'QR $qr sent to printer'),
    );

    if (_wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: barcodePanel),
          const SizedBox(width: 16),
          Expanded(child: qrPanel),
        ],
      );
    }
    return Column(
      children: [barcodePanel, const SizedBox(height: 16), qrPanel],
    );
  }

  Widget _codePanel({
    required String heading,
    required String code,
    required String formatLabel,
    required String emptyLabel,
    required String codeRowLabel,
    required String sku,
    required VoidCallback onAuto,
    required VoidCallback onPrint,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ProdColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ProdColors.line),
      ),
      child: Column(
        children: [
          Text(
            heading,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: ProdColors.muted,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 110),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ProdColors.line),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (code.isNotEmpty) ...[
                  Text(
                    code,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.5,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    formatLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: ProdColors.muted,
                    ),
                  ),
                ] else
                  Text(
                    emptyLabel,
                    style: const TextStyle(
                      fontSize: 13,
                      color: ProdColors.muted,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _kvRow(codeRowLabel, code.isEmpty ? '—' : code, mono: true),
          _kvRow('Format', formatLabel),
          _kvRow('SKU', sku.isEmpty ? '—' : sku, mono: true),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: onAuto,
                icon: const Icon(Icons.autorenew_rounded, size: 16),
                label: const Text('Auto generate'),
              ),
              OutlinedButton.icon(
                onPressed: onPrint,
                icon: const Icon(Icons.print_outlined, size: 16),
                label: const Text('Print'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kvRow(String k, String v, {bool mono = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            k,
            style: const TextStyle(fontSize: 12.5, color: ProdColors.muted),
          ),
          Text(
            v,
            style: TextStyle(
              fontSize: 12.5,
              fontFamily: mono ? 'monospace' : null,
              fontWeight: FontWeight.w600,
              color: ProdColors.ink,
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
  }) {
    final unique = <String>[];
    for (final item in items) {
      final v = item.trim();
      if (v.isEmpty || unique.contains(v)) continue;
      unique.add(v);
    }
    final safeValue =
        (value != null && unique.contains(value)) ? value : null;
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
                  child: Text(item, overflow: TextOverflow.ellipsis),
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
      fillColor: ProdColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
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
