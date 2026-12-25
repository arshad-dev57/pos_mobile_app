import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop Stock In + Flutter POS shell ────────────
class StockColors {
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

String _when(DateTime d) {
  const m = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '${m[d.month - 1]} ${d.day}, $hh:$mm $ap';
}

// ── Models ────────────────────────────────────────────────────────────
class StockProduct {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String unit;
  double currentStock;
  double lastCost;
  final bool isBatchManaged;
  final bool hasExpiry;

  StockProduct({
    required this.id,
    required this.name,
    required this.sku,
    this.barcode = '',
    this.unit = 'Pcs',
    required this.currentStock,
    required this.lastCost,
    this.isBatchManaged = false,
    this.hasExpiry = false,
  });
}

class StockMovement {
  final DateTime date;
  final String productName;
  final String sku;
  final String reasonLabel;
  final String format; // Bulk | Box
  final double qtyAdded;
  final double stockAfter;
  final double unitCost;
  final double totalCost;
  final String supplier;
  final String reference;

  const StockMovement({
    required this.date,
    required this.productName,
    required this.sku,
    required this.reasonLabel,
    required this.format,
    required this.qtyAdded,
    required this.stockAfter,
    required this.unitCost,
    required this.totalCost,
    this.supplier = '',
    this.reference = '',
  });
}

const _stockReasons = <String, String>{
  'opening_stock': 'Opening Stock',
  'supplier_credit': 'Purchase from Supplier (Pay Later)',
  'physical_adjustment_in': 'Stock Adjustment / Add',
  'owner_contribution': 'Owner Contribution',
  'free_sample': 'Free / Sample / Gift',
};

final _stockProducts = <StockProduct>[];

final _movements = <StockMovement>[];

// ── Stock Screen ──────────────────────────────────────────────────────
class StockScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const StockScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  StockProduct? _selectedProduct;
  String _format = 'bulk'; // bulk | box
  String _reason = 'physical_adjustment_in';
  String _supplier = '';
  String _supplierId = '';
  List<Map<String, String>> _suppliers = [];
  String _mobileTab = 'in'; // in | history

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);

  final _qtyCtrl = TextEditingController();
  final _boxCountCtrl = TextEditingController();
  final _pcsPerBoxCtrl = TextEditingController();
  final _costCtrl = TextEditingController();
  final _batchCtrl = TextEditingController();
  final _expiryCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadStockProducts();
  }

  StockProduct _mapStockProduct(Map<String, dynamic> p) => StockProduct(
    id: (p['id'] ?? p['_id'] ?? '').toString(),
    name: (p['name'] ?? 'Product').toString(),
    sku: (p['sku'] ?? '').toString(),
    barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
    unit: (p['unit'] ?? p['stockUnit'] ?? p['stockUnitName'] ?? 'Pcs')
        .toString(),
    currentStock:
        double.tryParse(
          '${p['availableStock'] ?? p['currentStock'] ?? p['stockQuantity'] ?? p['quantity'] ?? 0}',
        ) ??
        0,
    lastCost:
        double.tryParse(
          '${p['costPrice'] ?? p['cost'] ?? p['cost_price'] ?? 0}',
        ) ??
        0,
    isBatchManaged: p['isBatchManaged'] == true,
    hasExpiry: p['hasExpiry'] == true,
  );

  Future<void> _loadStockProducts() async {
    final rows = await PosDataService.instance.loadProducts(limit: 200);
    final movRows = await PosDataService.instance.loadStockMovements();
    final sups = await PosDataService.instance.loadSuppliers();
    if (!mounted) return;
    setState(() {
      _suppliers = sups
          .map(
            (s) => {
              'id': (s['id'] ?? s['_id'] ?? '').toString().trim(),
              'name': (s['name'] ?? s['companyName'] ?? '').toString().trim(),
            },
          )
          .where((s) => s['id']!.isNotEmpty && s['name']!.isNotEmpty)
          .toList();
      if (rows.isNotEmpty) {
        _stockProducts
          ..clear()
          ..addAll(rows.map(_mapStockProduct));
      }
      if (movRows.isNotEmpty) {
        _movements
          ..clear()
          ..addAll(
            movRows.map(
              (m) => StockMovement(
                date:
                    DateTime.tryParse((m['createdAt'] ?? '').toString()) ??
                    DateTime.now(),
                productName: (m['productName'] ?? 'Product').toString(),
                sku: (m['sku'] ?? '').toString(),
                reasonLabel: (m['reasonLabel'] ?? 'Stock In').toString(),
                format: (m['format'] ?? 'Bulk').toString(),
                qtyAdded: double.tryParse('${m['quantity'] ?? 0}') ?? 0,
                stockAfter: double.tryParse('${m['stockAfter'] ?? 0}') ?? 0,
                unitCost: double.tryParse('${m['unitCost'] ?? 0}') ?? 0,
                totalCost: double.tryParse('${m['totalCost'] ?? 0}') ?? 0,
                supplier: (m['supplier'] ?? '').toString(),
                reference: (m['reference'] ?? '').toString(),
              ),
            ),
          );
      }
    });
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _boxCountCtrl.dispose();
    _pcsPerBoxCtrl.dispose();
    _costCtrl.dispose();
    _batchCtrl.dispose();
    _expiryCtrl.dispose();
    _refCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _computedQty {
    if (_format == 'bulk') {
      return double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    }
    final boxes = double.tryParse(_boxCountCtrl.text.trim()) ?? 0;
    final pcs = double.tryParse(_pcsPerBoxCtrl.text.trim()) ?? 0;
    return boxes * pcs;
  }

  double get _unitCost => double.tryParse(_costCtrl.text.trim()) ?? 0;
  double get _totalCost => _computedQty * _unitCost;

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? StockColors.red : null,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1800),
      ),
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

  Future<void> _chooseView() async {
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
                'View',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              ListTile(
                selected: _mobileTab == 'in',
                selectedColor: _blue,
                leading: Icon(
                  _mobileTab == 'in'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('Stock In'),
                onTap: () => Navigator.pop(ctx, 'in'),
              ),
              ListTile(
                selected: _mobileTab == 'history',
                selectedColor: _blue,
                leading: Icon(
                  _mobileTab == 'history'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('Movements'),
                trailing: Text('${_movements.length}'),
                onTap: () => Navigator.pop(ctx, 'history'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _mobileTab) return;
    setState(() => _mobileTab = choice);
  }

  @override
  Widget build(BuildContext context) {
    Widget total(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _hint, fontSize: 12)),
        Text(
          value,
          style: const TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
    final showSave =
        (_wide || _mobileTab == 'in') &&
        MediaQuery.viewInsetsOf(context).bottom == 0;
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: BackButton(onPressed: widget.onBack),
        title: const Text(
          'Inventory',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            tooltip: 'Select product',
            icon: const Icon(Icons.search, color: _hint),
            onPressed: _openProductPicker,
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: showSave
          ? FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: _submitStockIn,
              icon: const Icon(Icons.add),
              label: const Text(
                'Save Stock In',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            )
          : null,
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
                      total('Products', '${_stockProducts.length}'),
                      total('Movements', '${_movements.length}'),
                      if (!_wide)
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
                          onPressed: _chooseView,
                          icon: const Icon(Icons.tune, size: 16),
                          label: Text(
                            _mobileTab == 'in' ? 'Stock In' : 'Movements',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: _wide ? _wideBody() : _mobileBody()),
          ],
        ),
      ),
    );
  }

  Widget _wideBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 400,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
            child: _stockFormCard(),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 2, 9, 12),
            child: _historyCard(),
          ),
        ),
      ],
    );
  }

  Widget _mobileBody() {
    return _mobileTab == 'in'
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
            child: _stockFormCard(),
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(9, 2, 9, 12),
            child: _historyCard(),
          );
  }

  Widget _stockFormCard() {
    final prod = _selectedProduct;
    return _panel(
      Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Inventory Stock In',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: StockColors.brand,
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Add inventory and cost value to your products.',
              style: TextStyle(fontSize: 12, color: StockColors.muted),
            ),
            const SizedBox(height: 14),
            const Text(
              'Select Product *',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: _openProductPicker,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: StockColors.bg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: StockColors.line),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        prod == null ? 'Choose product…' : prod.name,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: prod == null
                              ? FontWeight.w500
                              : FontWeight.w700,
                          color: prod == null
                              ? StockColors.muted
                              : StockColors.ink,
                        ),
                      ),
                    ),
                    const Text(
                      'Search · Browse',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: StockColors.brand,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (prod != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StockColors.brand.withValues(alpha: 0.06),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: StockColors.brand.withValues(alpha: 0.2),
                  ),
                ),
                child: Text(
                  'SKU: ${prod.sku} · Current Stock: ${_fmtNum(prod.currentStock)} ${prod.unit}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: StockColors.brand,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _dropdown('Stock Format', _format, const [
              DropdownMenuItem(
                value: 'bulk',
                child: Text('Bulk / Loose Quantity'),
              ),
              DropdownMenuItem(value: 'box', child: Text('Boxed Quantity')),
            ], (v) => setState(() => _format = v ?? 'bulk')),
            if (_format == 'bulk')
              _field(
                'Quantity *${prod != null ? ' (${prod.unit})' : ''}',
                _qtyCtrl,
                hint: 'e.g. 12',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
              )
            else ...[
              Row(
                children: [
                  Expanded(
                    child: _field(
                      'Box Count *',
                      _boxCountCtrl,
                      hint: 'e.g. 10',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _field(
                      'Pcs per Box *',
                      _pcsPerBoxCtrl,
                      hint: 'e.g. 24',
                      keyboard: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'Total Pieces: ${_fmtNum(_computedQty)}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: StockColors.brand,
                  ),
                ),
              ),
            ],
            if (prod != null && prod.isBatchManaged)
              _field('Batch Number', _batchCtrl, hint: 'BATCH-001'),
            if (prod != null && prod.hasExpiry)
              _field(
                'Expiry Date (YYYY-MM-DD)',
                _expiryCtrl,
                hint: '2027-06-30',
              ),
            _field(
              'Unit Cost *',
              _costCtrl,
              hint: '0.00',
              keyboard: const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() {}),
            ),
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: StockColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: StockColors.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Value / Cost:',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: StockColors.muted,
                    ),
                  ),
                  Text(
                    _pkr(_totalCost),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: StockColors.brand,
                    ),
                  ),
                ],
              ),
            ),
            _dropdown(
              'Stock Source / Reason',
              _reason,
              [
                for (final e in _stockReasons.entries)
                  DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              (v) => setState(() => _reason = v ?? 'physical_adjustment_in'),
            ),
            _dropdown(
              _reason == 'supplier_credit' ? 'Supplier *' : 'Supplier',
              _suppliers.any((s) => s['name'] == _supplier) ? _supplier : null,
              [
                for (final s in _suppliers)
                  DropdownMenuItem(value: s['name']!, child: Text(s['name']!)),
              ],
              (v) => setState(() {
                _supplier = v ?? '';
                final match = _suppliers.where((s) => s['name'] == _supplier);
                _supplierId = match.isNotEmpty ? match.first['id']! : '';
              }),
              hint: 'Select supplier...',
            ),
            _field('Reference / Invoice #', _refCtrl, hint: 'e.g. INV-1002'),
            _field('Notes', _notesCtrl, hint: 'Optional details...', lines: 2),
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: _submitStockIn,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xffed1539),
                  foregroundColor: Colors.white,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Save Stock In',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitStockIn() async {
    final prod = _selectedProduct;
    if (prod == null) {
      _toast('Please select a product.', isError: true);
      return;
    }
    final qty = _computedQty;
    if (qty <= 0) {
      _toast('Quantity must be greater than 0.', isError: true);
      return;
    }
    final cost = _unitCost;
    if (cost < 0) {
      _toast('Unit cost cannot be negative.', isError: true);
      return;
    }
    if (_reason == 'supplier_credit' && _supplier.isEmpty) {
      _toast('Supplier is required for Pay Later purchases.', isError: true);
      return;
    }

    final formatLabel = _format == 'bulk'
        ? 'Bulk'
        : 'Box (${_boxCountCtrl.text.trim()} × ${_pcsPerBoxCtrl.text.trim()})';

    final refText = _refCtrl.text.trim();
    final notesText = _notesCtrl.text.trim();
    final batchText = _batchCtrl.text.trim();
    final expiryText = _expiryCtrl.text.trim();
    final reasonLabel = _stockReasons[_reason] ?? 'Stock In';
    final stockAfter = prod.currentStock + qty;

    final res = await PosDataService.instance.submitStockIn({
      'productId': prod.id,
      'productName': prod.name,
      'sku': prod.sku,
      'stockType': _format,
      'quantity': qty,
      if (_format == 'box') ...{
        'boxCount': double.tryParse(_boxCountCtrl.text.trim()) ?? 0,
        'piecesPerBox': double.tryParse(_pcsPerBoxCtrl.text.trim()) ?? 0,
      },
      'unitCost': cost,
      'totalCost': qty * cost,
      'stockAfter': stockAfter,
      'stockSourceReason': _reason,
      'reason': _reason,
      'reasonLabel': reasonLabel,
      'format': formatLabel,
      if (_supplierId.isNotEmpty) 'supplierId': _supplierId,
      if (_supplier.isNotEmpty) 'supplierName': _supplier,
      'supplier': _supplier,
      'reference': refText,
      'notes': notesText,
      if (batchText.isNotEmpty) 'batchNumber': batchText,
      if (expiryText.isNotEmpty) 'expiryDate': expiryText,
    });
    if (!mounted) return;
    if (!res.success) {
      _toast(
        res.message.isNotEmpty ? res.message : 'Stock in failed',
        isError: true,
      );
      return;
    }

    setState(() {
      prod.currentStock = stockAfter;
      if (cost > 0) prod.lastCost = cost;
      _movements.insert(
        0,
        StockMovement(
          date: DateTime.now(),
          productName: prod.name,
          sku: prod.sku,
          reasonLabel: reasonLabel,
          format: formatLabel,
          qtyAdded: qty,
          stockAfter: prod.currentStock,
          unitCost: cost,
          totalCost: qty * cost,
          supplier: _supplier,
          reference: refText,
        ),
      );
      _qtyCtrl.clear();
      _boxCountCtrl.clear();
      _pcsPerBoxCtrl.clear();
      _refCtrl.clear();
      _notesCtrl.clear();
      _batchCtrl.clear();
      _expiryCtrl.clear();
    });
    _toast('Stock saved locally. Push to Cloud to sync.');
  }

  Future<void> _openProductPicker() async {
    final searchCtrl = TextEditingController();
    var sheetRows = List<StockProduct>.from(_stockProducts);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final rows = sheetRows;

          return FractionallySizedBox(
            heightFactor: 0.78,
            child: Material(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Select Product',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      controller: searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search by name, SKU, or barcode...',
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        filled: true,
                        fillColor: StockColors.bg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: StockColors.line),
                        ),
                      ),
                      onChanged: (v) async {
                        final res = await PosDataService.instance.loadProducts(
                          query: v.trim(),
                          limit: 100,
                        );
                        if (!ctx.mounted) return;
                        setSheet(() {
                          sheetRows = res.map(_mapStockProduct).toList();
                        });
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, color: StockColors.line),
                      itemBuilder: (_, i) {
                        final p = rows[i];
                        return ListTile(
                          title: Text(
                            p.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Text(
                            'SKU: ${p.sku} · Stock: ${_fmtNum(p.currentStock)} ${p.unit}',
                          ),
                          trailing: Text(
                            _pkr(p.lastCost),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: StockColors.brand,
                            ),
                          ),
                          onTap: () {
                            setState(() {
                              _selectedProduct = p;
                              _costCtrl.text = _fmtNum(p.lastCost);
                              if (p.currentStock > 0 &&
                                  _reason == 'opening_stock') {
                                _reason = 'physical_adjustment_in';
                              }
                            });
                            Navigator.pop(ctx);
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _historyCard() {
    if (_movements.isEmpty) {
      return const Center(
        child: Text(
          'No stock movements recorded yet.',
          style: TextStyle(color: StockColors.muted),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      itemCount: _movements.length,
      separatorBuilder: (_, _) => const SizedBox(height: 11),
      itemBuilder: (_, i) => _movementTile(_movements[i]),
    );
  }

  Widget _movementTile(StockMovement m) {
    const detail = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      Padding(
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xffedf6ff),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.inventory_2_outlined,
                    color: _blue,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        m.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _pkr(m.totalCost),
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffd2f3ea),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    child: Text(
                      '+${_fmtNum(m.qtyAdded)}',
                      style: const TextStyle(
                        color: Color(0xff008c69),
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                [
                  _when(m.date),
                  m.reasonLabel,
                  'After ${_fmtNum(m.stockAfter)}',
                  if (m.supplier.isNotEmpty) m.supplier,
                  if (m.reference.isNotEmpty) m.reference,
                ].join(' · '),
                style: detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtNum(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Widget _field(
    String label,
    TextEditingController ctrl, {
    String? hint,
    TextInputType? keyboard,
    int lines = 1,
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
            onChanged: onChanged,
            decoration: _boxDeco(hint: hint),
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
    String label,
    String? value,
    List<DropdownMenuItem<String>> items,
    ValueChanged<String?> onChanged, {
    String? hint,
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
          DropdownButtonFormField<String>(
            initialValue: value,
            isDense: true,
            isExpanded: true,
            hint: hint == null ? null : Text(hint),
            decoration: _boxDeco(),
            items: items,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: StockColors.muted),
      filled: true,
      fillColor: StockColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StockColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StockColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: StockColors.brand),
      ),
    );
  }
}
