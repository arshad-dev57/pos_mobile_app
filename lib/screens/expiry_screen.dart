import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

class ExpiryColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF15803D);
  static const greenBg = Color(0xFFF0FDF4);
  static const greenBorder = Color(0xFFBBF7D0);
  static const orange = Color(0xFFC2410C);
  static const orangeBg = Color(0xFFFFF7ED);
  static const orangeBorder = Color(0xFFFED7AA);
  static const red = Color(0xFFB91C1C);
  static const redBg = Color(0xFFFEF2F2);
  static const redBorder = Color(0xFFFECACA);
}

// ── Expiry state enum ────────────────────────────────────────────────
enum ExpiryState { expired, near, ok }

class ExpiryStatus {
  final ExpiryState state;
  final int daysLeft;
  final String label;
  final DateTime date;

  const ExpiryStatus({
    required this.state,
    required this.daysLeft,
    required this.label,
    required this.date,
  });
}

// ── Product model for expiry tracking ────────────────────────────────
class ExpiryProduct {
  final String id;
  final String name;
  final String sku;
  final String batchNumber;
  final double currentStock;
  final String stockUnit;
  final bool hasExpiry;
  final bool isExpiryManaged;
  final String expiryDate;

  const ExpiryProduct({
    required this.id,
    required this.name,
    required this.sku,
    this.batchNumber = '',
    this.currentStock = 0,
    this.stockUnit = 'Pcs',
    this.hasExpiry = false,
    this.isExpiryManaged = false,
    this.expiryDate = '',
  });
}

// ── Sample data (mirrors desktop products) ───────────────────────────
final _expiryProducts = <ExpiryProduct>[
  ExpiryProduct(
    id: 'p3',
    name: 'Lays Classic Salted 60g',
    sku: 'SNK-LAY-60',
    batchNumber: 'BATCH-LAY-001',
    currentStock: 8,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2026-12-15',
  ),
  ExpiryProduct(
    id: 'p5',
    name: 'Olpers Full Cream Milk 1L',
    sku: 'DRY-OLP-1L',
    batchNumber: 'BATCH-OLP-042',
    currentStock: 24,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2026-12-05',
  ),
  ExpiryProduct(
    id: 'p7',
    name: 'Nestle Yogurt 400g',
    sku: 'DRY-NYG-400',
    batchNumber: 'BATCH-NYG-018',
    currentStock: 12,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2026-11-28',
  ),
  ExpiryProduct(
    id: 'p8',
    name: 'Dawn Bread Large',
    sku: 'BAK-DWN-LG',
    batchNumber: 'BATCH-DWN-099',
    currentStock: 6,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2026-11-25',
  ),
  ExpiryProduct(
    id: 'p9',
    name: 'Haleeb Cream 200ml',
    sku: 'DRY-HLB-200',
    batchNumber: '',
    currentStock: 30,
    hasExpiry: true,
    expiryDate: '2027-03-20',
  ),
  ExpiryProduct(
    id: 'p10',
    name: 'Peek Freans Sooper Biscuit',
    sku: 'SNK-PF-SPR',
    batchNumber: 'BATCH-PF-205',
    currentStock: 48,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2027-01-10',
  ),
  ExpiryProduct(
    id: 'p11',
    name: 'Tarang Tea Whitener 200ml',
    sku: 'BEV-TRG-200',
    batchNumber: 'BATCH-TRG-077',
    currentStock: 15,
    hasExpiry: true,
    isExpiryManaged: true,
    expiryDate: '2026-12-22',
  ),
];

// ── Helpers ──────────────────────────────────────────────────────────
const _nearDays = 30;

