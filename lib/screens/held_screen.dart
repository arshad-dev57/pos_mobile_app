import '../models/pos_deal.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class HeldColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const orange = Color(0xFFF97316);
  static const red = Color(0xFFEF4444);
  static const green = Color(0xFF10B981);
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
class HeldItem {
  final String name;
  final String sku;
  final String description;
  final double qty;
  final double unitPrice;
  final String? productId;
  final String unitName;
  final double discountPct;
  final Map<String, dynamic>? productRaw;
  final DealSaleReference? deal;
  final double? fixedTotal;
  const HeldItem({
    required this.name,
    this.sku = '',
    this.description = '',
    required this.qty,
    required this.unitPrice,
    this.productId,
    this.unitName = 'Pcs',
    this.discountPct = 0,
    this.productRaw,
    this.deal,
    this.fixedTotal,
  });

  factory HeldItem.fromMap(Map item) {
    final raw = item['productRaw'];
    final deal = DealSaleReference.fromJson(item['deal']);
    return HeldItem(
      name: (item['name'] ?? 'Item').toString(),
      sku: (item['sku'] ?? '').toString(),
      description: (item['description'] ?? '').toString(),
      productId: item['productId']?.toString(),
      qty: double.tryParse('${item['quantity'] ?? item['qty'] ?? 1}') ?? 1,
      unitPrice:
          double.tryParse('${item['unitPrice'] ?? item['price'] ?? 0}') ?? 0,
      unitName: (item['unitName'] ?? 'Pcs').toString(),
      discountPct: double.tryParse('${item['discountPct'] ?? 0}') ?? 0,
      productRaw: raw is Map ? Map<String, dynamic>.from(raw) : null,
      deal: deal,
      fixedTotal: deal == null ? null : double.tryParse('${item['total']}'),
    );
  }

  double get lineTotal =>
      fixedTotal ?? qty * unitPrice * (1 - discountPct / 100);
}

class HeldSale {
  final String id;
  final String label;
  final String customerName;
  final String? customerId;
  final String customerPhone;
  final DateTime createdAt;
  final List<HeldItem> items;
  const HeldSale({
    required this.id,
    required this.label,
    required this.customerName,
    this.customerId,
    this.customerPhone = '',
    required this.createdAt,
    required this.items,
  });

  double get total => items.fold(0.0, (s, i) => s + i.lineTotal);
  int get itemCount => items.length;
  int get qtyCount => items.fold(0, (s, i) => s + i.qty.round());
}

/// In-memory held queue shared with the Sell screen (backed by LocalDb).
class HeldStore {
  HeldStore._();

  static final List<HeldSale> sales = [];

  /// Set by the Held screen on Recall; the Sell screen loads it into the cart.
  static HeldSale? pendingRecall;
}

// ── Held Screen ───────────────────────────────────────────────────────
class HeldScreen extends StatefulWidget {
  final bool embedded;

  /// Called after a recall so the shell can switch to the New Sale tab.
  final VoidCallback? onRecall;
  const HeldScreen({super.key, this.embedded = true, this.onRecall});

  @override
  State<HeldScreen> createState() => _HeldScreenState();
}

