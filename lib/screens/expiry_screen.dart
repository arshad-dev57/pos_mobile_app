import '../widgets/pos_section_page.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

class ExpiryColors {
  static const bg = PosSectionPage.sky;
  static const card = Colors.white;
  static const line = PosSectionPage.line;
  static const ink = PosSectionPage.ink;
  static const muted = PosSectionPage.muted;
  static const green = Color(0xff08765d);
  static const greenBg = Color(0xffdcf6eb);
  static const greenBorder = Color(0xffbee9d8);
  static const orange = Color(0xff995308);
  static const orangeBg = Color(0xfffff2db);
  static const orangeBorder = Color(0xffffdca3);
  static const red = Color(0xffbb303e);
  static const redBg = Color(0xffffeaea);
  static const redBorder = Color(0xffffcfcf);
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
  return '${months[d.month - 1]} ${d.day}, ${d.year}';
}

String _fmtNum(double v) =>
    v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

// ── Expiry Tracking Screen ───────────────────────────────────────────
class ExpiryScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const ExpiryScreen({super.key, this.onBack, this.embedded = true});

  @override
  State<ExpiryScreen> createState() => _ExpiryScreenState();
}

class _ExpiryScreenState extends State<ExpiryScreen> {
  List<ExpiryProduct> _expiryProducts = const [];
  bool _loading = true;
  String _filter = 'near'; // near | expired | all

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadExpiryProducts();
  }

  Future<void> _loadExpiryProducts() async {
    if (!_loading) setState(() => _loading = true);
    try {
      final rows = <Map<String, dynamic>>[];
      const limit = 400;
      final seen = <String>{};
      while (mounted) {
        final batch = await PosDataService.instance.loadProducts(
          limit: limit,
          offset: rows.length,
        );
        if (batch.isEmpty ||
            !seen.add("${batch.first['id'] ?? batch.first['_id']}")) {
          break;
        }
        rows.addAll(batch);
        if (batch.length < limit) break;
      }
      if (!mounted) return;
      final mapped = rows
          .map(
            (p) => ExpiryProduct(
              id: (p['id'] ?? p['_id'] ?? '').toString(),
              name: (p['name'] ?? 'Product').toString(),
              sku: (p['sku'] ?? '').toString(),
              batchNumber: (p['batchNumber'] ?? '').toString(),
              currentStock:
                  double.tryParse(
                    '${p['stockQuantity'] ?? p['quantity'] ?? 0}',
                  ) ??
                  0,
              stockUnit: (p['unit'] ?? p['stockUnit'] ?? 'Pcs').toString(),
              hasExpiry: p['hasExpiry'] == true,
              isExpiryManaged: p['isExpiryManaged'] == true,
              expiryDate: (p['expiryDate'] ?? '').toString(),
            ),
          )
          .where(
            (p) => p.hasExpiry || p.isExpiryManaged || p.expiryDate.isNotEmpty,
          )
          .toList();
      setState(() => _expiryProducts = mapped);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not load expiry dates. Please refresh.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<_ExpiryRow> get _trackedProducts {
    return _expiryProducts
        .where(
          (p) => (p.hasExpiry || p.isExpiryManaged || p.expiryDate.isNotEmpty),
        )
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
      shown = all.where((r) => r.status!.state == ExpiryState.expired).toList();
    } else {
      shown = all;
    }

    shown.sort((a, b) => (a.status!.daysLeft).compareTo(b.status!.daysLeft));
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    final all = _trackedProducts;
    final rows = _filteredProducts;
    final near = all.where((r) => r.status!.state == ExpiryState.near).length;
    final expired = all
        .where((r) => r.status!.state == ExpiryState.expired)
        .length;
    return PosSectionPage(
      title: 'Expiry Tracking',
      onBack: widget.onBack,
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: _loading ? null : _loadExpiryProducts,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: Column(
        children: [
          Container(
            decoration: PosSectionPage.panel,
            margin: const EdgeInsets.fromLTRB(10, 12, 10, 0),
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                _summary(
                  'all',
                  'All Tracked',
                  all.length,
                  PosSectionPage.blue,
                  PosSectionPage.sky,
                ),
                const SizedBox(width: 6),
                _summary(
                  'near',
                  'Near Expiry',
                  near,
                  ExpiryColors.orange,
                  ExpiryColors.orangeBg,
                ),
                const SizedBox(width: 6),
                _summary(
                  'expired',
                  'Expired',
                  expired,
                  ExpiryColors.red,
                  ExpiryColors.redBg,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_month_outlined,
                  size: 17,
                  color: PosSectionPage.blue,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    switch (_filter) {
                      'near' => 'Expiring in the next $_nearDays days',
                      'expired' => 'Past the expiry date',
                      _ => 'All items with an expiry date',
                    },
                    style: const TextStyle(
                      fontSize: 13,
                      color: ExpiryColors.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? PosEmptyState(
                    icon: Icons.event_available_outlined,
                    title: switch (_filter) {
                      'expired' => 'No expired items',
                      'near' => 'No upcoming expiries',
                      _ => 'No expiry dates yet',
                    },
                    message: all.isEmpty
                        ? 'Add an expiry date to a product to track it here.'
                        : 'Choose All Tracked to see every dated item.',
                  )
                : _wide
                ? _tableView(rows)
                : RefreshIndicator(
                    onRefresh: _loadExpiryProducts,
                    child: _cardList(rows),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _summary(String key, String label, int count, Color tone, Color tint) {
    final active = _filter == key;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: Material(
          color: active ? tone : tint,
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => setState(() => _filter = key),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 5),
              child: Column(
                children: [
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 22,
                      color: active ? Colors.white : tone,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: active ? Colors.white : tone,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardList(List<_ExpiryRow> rows) {
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(10),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _expiryCard(rows[i]),
    );
  }

  Widget _expiryCard(_ExpiryRow row) {
    final p = row.product;
    final s = row.status!;
    final badgeColors = _badgeStyle(s.state);
    final daysLabel = s.daysLeft < 0
        ? '${s.daysLeft.abs()}d ago'
        : '${s.daysLeft}d';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: PosSectionPage.panel,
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
                      maxLines: 2,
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
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _infoChip(
                Icons.inventory_2_outlined,
                '${_fmtNum(p.currentStock)} ${p.stockUnit}',
              ),
              _infoChip(Icons.calendar_today_outlined, _formatDate(s.date)),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: ExpiryColors.bg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.timelapse_rounded,
                      size: 14,
                      color: badgeColors.text,
                    ),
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
        Flexible(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ExpiryColors.muted,
            ),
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
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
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
                      DataCell(
                        Text(
                          row.product.batchNumber.isEmpty
                              ? '—'
                              : row.product.batchNumber,
                        ),
                      ),
                      DataCell(
                        Text(
                          '${_fmtNum(row.product.currentStock)} ${row.product.stockUnit}',
                        ),
                      ),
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