ExpiryStatus? _getExpiryStatus(ExpiryProduct p) {
  if (!(p.hasExpiry || p.isExpiryManaged || p.expiryDate.isNotEmpty)) {
    return null;
  }
  if (p.expiryDate.isEmpty) return null;

  final exp = DateTime.tryParse(p.expiryDate);
  if (exp == null) return null;

  final today = DateTime.now();
  final todayDate = DateTime(today.year, today.month, today.day);
  final expDate = DateTime(exp.year, exp.month, exp.day);
  final daysLeft = expDate.difference(todayDate).inDays;

  if (daysLeft < 0) {
    return ExpiryStatus(
      state: ExpiryState.expired,
      daysLeft: daysLeft,
      label: 'Expired',
      date: expDate,
    );
  }
  if (daysLeft <= _nearDays) {
    return ExpiryStatus(
      state: ExpiryState.near,
      daysLeft: daysLeft,
      label: daysLeft == 0 ? 'Expires today' : 'Expires in ${daysLeft}d',
      date: expDate,
    );
  }
  return ExpiryStatus(
    state: ExpiryState.ok,
    daysLeft: daysLeft,
    label: 'Exp ${_formatDate(expDate)}',
    date: expDate,
  );
}

String _formatDate(DateTime d) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

String _fmtNum(double v) =>
    v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

// ── Expiry Tracking Screen ───────────────────────────────────────────
class ExpiryScreen extends StatefulWidget {
  final bool embedded;
  const ExpiryScreen({super.key, this.embedded = true});

  @override
  State<ExpiryScreen> createState() => _ExpiryScreenState();
}

