import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class RetColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const red = Color(0xFFEF4444);
  static const amber = Color(0xFFB45309);
  static const green = Color(0xFF10B981);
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

  double get remaining =>
      (soldQty - alreadyReturned).clamp(0, double.infinity);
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

final _demoSales = <_SaleRecord>[
  _SaleRecord(
    id: 's1',
    invoice: 'POS-L-2041',
    customerName: 'Walk-in Customer',
    date: DateTime.now().subtract(const Duration(hours: 2)),
    paymentMethod: 'Cash',
    items: const [
      _SaleItem(
          productId: 'p1',
          name: 'Coca Cola 1.5L',
          sku: 'BEV-001',
          soldQty: 2,
          unitPrice: 180),
      _SaleItem(
          productId: 'p6',
          name: 'Lays Classic 50g',
          sku: 'SNK-001',
          soldQty: 3,
          unitPrice: 60),
      _SaleItem(
          productId: 'p9',
          name: 'Olpers Milk 1L',
          sku: 'DRY-001',
          soldQty: 1,
          unitPrice: 290),
    ],
  ),
  _SaleRecord(
    id: 's2',
    invoice: 'POS-L-2040',
    customerName: 'Ayesha Traders',
    customerId: 'c1',
    date: DateTime.now().subtract(const Duration(hours: 4)),
    paymentMethod: 'Card',
    loyaltyEarned: 18,
    items: const [
      _SaleItem(
          productId: 'p11',
          name: 'Surf Excel 1kg',
          sku: 'PER-001',
          soldQty: 2,
          alreadyReturned: 1,
          unitPrice: 680),
      _SaleItem(
          productId: 'p13',
          name: 'USB Cable Type-C',
          sku: 'ELC-001',
          soldQty: 1,
          unitPrice: 450),
    ],
  ),
  _SaleRecord(
    id: 's3',
    invoice: 'POS-L-2039',
    customerName: 'Bilal Ahmed',
    customerId: 'c2',
    date: DateTime.now().subtract(const Duration(days: 1)),
    paymentMethod: 'Cash',
    items: const [
      _SaleItem(
          productId: 'p4',
          name: 'Tapal Tea 900g',
          sku: 'BEV-101',
          soldQty: 1,
          unitPrice: 950),
      _SaleItem(
          productId: 'p15',
          name: 'Sugar 1kg',
          sku: 'GRO-001',
          soldQty: 5,
          unitPrice: 210),
    ],
  ),
];

// ── Screen ────────────────────────────────────────────────────────────
class ReturnsScreen extends StatefulWidget {
  final bool embedded;
  const ReturnsScreen({super.key, this.embedded = true});

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  final _searchCtrl = TextEditingController();
  final List<_ReturnHistory> _history = [
    _ReturnHistory(
      id: 'RET-1001',
      originalInvoice: 'POS-L-2035',
      date: DateTime.now().subtract(const Duration(days: 1, hours: 3)),
      itemsLabel: 'Dairy Milk 38g (1), Kurkure Masala (2)',
      amount: 220,
      method: 'Cash',
    ),
    _ReturnHistory(
      id: 'RET-1002',
      originalInvoice: 'POS-L-2030',
      date: DateTime.now().subtract(const Duration(days: 2)),
      itemsLabel: 'Surf Excel 1kg (1)',
      amount: 680,
      method: 'Card',
    ),
  ];

