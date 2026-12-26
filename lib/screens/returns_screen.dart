import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RetColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const red = Color(0xFFEF4444);
  static const amber = Color(0xFFB45309);
  static const green = Color(0xFF22C55E);
}

String _pkr(double v) => 'PKR ${v.toStringAsFixed(2)}';

// ── Dummy sales / history (UI only — wire API later) ──────────────────
class _SaleItem {
  final String productId;
  final String name;
  final String sku;
  final double soldQty;
  final double alreadyReturned;
  final double unitPrice;
  final String unitName;

  const _SaleItem({
    required this.productId,
    required this.name,
    required this.sku,
    required this.soldQty,
    this.alreadyReturned = 0,
    required this.unitPrice,
    this.unitName = 'Pcs',
  });

  double get remaining => (soldQty - alreadyReturned).clamp(0, double.infinity);
}

class _SaleRecord {
  final String id;
  final String invoice;
  final String customerName;
  final String? customerId;
  final DateTime date;
  final String paymentMethod;
  final List<_SaleItem> items;
  final double loyaltyEarned;

  const _SaleRecord({
    required this.id,
    required this.invoice,
    required this.customerName,
    this.customerId,
    required this.date,
    required this.paymentMethod,
    required this.items,
    this.loyaltyEarned = 0,
  });

  double get saleTotal =>
      items.fold(0.0, (s, i) => s + i.soldQty * i.unitPrice);
}

class _ReturnHistory {
  final String id;
  final String originalInvoice;
  final DateTime date;
  final String itemsLabel;
  final double amount;
  final String method;

  const _ReturnHistory({
    required this.id,
    required this.originalInvoice,
    required this.date,
    required this.itemsLabel,
    required this.amount,
    required this.method,
  });
}

final _demoSales = <_SaleRecord>[];