class _ExpiryScreenState extends State<ExpiryScreen> {
  String _filter = 'near'; // near | expired | all

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadExpiryProducts();
  }

  Future<void> _loadExpiryProducts() async {
    final rows = await PosDataService.instance.loadProducts();
    if (!mounted || rows.isEmpty) return;
    final mapped = rows
        .map((p) => ExpiryProduct(
              id: (p['id'] ?? p['_id'] ?? '').toString(),
              name: (p['name'] ?? 'Product').toString(),
              sku: (p['sku'] ?? '').toString(),
              batchNumber: (p['batchNumber'] ?? '').toString(),
              currentStock:
                  double.tryParse('${p['stockQuantity'] ?? p['quantity'] ?? 0}') ??
                      0,
              stockUnit: (p['unit'] ?? p['stockUnit'] ?? 'Pcs').toString(),
              hasExpiry: p['hasExpiry'] == true,
              isExpiryManaged: p['isExpiryManaged'] == true,
              expiryDate: (p['expiryDate'] ?? '').toString(),
            ))
        .where((p) => p.hasExpiry || p.isExpiryManaged || p.expiryDate.isNotEmpty)
        .toList();
    if (mapped.isEmpty) return;
    setState(() {
      _expiryProducts
        ..clear()
        ..addAll(mapped);
    });
  }

  List<_ExpiryRow> get _trackedProducts {
    return _expiryProducts
        .where((p) =>
            (p.hasExpiry || p.isExpiryManaged || p.expiryDate.isNotEmpty))
        .map((p) => _ExpiryRow(product: p, status: _getExpiryStatus(p)))
        .where((r) => r.status != null)
        .toList();
  }

  List<_ExpiryRow> get _filteredProducts {
    final all = _trackedProducts;
    List<_ExpiryRow> shown;

    if (_filter == 'near') {
      shown = all.where((r) => r.status!.state == ExpiryState.near).toList();
    } else if (_filter == 'expired') {
      shown =
          all.where((r) => r.status!.state == ExpiryState.expired).toList();
    } else {
      shown = all;
    }

    shown.sort((a, b) =>
        (a.status!.daysLeft).compareTo(b.status!.daysLeft));
    return shown;
  }

  void _refresh() {
    setState(() {});
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Expiry data refreshed'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(milliseconds: 1200),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        _header(),
        Expanded(child: _body()),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(color: ExpiryColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: ExpiryColors.bg,
      appBar: AppBar(
        backgroundColor: ExpiryColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Expiry Tracking'),
      ),
      body: body,
    );
  }

  // ── Header with title + refresh ────────────────────────────────────
  Widget _header() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Expiry Tracking',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: ExpiryColors.brand,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Products that are expired or nearing expiry (next 30 days).',
                      style: TextStyle(
                        fontSize: 13,
                        color: ExpiryColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _refreshButton(),
            ],
          ),
          const SizedBox(height: 14),
          _summaryCards(),
          const SizedBox(height: 12),
          _filterBar(),
        ],
      ),
    );
  }

  Widget _refreshButton() {
    return OutlinedButton.icon(
      onPressed: _refresh,
      icon: const Icon(Icons.refresh_rounded, size: 18),
      label: const Text('Refresh'),
      style: OutlinedButton.styleFrom(
        foregroundColor: ExpiryColors.muted,
        side: const BorderSide(color: ExpiryColors.line),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }

  // ── Summary cards (Tracked / Near Expiry / Expired) ────────────────
  Widget _summaryCards() {
    final all = _trackedProducts;
    final nearCount =
        all.where((r) => r.status!.state == ExpiryState.near).length;
    final expiredCount =
        all.where((r) => r.status!.state == ExpiryState.expired).length;

    return LayoutBuilder(
      builder: (context, constraints) {
        // On mobile use a horizontal scrollable row or wrap
        if (constraints.maxWidth < 500) {
          return Row(
            children: [
              Expanded(
                child: _summaryCard(
                  'Tracked',
                  '${all.length}',
                  ExpiryColors.ink,
                  ExpiryColors.card,
                  ExpiryColors.line,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryCard(
                  'Near Expiry',
                  '$nearCount',
                  ExpiryColors.orange,
                  ExpiryColors.orangeBg,
                  ExpiryColors.orangeBorder,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _summaryCard(
                  'Expired',
                  '$expiredCount',
                  ExpiryColors.red,
                  ExpiryColors.redBg,
                  ExpiryColors.redBorder,
                ),
              ),
            ],
          );
        }
        return Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Tracked',
                '${all.length}',
                ExpiryColors.ink,
                ExpiryColors.card,
                ExpiryColors.line,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                'Near Expiry',
                '$nearCount',
                ExpiryColors.orange,
                ExpiryColors.orangeBg,
                ExpiryColors.orangeBorder,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _summaryCard(
                'Expired',
                '$expiredCount',
                ExpiryColors.red,
                ExpiryColors.redBg,
                ExpiryColors.redBorder,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    Color textColor,
    Color bgColor,
    Color borderColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toUpperCase(),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: textColor.withValues(alpha: 0.7),
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  // ── Filter buttons (Near Expiry / Expired / All Tracked) ───────────
  Widget _filterBar() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _filterChip('Near Expiry', 'near'),
        _filterChip('Expired', 'expired'),
        _filterChip('All Tracked', 'all'),
      ],
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filter == value;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => setState(() => _filter = value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: active ? ExpiryColors.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: active ? ExpiryColors.brand : ExpiryColors.line,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : ExpiryColors.muted,
          ),
        ),
      ),
    );
  }

  // ── Body: table on wide, cards on mobile ───────────────────────────
  Widget _body() {
    final rows = _filteredProducts;
    if (rows.isEmpty) return _empty();

    return _wide ? _tableView(rows) : _cardList(rows);
  }

  Widget _empty() {
    final filterLabel = _filter == 'all'
        ? 'expiry-tracked'
        : _filter == 'near'
            ? 'near-expiry'
            : 'expired';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.event_available_rounded,
                size: 48, color: ExpiryColors.line),
            const SizedBox(height: 10),
            Text(
              'No $filterLabel products',
              style: const TextStyle(color: ExpiryColors.muted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  // ── Mobile: card list ──────────────────────────────────────────────
  Widget _cardList(List<_ExpiryRow> rows) {
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _expiryCard(rows[i]),
    );
  }

  Widget _expiryCard(_ExpiryRow row) {
    final p = row.product;
    final s = row.status!;
    final badgeColors = _badgeStyle(s.state);
    final daysLabel =
        s.daysLeft < 0 ? '${s.daysLeft.abs()}d ago' : '${s.daysLeft}d';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: ExpiryColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ExpiryColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Product name + status badge
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: badgeColors.bg.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  s.state == ExpiryState.expired
                      ? Icons.error_outline_rounded
                      : s.state == ExpiryState.near
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline_rounded,
                  color: badgeColors.text,
                  size: 22,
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
                        color: ExpiryColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'SKU: ${p.sku}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: ExpiryColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(s.label, badgeColors),
            ],
          ),
          const SizedBox(height: 10),
          const Divider(height: 1, color: ExpiryColors.line),
          const SizedBox(height: 10),
          // Info row
          Row(
            children: [
              _infoChip(
                Icons.inventory_2_outlined,
                '${_fmtNum(p.currentStock)} ${p.stockUnit}',
              ),
              const SizedBox(width: 12),
              _infoChip(
                Icons.calendar_today_outlined,
                _formatDate(s.date),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: ExpiryColors.bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timelapse_rounded,
                        size: 14, color: badgeColors.text),
                    const SizedBox(width: 4),
                    Text(
                      daysLabel,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: badgeColors.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (p.batchNumber.isNotEmpty) ...[
            const SizedBox(height: 6),
            _infoChip(Icons.qr_code_2_rounded, p.batchNumber),
          ],
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: ExpiryColors.muted),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: ExpiryColors.muted,
          ),
        ),
      ],
    );
  }

  // ── Tablet / wide: table view ──────────────────────────────────────
  Widget _tableView(List<_ExpiryRow> rows) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Container(
        decoration: BoxDecoration(
          color: ExpiryColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: ExpiryColors.line),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(ExpiryColors.bg),
              headingTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ExpiryColors.ink,
              ),
              dataTextStyle: const TextStyle(
                fontSize: 13,
                color: ExpiryColors.ink,
              ),
              columns: const [
                DataColumn(label: Text('Product')),
                DataColumn(label: Text('Batch')),
                DataColumn(label: Text('Stock'), numeric: true),
                DataColumn(label: Text('Expiry Date')),
                DataColumn(label: Text('Days Left'), numeric: true),
                DataColumn(label: Text('Status')),
              ],
              rows: [
                for (final row in rows)
                  DataRow(
                    cells: [
                      DataCell(
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              row.product.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              'SKU: ${row.product.sku}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: ExpiryColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      DataCell(Text(row.product.batchNumber.isEmpty
                          ? '—'
                          : row.product.batchNumber)),
                      DataCell(Text(
                          '${_fmtNum(row.product.currentStock)} ${row.product.stockUnit}')),
                      DataCell(Text(_formatDate(row.status!.date))),
                      DataCell(
                        Text(
                          row.status!.daysLeft < 0
                              ? '${row.status!.daysLeft.abs()}d ago'
                              : '${row.status!.daysLeft}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: _badgeStyle(row.status!.state).text,
                          ),
                        ),
                      ),
                      DataCell(
                        _statusBadge(
                          row.status!.label,
                          _badgeStyle(row.status!.state),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Status badge ───────────────────────────────────────────────────
  Widget _statusBadge(String label, _BadgeStyle style) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: style.bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: style.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: style.text,
        ),
      ),
    );
  }

  _BadgeStyle _badgeStyle(ExpiryState state) {
    switch (state) {
      case ExpiryState.expired:
        return const _BadgeStyle(
          bg: ExpiryColors.redBg,
          text: ExpiryColors.red,
          border: ExpiryColors.redBorder,
        );
      case ExpiryState.near:
        return const _BadgeStyle(
          bg: ExpiryColors.orangeBg,
          text: ExpiryColors.orange,
          border: ExpiryColors.orangeBorder,
        );
      case ExpiryState.ok:
        return const _BadgeStyle(
          bg: ExpiryColors.greenBg,
          text: ExpiryColors.green,
          border: ExpiryColors.greenBorder,
        );
    }
  }
}

// ── Internal helpers ─────────────────────────────────────────────────
class _ExpiryRow {
  final ExpiryProduct product;
  final ExpiryStatus? status;
  const _ExpiryRow({required this.product, this.status});
}

class _BadgeStyle {
  final Color bg;
  final Color text;
  final Color border;
  const _BadgeStyle({
    required this.bg,
    required this.text,
    required this.border,
  });
}