class _HeldScreenState extends State<HeldScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _search = _searchCtrl.text.trim().toLowerCase());
    });
    _loadHeld();
  }

  Future<void> _loadHeld() async {
    final rows = await PosDataService.instance.loadHeldSales();
    if (!mounted) return;
    setState(() {
      HeldStore.sales
        ..clear()
        ..addAll(
          rows.map((r) {
            final rawItems = r['items'] is List ? r['items'] as List : const [];
            return HeldSale(
              id: (r['id'] ?? r['_id'] ?? '').toString(),
              label: (r['label'] ?? r['reference'] ?? '#HLD').toString(),
              customerId: r['customerId']?.toString(),
              customerPhone: (r['customerPhone'] ?? '').toString(),
              customerName: (r['customerName'] ?? 'Walk-in Customer')
                  .toString(),
              createdAt:
                  DateTime.tryParse(
                    (r['heldAt'] ?? r['createdAt'] ?? '').toString(),
                  ) ??
                  DateTime.now(),
              items: rawItems.whereType<Map>().map(HeldItem.fromMap).toList(),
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

  List<HeldSale> get _visible {
    if (_search.isEmpty) return List.of(HeldStore.sales);
    return HeldStore.sales.where((s) {
      final hay =
          '${s.label} ${s.customerName} ${s.items.map((i) => i.name).join(' ')}'
              .toLowerCase();
      return hay.contains(_search);
    }).toList();
  }

  void _recall(HeldSale sale) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: HeldColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Recall held sale?',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${sale.label} · ${sale.qtyCount} items · ${_pkr(sale.total)}',
                style: const TextStyle(color: HeldColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 4),
              const Text(
                'Current cart clear ho jayegi. Sale New Sale tab me load hogi.',
                style: TextStyle(color: HeldColors.muted, fontSize: 13),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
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
                      onPressed: () {
                        Navigator.pop(ctx);
                        setState(() => HeldStore.sales.remove(sale));
                        PosDataService.instance.deleteHeldSale(sale.id);
                        HeldStore.pendingRecall = sale;
                        _toast('Held sale recalled — cart load ho gayi');
                        widget.onRecall?.call();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: HeldColors.brand,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Recall sale',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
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

  void _delete(HeldSale sale) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete held sale?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text(
          '${sale.label} (${_pkr(sale.total)}) held list se hat jayegi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => HeldStore.sales.remove(sale));
              PosDataService.instance.deleteHeldSale(sale.id);
              _toast('Held sale deleted');
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: HeldColors.red),
            ),
          ),
        ],
      ),
    );
  }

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

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final body = _wide ? _tabletBody() : _mobileBody();
    if (widget.embedded) {
      return ColoredBox(color: HeldColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: HeldColors.bg,
      appBar: AppBar(
        backgroundColor: HeldColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Held Sales'),
      ),
      body: body,
    );
  }

  Widget _tabletBody() {
    return Column(
      children: [
        _header(maxWidth: 1100),
        Expanded(child: _list(maxWidth: 1100)),
      ],
    );
  }

  Widget _mobileBody() {
    return Column(
      children: [
        _header(),
        Expanded(child: _list()),
      ],
    );
  }

  Widget _header({double? maxWidth}) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Held Sales',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: HeldColors.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: HeldColors.orange.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${HeldStore.sales.length} parked',
                      style: const TextStyle(
                        color: HeldColors.orange,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _searchCtrl,
                decoration: _fieldDeco(
                  hint: 'Search held sales (invoice, customer, item)...',
                  icon: Icons.search_rounded,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list({double? maxWidth}) {
    final sales = _visible;
    if (sales.isEmpty) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    color: HeldColors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.pause_circle_rounded,
                    size: 40,
                    color: HeldColors.orange,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'No held sales',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: HeldColors.ink,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Cart park karne ke liye Sell → Hold Sale use karein.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: HeldColors.muted, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: sales.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
          child: _heldCard(sales[i]),
        ),
      ),
    );
  }

  Widget _heldCard(HeldSale sale) {
    return LayoutBuilder(
      builder: (context, c) {
        final narrow = c.maxWidth < 520;
        final meta = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              sale.label,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: HeldColors.ink,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${sale.customerName} · ${sale.qtyCount} item${sale.qtyCount == 1 ? '' : 's'} · ${_when(sale.createdAt)}',
              style: const TextStyle(fontSize: 12.5, color: HeldColors.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final it in sale.items.take(3))
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: HeldColors.bg,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: HeldColors.line),
                    ),
                    child: Text(
                      '${it.qty.toStringAsFixed(it.qty % 1 == 0 ? 0 : 1)}× ${it.name}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: HeldColors.muted,
                      ),
                    ),
                  ),
                if (sale.items.length > 3)
                  Text(
                    '+${sale.items.length - 3} more',
                    style: const TextStyle(
                      fontSize: 11,
                      color: HeldColors.muted,
                    ),
                  ),
              ],
            ),
          ],
        );
        final amount = Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _pkr(sale.total),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: HeldColors.brand,
              ),
            ),
            const Text(
              'Parked',
              style: TextStyle(fontSize: 11, color: HeldColors.muted),
            ),
          ],
        );
        final actions = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 38,
              child: ElevatedButton(
                onPressed: () => _recall(sale),
                style: ElevatedButton.styleFrom(
                  backgroundColor: HeldColors.brand,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Text(
                  'Recall',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              height: 38,
              child: OutlinedButton(
                onPressed: () => _delete(sale),
                style: OutlinedButton.styleFrom(
                  foregroundColor: HeldColors.red,
                  side: const BorderSide(color: HeldColors.line),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: const Icon(Icons.delete_outline_rounded, size: 18),
              ),
            ),
          ],
        );

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: HeldColors.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: HeldColors.line),
          ),
          child: narrow
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _pauseIcon(),
                        const SizedBox(width: 12),
                        Expanded(child: meta),
                        amount,
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [actions],
                    ),
                  ],
                )
              : Row(
                  children: [
                    _pauseIcon(),
                    const SizedBox(width: 14),
                    Expanded(child: meta),
                    const SizedBox(width: 16),
                    amount,
                    const SizedBox(width: 18),
                    actions,
                  ],
                ),
        );
      },
    );
  }

  Widget _pauseIcon() {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: HeldColors.orange.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.pause_circle_rounded,
        color: HeldColors.orange,
        size: 24,
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: HeldColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: HeldColors.muted),
      filled: true,
      fillColor: HeldColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: HeldColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: HeldColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: HeldColors.brand),
      ),
    );
  }
}