  _SaleRecord? _sale;
  String? _source;
  String? _error;
  bool _searching = false;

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
      final rawItems =
          apiHit['items'] is List ? apiHit['items'] as List : const [];
      final mapped = _SaleRecord(
        id: (apiHit['id'] ?? apiHit['_id'] ?? '').toString(),
        invoice: (apiHit['invoiceNumber'] ??
                apiHit['orderNumber'] ??
                apiHit['id'] ??
                q)
            .toString(),
        date: DateTime.tryParse((apiHit['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        customerName:
            (apiHit['customerName'] ?? 'Walk-in Customer').toString(),
        customerId: apiHit['customerId']?.toString(),
        paymentMethod: (apiHit['paymentMethod'] ?? 'Cash').toString(),
        items: rawItems
            .whereType<Map>()
            .map((i) => _SaleItem(
                  productId:
                      (i['productId'] ?? i['id'] ?? '').toString(),
                  name: (i['name'] ?? 'Item').toString(),
                  sku: (i['sku'] ?? '').toString(),
                  soldQty:
                      double.tryParse('${i['quantity'] ?? i['qty'] ?? 1}') ?? 1,
                  alreadyReturned:
                      double.tryParse('${i['returnedQty'] ?? 0}') ?? 0,
                  unitPrice:
                      double.tryParse('${i['unitPrice'] ?? i['price'] ?? 0}') ??
                          0,
                ))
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
        content: Text(
          'Refund ${_pkr(_refundTotal)} by $_refundMethod?',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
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
              child: const Text('Cancel')),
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

  @override
  Widget build(BuildContext context) {
    final body = _wide ? _tabletBody() : _mobileBody();
    if (widget.embedded) {
      return ColoredBox(color: RetColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: RetColors.bg,
      appBar: AppBar(
        backgroundColor: RetColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Returns'),
      ),
      body: body,
    );
  }

  Widget _tabletBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 11,
          child: _processPane(),
        ),
        Container(width: 1, color: RetColors.line),
        SizedBox(
          width: MediaQuery.sizeOf(context).width >= 1100 ? 380 : 340,
          child: _historyPane(),
        ),
      ],
    );
  }

  Widget _mobileBody() {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: Colors.white,
            child: const TabBar(
              labelColor: RetColors.brand,
              unselectedLabelColor: RetColors.muted,
              indicatorColor: RetColors.brand,
              indicatorWeight: 3,
              tabs: [
                Tab(text: 'Process return'),
                Tab(text: 'History'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _processPane(),
                _historyPane(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Process pane ────────────────────────────────────────────────────
  Widget _processPane() {
    return ListView(
      padding: EdgeInsets.fromLTRB(_wide ? 20 : 14, 16, _wide ? 20 : 14, 24),
      children: [
        Text(
          'Process Sales Return',
          style: TextStyle(
            fontSize: _wide ? 22 : 18,
            fontWeight: FontWeight.w800,
            color: RetColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Scan receipt barcode or type invoice number',
          style: TextStyle(color: RetColors.muted, fontSize: 13),
        ),
        const SizedBox(height: 14),
        _searchRow(),
        const SizedBox(height: 8),
        // Quick demo chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _demoSales
              .map((s) => ActionChip(
                    label: Text(s.invoice, style: const TextStyle(fontSize: 12)),
                    onPressed: () {
                      _searchCtrl.text = s.invoice;
                      _search(s.invoice);
                    },
                  ))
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
              prefixIcon: const Icon(Icons.qr_code_scanner_rounded,
                  color: RetColors.brand),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
              backgroundColor: RetColors.brand,
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: _wide ? 16 : 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyHint() {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RetColors.line),
      ),
      child: const Column(
        children: [
          Icon(Icons.assignment_return_rounded,
              size: 48, color: RetColors.line),
          SizedBox(height: 12),
          Text(
            'Search an invoice to start a return',
            style: TextStyle(
                fontWeight: FontWeight.w700, color: RetColors.ink),
          ),
          SizedBox(height: 6),
          Text(
            'Try POS-L-2041, POS-L-2040 or POS-L-2039',
            textAlign: TextAlign.center,
            style: TextStyle(color: RetColors.muted, fontSize: 13),
          ),
        ],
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
            child: Text(msg,
                style: const TextStyle(color: RetColors.red, fontSize: 13.5)),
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

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RetColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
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
                          fontWeight:
                              earlier > 0 ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Sale total',
                        style:
                            TextStyle(fontSize: 11, color: RetColors.muted)),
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
                    color: RetColors.amber, fontWeight: FontWeight.w600),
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: RetColors.line),
                  ),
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
                              Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14)),
                              Text(
                                '${item.sku} · Sold ${item.soldQty.toStringAsFixed(0)} ${item.unitName}'
                                '${item.alreadyReturned > 0 ? ' · Returned ${item.alreadyReturned.toStringAsFixed(0)}' : ''}',
                                style: const TextStyle(
                                    fontSize: 11.5, color: RetColors.muted),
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
                        Text(_pkr(item.unitPrice),
                            style: const TextStyle(
                                fontSize: 12.5, color: RetColors.muted)),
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
                              fontSize: 11, color: RetColors.muted),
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
                              _returnQtySum % 1 == 0 ? 0 : 2)),
                      _sumChip('Refund', _pkr(_refundTotal),
                          emphasize: true),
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
            child: CheckboxListTile(
              value: _restock,
              onChanged: _anyLeft
                  ? (v) => setState(() => _restock = v ?? true)
                  : null,
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text('Put items back in stock',
                  style: TextStyle(fontSize: 14)),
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
                      borderRadius: BorderRadius.circular(12)),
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
        const Text('Refund method',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: RetColors.muted)),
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
        const Text('Reason',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: RetColors.muted)),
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
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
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
            color: emphasize ? const Color(0xFFFECACA) : RetColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label: ',
              style: const TextStyle(fontSize: 12.5, color: RetColors.muted)),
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
        _stepBtn(Icons.remove, enabled && value > 0,
            () => onChanged(value - 1)),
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
        _stepBtn(Icons.add, enabled && value < max,
            () => onChanged(value + 1)),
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
        child: Icon(icon,
            size: 18,
            color: enabled ? RetColors.ink : RetColors.muted),
      ),
    );
  }

  // ── History pane ────────────────────────────────────────────────────
  Widget _historyPane() {
    return ColoredBox(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 12, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Returns History',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: RetColors.ink,
                    ),
                  ),
                ),
                if (_history.isNotEmpty)
                  TextButton(
                    onPressed: _clearHistory,
                    child: const Text('Delete all',
                        style: TextStyle(
                            color: RetColors.red,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              _history.isEmpty
                  ? 'No returns recorded yet.'
                  : '${_history.length} return(s) in local queue',
              style: const TextStyle(fontSize: 12.5, color: RetColors.muted),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          Expanded(
            child: _history.isEmpty
                ? const Center(
                    child: Text('No returns yet',
                        style: TextStyle(color: RetColors.muted)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _history.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _historyTile(_history[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _historyTile(_ReturnHistory r) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: RetColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: RetColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  r.id,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '-${_pkr(r.amount)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: RetColors.red,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Orig: ${r.originalInvoice} · ${r.method}',
            style: const TextStyle(fontSize: 12, color: RetColors.muted),
          ),
          const SizedBox(height: 2),
          Text(
            _fmtDate(r.date),
            style: const TextStyle(fontSize: 11.5, color: RetColors.muted),
          ),
          const SizedBox(height: 6),
          Text(
            r.itemsLabel,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, color: RetColors.ink),
          ),
        ],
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