// ── Screen ────────────────────────────────────────────────────────────
class ReturnsScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const ReturnsScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _searchCtrl = TextEditingController();
  final List<_ReturnHistory> _history = [];

  _SaleRecord? _sale;
  String? _source;
  String? _error;
  bool _searching = false;
  bool _searchOpen = false;
  String _view = 'process'; // process | history

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);

  // Form state
  late List<double> _returnQtys;
  String _refundMethod = 'Cash';
  String _reason = 'Customer return';
  bool _restock = true;

  static const _reasons = [
    'Customer return',
    'Defective item',
    'Wrong item',
    'Overcharged',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _loadReturnsHistory();
  }

  Future<void> _loadReturnsHistory() async {
    final rows = await PosDataService.instance.loadReturns();
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _history
        ..clear()
        ..addAll(
          rows.map((r) {
            final rawItems = r['items'] is List ? r['items'] as List : const [];
            final label = rawItems
                .whereType<Map>()
                .map((i) => '${i['name'] ?? 'Item'} (${i['quantity'] ?? 1})')
                .join(', ');
            return _ReturnHistory(
              id: (r['id'] ?? '#RET').toString(),
              originalInvoice: (r['invoiceNumber'] ?? r['saleId'] ?? '')
                  .toString(),
              date:
                  DateTime.tryParse((r['createdAt'] ?? '').toString()) ??
                  DateTime.now(),
              itemsLabel: label.isNotEmpty ? label : 'Returned items',
              amount: double.tryParse('${r['totalRefund'] ?? 0}') ?? 0,
              method: (r['refundMethod'] ?? 'Cash').toString(),
            );
          }),
        );
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  double get _refundTotal {
    if (_sale == null) return 0;
    double t = 0;
    for (var i = 0; i < _sale!.items.length; i++) {
      t += _returnQtys[i] * _sale!.items[i].unitPrice;
    }
    return t;
  }

  double get _returnQtySum {
    if (_sale == null) return 0;
    return _returnQtys.fold(0.0, (s, q) => s + q);
  }

  bool get _anyLeft =>
      _sale != null && _sale!.items.any((i) => i.remaining > 0);

  List<String> get _methodOptions {
    final hasCustomer = _sale?.customerId != null;
    return [
      'Cash',
      'Card',
      'Bank Transfer',
      if (hasCustomer) 'Store Credit',
      if (hasCustomer) 'Credit to Account',
    ];
  }

  String _defaultMethod(_SaleRecord sale) {
    final m = sale.paymentMethod.toLowerCase();
    if (m.contains('card')) return 'Card';
    if (m.contains('bank')) return 'Bank Transfer';
    if (m.contains('credit') && sale.customerId != null) {
      return 'Credit to Account';
    }
    return 'Cash';
  }

  Future<void> _search([String? raw]) async {
    final q = (raw ?? _searchCtrl.text).trim();
    _searchCtrl.text = q;
    if (q.isEmpty) {
      setState(() {
        _error = 'Enter or scan an invoice number';
        _sale = null;
      });
      return;
    }

    setState(() {
      _searching = true;
      _error = null;
      _sale = null;
    });

    final rows = await PosDataService.instance.loadSales(query: {'q': q});
    if (!mounted) return;

    final n = q.toLowerCase();
    Map<String, dynamic>? apiHit;
    for (final r in rows) {
      final inv = (r['invoiceNumber'] ?? r['orderNumber'] ?? r['id'] ?? '')
          .toString()
          .toLowerCase();
      if (inv == n || inv.endsWith(n.replaceAll(RegExp(r'\D'), ''))) {
        apiHit = r;
        break;
      }
    }

    if (apiHit != null) {
      final rawItems = apiHit['items'] is List
          ? apiHit['items'] as List
          : const [];
      final mapped = _SaleRecord(
        id: (apiHit['id'] ?? apiHit['_id'] ?? '').toString(),
        invoice:
            (apiHit['invoiceNumber'] ??
                    apiHit['orderNumber'] ??
                    apiHit['id'] ??
                    q)
                .toString(),
        date:
            DateTime.tryParse((apiHit['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        customerName: (apiHit['customerName'] ?? 'Walk-in Customer').toString(),
        customerId: apiHit['customerId']?.toString(),
        paymentMethod: (apiHit['paymentMethod'] ?? 'Cash').toString(),
        items: rawItems
            .whereType<Map>()
            .map(
              (i) => _SaleItem(
                productId: (i['productId'] ?? i['id'] ?? '').toString(),
                name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
                unitName: (i['unitName'] ?? 'Pcs').toString(),
                sku: (i['sku'] ?? '').toString(),
                soldQty:
                    double.tryParse('${i['quantity'] ?? i['qty'] ?? 1}') ?? 1,
                alreadyReturned:
                    double.tryParse('${i['returnedQty'] ?? 0}') ?? 0,
                unitPrice:
                    double.tryParse('${i['unitPrice'] ?? i['price'] ?? 0}') ??
                    0,
              ),
            )
            .toList(),
      );
      _loadSale(mapped, apiHit['offline'] == true ? 'local' : 'cloud');
      return;
    }

    final hit = _demoSales.cast<_SaleRecord?>().firstWhere(
      (s) =>
          s!.invoice.toLowerCase() == n ||
          s.id.toLowerCase() == n ||
          s.invoice.toLowerCase().endsWith(n.replaceAll(RegExp(r'\D'), '')),
      orElse: () => null,
    );

    if (!mounted) return;

    if (hit == null) {
      setState(() {
        _searching = false;
        _error =
            'Transaction not found! Scan the receipt barcode or type the full invoice (e.g. POS-L-2041).';
      });
      return;
    }

    _loadSale(hit, 'local');
  }

  void _loadSale(_SaleRecord sale, String source) {
    setState(() {
      _searching = false;
      _sale = sale;
      _source = source;
      _error = null;
      _returnQtys = sale.items.map((i) => i.remaining).toList();
      _refundMethod = _defaultMethod(sale);
      _reason = 'Customer return';
      _restock = true;
    });
  }

  void _setQty(int i, double v) {
    final max = _sale!.items[i].remaining;
    setState(() {
      _returnQtys[i] = v.clamp(0, max);
    });
  }

  void _returnAll() {
    if (_sale == null) return;
    setState(() {
      _returnQtys = _sale!.items.map((i) => i.remaining).toList();
    });
  }

  void _returnNone() {
    if (_sale == null) return;
    setState(() {
      _returnQtys = List.filled(_sale!.items.length, 0);
    });
  }

  Future<void> _submitRefund() async {
    if (_sale == null || _returnQtySum <= 0) {
      _toast('Set a return quantity for at least one item.');
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm refund'),
        content: Text('Refund ${_pkr(_refundTotal)} by $_refundMethod?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: RetColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Refund'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final labels = <String>[];
    for (var i = 0; i < _sale!.items.length; i++) {
      final q = _returnQtys[i];
      if (q <= 0) continue;
      final it = _sale!.items[i];
      labels.add('${it.name} (${q % 1 == 0 ? q.toStringAsFixed(0) : q})');
    }

    final ret = _ReturnHistory(
      id: 'RET-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
      originalInvoice: _sale!.invoice,
      date: DateTime.now(),
      itemsLabel: labels.join(', '),
      amount: _refundTotal,
      method: _refundMethod,
    );

    PosDataService.instance.processReturn({
      'id': ret.id,
      'saleId': _sale!.id,
      'invoiceNumber': _sale!.invoice,
      'refundMethod': _refundMethod,
      'reason': _reason,
      'restock': _restock,
      'totalRefund': _refundTotal,
      'items': [
        for (var i = 0; i < _sale!.items.length; i++)
          if (_returnQtys[i] > 0)
            {
              'productId': _sale!.items[i].productId,
              'unitName': _sale!.items[i].unitName,
              'name': _sale!.items[i].name,
              'quantity': _returnQtys[i],
              'unitPrice': _sale!.items[i].unitPrice,
            },
      ],
    });

    setState(() {
      _history.insert(0, ret);
      _sale = null;
      _source = null;
      _searchCtrl.clear();
    });

    _toast('Refund of ${_pkr(ret.amount)} recorded (${ret.method})');
  }

  void _clearHistory() async {
    if (_history.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all returns?'),
        content: Text(
          'Delete all ${_history.length} return(s) from local history? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: RetColors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete all'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await PosDataService.instance.clearLocalReturns();
      if (!mounted) return;
      setState(() => _history.clear());
      _toast('All local returns deleted');
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  double get _refundsTotal => _history.fold(0.0, (s, r) => s + r.amount);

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
                selected: _view == 'process',
                selectedColor: _blue,
                leading: Icon(
                  _view == 'process'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('Process return'),
                onTap: () => Navigator.pop(ctx, 'process'),
              ),
              ListTile(
                selected: _view == 'history',
                selectedColor: _blue,
                leading: Icon(
                  _view == 'history'
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                title: const Text('History'),
                trailing: Text('${_history.length}'),
                onTap: () => Navigator.pop(ctx, 'history'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _view) return;
    setState(() => _view = choice);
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
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: BackButton(onPressed: widget.onBack),
        title: _searchOpen
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                textInputAction: TextInputAction.search,
                onSubmitted: (v) {
                  setState(() => _view = 'process');
                  _search(v);
                },
                decoration: const InputDecoration(
                  hintText: 'Invoice number',
                  hintStyle: TextStyle(fontSize: 14),
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Returns',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
        actions: [
          IconButton(
            tooltip: _searchOpen ? 'Close search' : 'Search invoice',
            icon: Icon(_searchOpen ? Icons.close : Icons.search, color: _hint),
            onPressed: () {
              if (_searchOpen) {
                _searchCtrl.clear();
              }
              setState(() => _searchOpen = !_searchOpen);
            },
          ),
        ],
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
                      total('Total Returns', '${_history.length}'),
                      total('Refunds', _pkr(_refundsTotal)),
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
                            _view == 'process' ? 'Process' : 'History',
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: _wide ? _tabletBody() : _mobileBody()),
          ],
        ),
      ),
    );
  }

  Widget _tabletBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 11, child: _processPane()),
        Container(width: 1, color: const Color(0x33FFFFFF)),
        SizedBox(
          width: MediaQuery.sizeOf(context).width >= 1100 ? 380 : 340,
          child: _historyPane(),
        ),
      ],
    );
  }

  Widget _mobileBody() {
    return _view == 'process' ? _processPane() : _historyPane();
  }

  // ── Process pane ────────────────────────────────────────────────────
  Widget _processPane() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(9, 2, 9, 24),
      children: [
        _panel(
          const Padding(
            padding: EdgeInsets.fromLTRB(11, 10, 11, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Process Sales Return',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Scan receipt barcode or type invoice number',
                  style: TextStyle(color: _hint, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 11),
        _searchRow(),
        const SizedBox(height: 8),
        // Quick demo chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _demoSales
              .map(
                (s) => ActionChip(
                  label: Text(s.invoice, style: const TextStyle(fontSize: 12)),
                  onPressed: () {
                    _searchCtrl.text = s.invoice;
                    _search(s.invoice);
                  },
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 16),
        if (_searching)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_error != null)
          _errorBanner(_error!)
        else if (_sale != null)
          _returnForm(_sale!)
        else
          _emptyHint(),
      ],
    );
  }

  Widget _searchRow() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Scan receipt barcode or type invoice...',
              hintStyle: const TextStyle(fontSize: 13, color: RetColors.muted),
              prefixIcon: const Icon(
                Icons.qr_code_scanner_rounded,
                color: _blue,
              ),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: RetColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: RetColors.line),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: RetColors.brand),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 48,
          child: ElevatedButton.icon(
            onPressed: () => _search(),
            icon: const Icon(Icons.search_rounded, size: 20),
            label: Text(_wide ? 'Search' : ''),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff146bb5),
              foregroundColor: Colors.white,
              elevation: 0,
              padding: EdgeInsets.symmetric(horizontal: _wide ? 18 : 16),
              shape: const StadiumBorder(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyHint() {
    return _panel(
      const Padding(
        padding: EdgeInsets.all(28),
        child: Column(
          children: [
            Icon(Icons.assignment_return_rounded, size: 48, color: _blue),
            SizedBox(height: 12),
            Text(
              'Search an invoice to start a return',
              style: TextStyle(fontWeight: FontWeight.w700, color: _ink),
            ),
            SizedBox(height: 6),
            Text(
              'Try POS-L-2041, POS-L-2040 or POS-L-2039',
              textAlign: TextAlign.center,
              style: TextStyle(color: _hint, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorBanner(String msg) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: RetColors.red),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(color: RetColors.red, fontSize: 13.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _returnForm(_SaleRecord sale) {
    final earlier = sale.items.fold<double>(0, (s, i) => s + i.alreadyReturned);
    final methods = _methodOptions;
    final method = methods.contains(_refundMethod)
        ? _refundMethod
        : methods.first;

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      surfaceTintColor: Colors.white,
      shadowColor: Colors.black38,
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Head
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Invoice ${sale.invoice}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: RetColors.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${sale.customerName} · ${_fmtDate(sale.date)} · Source: $_source'
                        '${earlier > 0 ? ' · earlier returns on this receipt' : ''}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: earlier > 0
                              ? RetColors.amber
                              : RetColors.muted,
                          fontWeight: earlier > 0
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'Sale total',
                      style: TextStyle(fontSize: 11, color: RetColors.muted),
                    ),
                    Text(
                      _pkr(sale.saleTotal),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: RetColors.brand,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!_anyLeft)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Text(
                'Every item on this receipt has already been returned.',
                style: TextStyle(
                  color: RetColors.amber,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const Divider(height: 1, color: RetColors.line),

          // Lines
          ...List.generate(sale.items.length, (i) {
            final item = sale.items[i];
            final qty = _returnQtys[i];
            final done = item.remaining <= 0;
            return Opacity(
              opacity: done ? 0.55 : 1,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: RetColors.line)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              Text(
                                '${item.sku} · Sold ${item.soldQty.toStringAsFixed(0)} ${item.unitName}'
                                '${item.alreadyReturned > 0 ? ' · Returned ${item.alreadyReturned.toStringAsFixed(0)}' : ''}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: RetColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          _pkr(qty * item.unitPrice),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: RetColors.red,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Text(
                          _pkr(item.unitPrice),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: RetColors.muted,
                          ),
                        ),
                        const Spacer(),
                        _qtyStepper(
                          enabled: !done,
                          value: qty,
                          max: item.remaining,
                          onChanged: (v) => _setQty(i, v),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'of ${item.remaining.toStringAsFixed(item.remaining % 1 == 0 ? 0 : 2)} left',
                          style: const TextStyle(
                            fontSize: 11,
                            color: RetColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

          // Actions + summary
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton(
                        onPressed: _anyLeft ? _returnAll : null,
                        child: const Text('Return all'),
                      ),
                      OutlinedButton(
                        onPressed: _anyLeft ? _returnNone : null,
                        child: const Text('Clear'),
                      ),
                      _sumChip(
                        'Items',
                        _returnQtySum.toStringAsFixed(
                          _returnQtySum % 1 == 0 ? 0 : 2,
                        ),
                      ),
                      _sumChip('Refund', _pkr(_refundTotal), emphasize: true),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Options
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: _wide
                ? Row(
                    children: [
                      Expanded(child: _methodDropdown(methods, method)),
                      const SizedBox(width: 12),
                      Expanded(child: _reasonDropdown()),
                    ],
                  )
                : Column(
                    children: [
                      _methodDropdown(methods, method),
                      const SizedBox(height: 10),
                      _reasonDropdown(),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 16, 8),
            child: Material(
              type: MaterialType.transparency,
              child: CheckboxListTile(
                value: _restock,
                onChanged: _anyLeft
                    ? (v) => setState(() => _restock = v ?? true)
                    : null,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  'Put items back in stock',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _anyLeft && _returnQtySum > 0 ? _submitRefund : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: RetColors.red,
                  disabledBackgroundColor: RetColors.line,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Text(
                  _returnQtySum > 0
                      ? 'Process Refund — ${_pkr(_refundTotal)}'
                      : 'Process Refund',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _methodDropdown(List<String> methods, String method) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Refund method',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: RetColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: method,
          items: methods
              .map((m) => DropdownMenuItem(value: m, child: Text(m)))
              .toList(),
          onChanged: _anyLeft
              ? (v) => setState(() => _refundMethod = v ?? 'Cash')
              : null,
          decoration: _dropDeco(),
        ),
      ],
    );
  }

  Widget _reasonDropdown() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Reason',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: RetColors.muted,
          ),
        ),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: _reason,
          items: _reasons
              .map((r) => DropdownMenuItem(value: r, child: Text(r)))
              .toList(),
          onChanged: _anyLeft
              ? (v) {
                  setState(() {
                    _reason = v ?? 'Customer return';
                    if (_reason == 'Defective item') _restock = false;
                    if (_reason == 'Customer return') _restock = true;
                  });
                }
              : null,
          decoration: _dropDeco(),
        ),
      ],
    );
  }

  InputDecoration _dropDeco() => InputDecoration(
    filled: true,
    fillColor: RetColors.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: RetColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: RetColors.line),
    ),
  );

  Widget _sumChip(String label, String value, {bool emphasize = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: emphasize ? const Color(0xFFFEF2F2) : RetColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: emphasize ? const Color(0xFFFECACA) : RetColors.line,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: const TextStyle(fontSize: 12.5, color: RetColors.muted),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: emphasize ? RetColors.red : RetColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _qtyStepper({
    required bool enabled,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _stepBtn(
          Icons.remove,
          enabled && value > 0,
          () => onChanged(value - 1),
        ),
        Container(
          width: 48,
          height: 34,
          alignment: Alignment.center,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: RetColors.line),
          ),
          child: TextField(
            key: ValueKey('qty-$value-$max'),
            enabled: enabled,
            controller: TextEditingController(
              text: value % 1 == 0
                  ? value.toStringAsFixed(0)
                  : value.toStringAsFixed(2),
            ),
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            decoration: const InputDecoration(
              isDense: true,
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
            onSubmitted: (t) {
              onChanged(double.tryParse(t) ?? 0);
            },
          ),
        ),
        _stepBtn(Icons.add, enabled && value < max, () => onChanged(value + 1)),
      ],
    );
  }

  Widget _stepBtn(IconData icon, bool enabled, VoidCallback onTap) {
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: enabled ? RetColors.bg : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: RetColors.line),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? RetColors.ink : RetColors.muted,
        ),
      ),
    );
  }

  // ── History pane ────────────────────────────────────────────────────
  Widget _historyPane() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_history.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _clearHistory,
              child: const Text(
                'Delete all',
                style: TextStyle(
                  color: Color(0xffc23853),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        Expanded(
          child: _history.isEmpty
              ? const Center(
                  child: Text('No returns yet', style: TextStyle(color: _hint)),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(9, 2, 9, 24),
                  itemCount: _history.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 11),
                  itemBuilder: (_, i) => _historyTile(_history[i]),
                ),
        ),
      ],
    );
  }

  Widget _historyTile(_ReturnHistory r) {
    const detail = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      Padding(
        padding: const EdgeInsets.fromLTRB(11, 10, 11, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.id,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  '-${_pkr(r.amount)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: Color(0xffc23853),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Orig: ${r.originalInvoice} · ${r.method} · ${_fmtDate(r.date)}',
              style: detail,
            ),
            const SizedBox(height: 4),
            Text(
              r.itemsLabel,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _ink),
            ),
          ],
        ),
      ),
    );
  }

  String _fmtDate(DateTime d) {
    final local = d.toLocal();
    final h = local.hour > 12
        ? local.hour - 12
        : (local.hour == 0 ? 12 : local.hour);
    final ampm = local.hour >= 12 ? 'PM' : 'AM';
    final min = local.minute.toString().padLeft(2, '0');
    return '${local.day}/${local.month}/${local.year}, $h:$min $ampm';
  }
}
