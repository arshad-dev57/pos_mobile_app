import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/core/utils/business_day.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/report_export_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop pos-reports.js + Flutter POS shell ────
class RptColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
  static const purple = Color(0xFF8B5CF6);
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

String _pct(double part, double whole) {
  if (whole <= 0) return '—';
  return '${((part / whole) * 100).toStringAsFixed(1)}%';
}

// ── Models ────────────────────────────────────────────────────────────
class RptLine {
  final String name;
  final String sku;
  final String category;
  final double qty;
  final double unitPrice;
  final double unitCost;
  final double discount;

  const RptLine({
    required this.name,
    required this.sku,
    required this.category,
    required this.qty,
    required this.unitPrice,
    required this.unitCost,
    this.discount = 0,
  });

  double get gross => qty * unitPrice;
  double get cost => qty * unitCost;
  double get net => gross - discount;
  double get profit => net - cost;
}

class RptSale {
  final String invoice;
  final DateTime at;
  final String customer;
  final String paymentMethod;
  final List<RptLine> lines;
  final double discount;
  final double tax;

  const RptSale({
    required this.invoice,
    required this.at,
    required this.customer,
    required this.paymentMethod,
    required this.lines,
    this.discount = 0,
    this.tax = 0,
  });

  double get gross => lines.fold(0.0, (s, l) => s + l.gross);
  double get cost => lines.fold(0.0, (s, l) => s + l.cost);
  double get total => gross - discount + tax;
  double get itemsCount => lines.fold(0.0, (s, l) => s + l.qty);
}

class RptReturn {
  final String invoice;
  final DateTime at;
  final String method;
  final String reason;
  final double amount;

  const RptReturn({
    required this.invoice,
    required this.at,
    required this.method,
    required this.reason,
    required this.amount,
  });
}

final _sampleSales = <RptSale>[];

final _sampleReturns = <RptReturn>[];

// ── Reports Screen ────────────────────────────────────────────────────
class ReportsScreen extends StatefulWidget {
  final bool embedded;
  const ReportsScreen({super.key, this.embedded = true});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String _preset = 'month'; // today | yesterday | week | month | last30
  String _report = 'summary'; // summary | items | categories | payments | returns
  final _searchCtrl = TextEditingController();
  String _search = '';
  bool _exporting = false;

  String get _presetLabel => switch (_preset) {
        'today' => 'Today',
        'yesterday' => 'Yesterday',
        'week' => 'This week',
        'month' => 'This month',
        _ => 'Last 30 days',
      };

  ReportExportData _buildExportData() {
    final sales = _filteredSales;
    final returns = _filteredReturns;
    final gross = sales.fold(0.0, (s, x) => s + x.gross);
    final discounts = sales.fold(0.0, (s, x) => s + x.discount);
    final refunds = returns.fold(0.0, (s, x) => s + x.amount);
    final cogs = sales.fold(0.0, (s, x) => s + x.cost);
    final tax = sales.fold(0.0, (s, x) => s + x.tax);
    final netSales = gross - discounts - refunds;
    final grossProfit = netSales - cogs;
    final avgSale = sales.isEmpty ? 0.0 : netSales / sales.length;
    final itemsSold = sales.fold(0.0, (s, x) => s + x.itemsCount);

    final summary = <(String, String)>[
      ('Gross sales', _pkr(gross)),
      ('Refunds', _pkr(refunds)),
      ('Discounts', _pkr(discounts)),
      ('Net sales', _pkr(netSales)),
      ('Gross profit', _pkr(grossProfit)),
      ('Margin', _pct(grossProfit, netSales)),
    ];

    switch (_report) {
      case 'items':
        final byKey = <String, ({String name, String sku, double qty, double net, double profit})>{};
        for (final s in sales) {
          for (final l in s.lines) {
            final cur = byKey[l.sku];
            byKey[l.sku] = (
              name: l.name,
              sku: l.sku,
              qty: (cur?.qty ?? 0) + l.qty,
              net: (cur?.net ?? 0) + l.net,
              profit: (cur?.profit ?? 0) + l.profit,
            );
          }
        }
        final itemRows = byKey.values
            .where((r) =>
                _search.isEmpty ||
                r.name.toLowerCase().contains(_search) ||
                r.sku.toLowerCase().contains(_search))
            .toList()
          ..sort((a, b) => b.net.compareTo(a.net));
        return ReportExportData(
          title: 'POS Sales by Item Report',
          periodLabel: _presetLabel,
          fileSlug: 'pos_items_report',
          summaryRows: summary,
          headers: const ['Item', 'SKU', 'Qty', 'Net Sales', 'Profit'],
          rows: [
            for (final r in itemRows)
              [
                r.name,
                r.sku,
                r.qty.toStringAsFixed(0),
                _pkr(r.net),
                _pkr(r.profit),
              ],
          ],
        );

      case 'categories':
        final byCat = <String, ({double qty, double net, double profit})>{};
        for (final s in sales) {
          for (final l in s.lines) {
            final cur = byCat[l.category];
            byCat[l.category] = (
              qty: (cur?.qty ?? 0) + l.qty,
              net: (cur?.net ?? 0) + l.net,
              profit: (cur?.profit ?? 0) + l.profit,
            );
          }
        }
        final cats = byCat.entries.toList()
          ..sort((a, b) => b.value.net.compareTo(a.value.net));
        return ReportExportData(
          title: 'POS Sales by Category Report',
          periodLabel: _presetLabel,
          fileSlug: 'pos_categories_report',
          summaryRows: summary,
          headers: const ['Category', 'Qty', 'Net Sales', 'Profit'],
          rows: [
            for (final e in cats)
              [
                e.key,
                e.value.qty.toStringAsFixed(0),
                _pkr(e.value.net),
                _pkr(e.value.profit),
              ],
          ],
        );

      case 'payments':
        final byPay = <String, ({int count, double amount})>{};
        for (final s in sales) {
          final cur = byPay[s.paymentMethod];
          byPay[s.paymentMethod] = (
            count: (cur?.count ?? 0) + 1,
            amount: (cur?.amount ?? 0) + s.total,
          );
        }
        return ReportExportData(
          title: 'POS Sales by Payment Method',
          periodLabel: _presetLabel,
          fileSlug: 'pos_payments_report',
          summaryRows: summary,
          headers: const ['Payment Method', 'Transactions', 'Total Amount'],
          rows: [
            for (final e in byPay.entries)
              [e.key, '${e.value.count}', _pkr(e.value.amount)],
          ],
        );

      case 'returns':
        return ReportExportData(
          title: 'POS Returns Report',
          periodLabel: _presetLabel,
          fileSlug: 'pos_returns_report',
          summaryRows: summary,
          headers: const ['Invoice', 'Date', 'Method', 'Reason', 'Amount'],
          rows: [
            for (final r in returns)
              [
                r.invoice,
                r.at.toIso8601String().split('T').first,
                r.method,
                r.reason,
                _pkr(r.amount),
              ],
          ],
        );

      default:
        return ReportExportData(
          title: 'POS Sales Summary Report',
          periodLabel: _presetLabel,
          fileSlug: 'pos_sales_summary',
          summaryRows: [
            ...summary,
            ('Transactions', '${sales.length}'),
            ('Items sold', itemsSold.toStringAsFixed(0)),
            ('Average sale', _pkr(avgSale)),
            ('Tax collected', _pkr(tax)),
          ],
          headers: const ['Invoice', 'Customer', 'Method', 'Items', 'Total'],
          rows: [
            for (final s in sales)
              [
                s.invoice,
                s.customer,
                s.paymentMethod,
                s.itemsCount.toStringAsFixed(0),
                _pkr(s.total),
              ],
          ],
        );
    }
  }

  Future<void> _handleExport({required bool asPdf}) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final data = _buildExportData();
      final res = asPdf
          ? await ReportExportService.instance.exportPdf(data)
          : await ReportExportService.instance.exportExcel(data);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.shared
                ? '${asPdf ? 'PDF' : 'Excel'} report ready'
                : 'Saved ${asPdf ? 'PDF' : 'Excel'}: ${res.filePath}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadReportData();
  }

  Future<void> _loadReportData() async {
    final rows = await PosDataService.instance.loadSales();
    final retRows = await PosDataService.instance.loadReturns();
    if (!mounted) return;
    setState(() {
      if (retRows.isNotEmpty) {
        _sampleReturns
          ..clear()
          ..addAll(retRows.map((r) => RptReturn(
                invoice: (r['invoiceNumber'] ?? r['id'] ?? '#RET').toString(),
                at: DateTime.tryParse((r['createdAt'] ?? '').toString()) ??
                    DateTime.now(),
                method: (r['refundMethod'] ?? 'Cash').toString(),
                reason: (r['reason'] ?? 'Customer return').toString(),
                amount: double.tryParse('${r['totalRefund'] ?? 0}') ?? 0,
              )));
      }
    });
    if (rows.isEmpty) return;
    setState(() {
      _sampleSales
        ..clear()
        ..addAll(rows.map((s) {
          final rawItems = s['items'] is List ? s['items'] as List : const [];
          return RptSale(
            invoice: (s['invoiceNumber'] ?? s['orderNumber'] ?? '#POS')
                .toString(),
            at: DateTime.tryParse((s['createdAt'] ?? '').toString()) ??
                DateTime.now(),
            customer:
                (s['customerName'] ?? 'Walk-in Customer').toString(),
            paymentMethod: (s['paymentMethod'] ?? 'Cash').toString(),
            discount: double.tryParse('${s['discount'] ?? 0}') ?? 0,
            tax: double.tryParse('${s['tax'] ?? 0}') ?? 0,
            lines: rawItems
                .whereType<Map>()
                .map((i) => RptLine(
                      name: (i['name'] ?? 'Item').toString(),
                      sku: (i['sku'] ?? '').toString(),
                      category: (i['categoryName'] ?? 'General').toString(),
                      qty: double.tryParse(
                              '${i['quantity'] ?? i['qty'] ?? 1}') ??
                          1,
                      unitPrice: double.tryParse(
                              '${i['unitPrice'] ?? i['price'] ?? 0}') ??
                          0,
                      unitCost: double.tryParse('${i['costPrice'] ?? 0}') ?? 0,
                    ))
                .toList(),
          );
        }));
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  (DateTime, DateTime) _rangeFor(String preset) {
    final now = DateTime.now();
    // Business day: 10:00 → 10:00
    final today = BusinessDay.periodStart(now);
    final yesterday = BusinessDay.previousPeriodStart(now);
    return switch (preset) {
      'today' => (today, now),
      'yesterday' => (
          yesterday,
          today.subtract(const Duration(milliseconds: 1))
        ),
      'week' => (
          today.subtract(Duration(days: (today.weekday - 1))),
          now,
        ),
      'month' => (DateTime(today.year, today.month, 1, BusinessDay.startHour), now),
      _ => (today.subtract(const Duration(days: 29)), now),
    };
  }

  List<RptSale> get _filteredSales {
    final (from, to) = _rangeFor(_preset);
    return _sampleSales
        .where((s) => !s.at.isBefore(from) && !s.at.isAfter(to))
        .toList();
  }

  List<RptReturn> get _filteredReturns {
    final (from, to) = _rangeFor(_preset);
    return _sampleReturns
        .where((r) => !r.at.isBefore(from) && !r.at.isAfter(to))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        _toolbar(),
        Expanded(child: _reportBody()),
      ],
    );
    if (widget.embedded) {
      return ColoredBox(color: RptColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: RptColors.bg,
      appBar: AppBar(
        backgroundColor: RptColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Reports'),
      ),
      body: body,
    );
  }

  Widget _toolbar() {
    const presets = <(String, String)>[
      ('today', 'Today'),
      ('yesterday', 'Yesterday'),
      ('week', 'This week'),
      ('month', 'This month'),
      ('last30', 'Last 30 days'),
    ];
    const tabs = <(String, String)>[
      ('summary', 'Sales summary'),
      ('items', 'By item'),
      ('categories', 'By category'),
      ('payments', 'By payment'),
      ('returns', 'Returns'),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Reports',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: RptColors.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: OutlinedButton.icon(
                  onPressed: _exporting ? null : () => _handleExport(asPdf: false),
                  icon: const Icon(Icons.table_chart_outlined, size: 16),
                  label: const Text('Excel'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RptColors.ink,
                    backgroundColor: RptColors.pillBg,
                    side: const BorderSide(color: RptColors.line),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 12.5),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 36,
                child: ElevatedButton.icon(
                  onPressed: _exporting ? null : () => _handleExport(asPdf: true),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 16),
                  label: const Text('PDF'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: RptColors.ink,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 12.5),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Report summary refreshed'),
                        behavior: SnackBarBehavior.floating,
                        duration: Duration(milliseconds: 1400),
                      ),
                    );
                    setState(() {});
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: RptColors.brand,
                    backgroundColor: RptColors.pillBg,
                    side: const BorderSide(color: RptColors.line),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(36, 36),
                    shape: const StadiumBorder(),
                  ),
                  child: const Icon(Icons.refresh_rounded, size: 18),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: presets.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final (key, label) = presets[i];
                final active = _preset == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: active,
                  selectedColor: RptColors.brand,
                  backgroundColor: RptColors.pillBg,
                  side: const BorderSide(color: RptColors.line),
                  shape: const StadiumBorder(),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : RptColors.ink,
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _preset = key),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: tabs.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final (key, label) = tabs[i];
                final active = _report == key;
                return ChoiceChip(
                  label: Text(label),
                  selected: active,
                  selectedColor: RptColors.ink,
                  backgroundColor: RptColors.pillBg,
                  side: const BorderSide(color: RptColors.line),
                  shape: const StadiumBorder(),
                  showCheckmark: false,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : RptColors.muted,
                  ),
                  visualDensity: VisualDensity.compact,
                  onSelected: (_) => setState(() => _report = key),
                );
              },
            ),
          ),
          if (_report == 'items') ...[
            const SizedBox(height: 8),
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: 'Filter by item name or SKU...',
                hintStyle:
                    const TextStyle(fontSize: 13, color: RptColors.muted),
                prefixIcon: const Icon(Icons.search_rounded,
                    size: 20, color: RptColors.muted),
                filled: true,
                fillColor: RptColors.bg,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: RptColors.line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: RptColors.line),
                ),
              ),
              onChanged: (v) =>
                  setState(() => _search = v.trim().toLowerCase()),
            ),
          ],
        ],
      ),
    );
  }

  Widget _reportBody() {
    final sales = _filteredSales;
    final returns = _filteredReturns;

    final gross = sales.fold(0.0, (s, x) => s + x.gross);
    final discounts = sales.fold(0.0, (s, x) => s + x.discount);
    final refunds = returns.fold(0.0, (s, x) => s + x.amount);
    final cogs = sales.fold(0.0, (s, x) => s + x.cost);
    final tax = sales.fold(0.0, (s, x) => s + x.tax);
    final netSales = gross - discounts - refunds;
    final grossProfit = netSales - cogs;
    final avgSale = sales.isEmpty ? 0.0 : netSales / sales.length;
    final itemsSold = sales.fold(0.0, (s, x) => s + x.itemsCount);

    return switch (_report) {
      'summary' => _summaryView(
          gross: gross,
          refunds: refunds,
          discounts: discounts,
          netSales: netSales,
          grossProfit: grossProfit,
          cogs: cogs,
          tax: tax,
          count: sales.length,
          avgSale: avgSale,
          itemsSold: itemsSold,
          sales: sales,
        ),
      'items' => _itemsView(sales),
      'categories' => _categoriesView(sales),
      'payments' => _paymentsView(sales, returns),
      _ => _returnsView(returns),
    };
  }

  Widget _summaryView({
    required double gross,
    required double refunds,
    required double discounts,
    required double netSales,
    required double grossProfit,
    required double cogs,
    required double tax,
    required int count,
    required double avgSale,
    required double itemsSold,
    required List<RptSale> sales,
  }) {
    final kpis = [
      ('Gross sales', _pkr(gross), RptColors.brand),
      ('Refunds', _pkr(refunds), RptColors.red),
      ('Discounts', _pkr(discounts), RptColors.orange),
      ('Net sales', _pkr(netSales), RptColors.green),
      ('Gross profit', _pkr(grossProfit), RptColors.purple),
      ('Margin', _pct(grossProfit, netSales), RptColors.ink),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 700 ? 3 : 2;
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final k in kpis)
                  SizedBox(
                    width: w,
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: RptColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(k.$1,
                              style: const TextStyle(
                                  fontSize: 11.5, color: RptColors.muted)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(k.$2,
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: k.$3)),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Net Sales by Category',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RptColors.ink)),
              const SizedBox(height: 12),
              _categoryBars(sales),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Breakdown',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: RptColors.ink)),
              const SizedBox(height: 8),
              _row('Receipts / Invoices', '$count'),
              _row('Items sold', itemsSold.toStringAsFixed(0)),
              _row('Average sale', _pkr(avgSale)),
              _row('Cost of goods (COGS)', _pkr(cogs)),
              _row('Taxes collected', _pkr(tax)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _categoryBars(List<RptSale> sales) {
    final map = <String, double>{};
    for (final s in sales) {
      for (final l in s.lines) {
        map[l.category] = (map[l.category] ?? 0) + l.net;
      }
    }
    if (map.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('No sales in this period.',
            style: TextStyle(color: RptColors.muted)),
      );
    }
    final maxVal = map.values.reduce(math.max);
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      children: [
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(e.key,
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w700)),
                    Text(_pkr(e.value),
                        style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: RptColors.brand)),
                  ],
                ),
                const SizedBox(height: 4),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: maxVal > 0 ? e.value / maxVal : 0,
                    minHeight: 8,
                    backgroundColor: RptColors.bg,
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(RptColors.brand),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _itemsView(List<RptSale> sales) {
    final byItem = <String, ({String name, String sku, String cat, double qty, double gross, double cost})>{};
    for (final s in sales) {
      for (final l in s.lines) {
        final cur = byItem[l.sku];
        if (cur == null) {
          byItem[l.sku] = (
            name: l.name,
            sku: l.sku,
            cat: l.category,
            qty: l.qty,
            gross: l.gross,
            cost: l.cost,
          );
        } else {
          byItem[l.sku] = (
            name: cur.name,
            sku: cur.sku,
            cat: cur.cat,
            qty: cur.qty + l.qty,
            gross: cur.gross + l.gross,
            cost: cur.cost + l.cost,
          );
        }
      }
    }
    final rows = byItem.values.where((r) {
      if (_search.isEmpty) return true;
      return '${r.name} ${r.sku} ${r.cat}'.toLowerCase().contains(_search);
    }).toList()
      ..sort((a, b) => b.gross.compareTo(a.gross));

    if (rows.isEmpty) return _empty('No item sales in this period.');

    if (_wide) {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowColor: WidgetStateProperty.all(RptColors.bg),
              columns: const [
                DataColumn(label: Text('Item')),
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('Category')),
                DataColumn(label: Text('Qty'), numeric: true),
                DataColumn(label: Text('Gross'), numeric: true),
                DataColumn(label: Text('Cost'), numeric: true),
                DataColumn(label: Text('Profit'), numeric: true),
                DataColumn(label: Text('Margin'), numeric: true),
              ],
              rows: [
                for (final r in rows)
                  DataRow(cells: [
                    DataCell(Text(r.name,
                        style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text(r.sku)),
                    DataCell(Text(r.cat)),
                    DataCell(Text(r.qty.toStringAsFixed(0))),
                    DataCell(Text(_pkr(r.gross))),
                    DataCell(Text(_pkr(r.cost))),
                    DataCell(Text(_pkr(r.gross - r.cost),
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: RptColors.green))),
                    DataCell(Text(_pct(r.gross - r.cost, r.gross))),
                  ]),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = rows[i];
        final profit = r.gross - r.cost;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Text('${r.sku} · ${r.cat} · Qty ${r.qty.toStringAsFixed(0)}',
                        style: const TextStyle(
                            fontSize: 11.5, color: RptColors.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_pkr(r.gross),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: RptColors.brand)),
                  Text('Profit ${_pkr(profit)} (${_pct(profit, r.gross)})',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: RptColors.green)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _categoriesView(List<RptSale> sales) {
    final map = <String, ({double qty, double gross, double cost})>{};
    double totalGross = 0;
    for (final s in sales) {
      for (final l in s.lines) {
        totalGross += l.gross;
        final cur = map[l.category];
        if (cur == null) {
          map[l.category] = (qty: l.qty, gross: l.gross, cost: l.cost);
        } else {
          map[l.category] = (
            qty: cur.qty + l.qty,
            gross: cur.gross + l.gross,
            cost: cur.cost + l.cost,
          );
        }
      }
    }
    if (map.isEmpty) return _empty('No category sales in this period.');
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.gross.compareTo(a.value.gross));

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final e = entries[i];
        final profit = e.value.gross - e.value.cost;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.key,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    Text(
                        '${e.value.qty.toStringAsFixed(0)} items · Share ${_pct(e.value.gross, totalGross)}',
                        style: const TextStyle(
                            fontSize: 11.5, color: RptColors.muted)),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(_pkr(e.value.gross),
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: RptColors.brand)),
                  Text('Profit ${_pkr(profit)}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: RptColors.green)),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _paymentsView(List<RptSale> sales, List<RptReturn> returns) {
    final map = <String, ({int txns, double gross, double refunds})>{};
    for (final s in sales) {
      final cur = map[s.paymentMethod];
      map[s.paymentMethod] = cur == null
          ? (txns: 1, gross: s.total, refunds: 0)
          : (txns: cur.txns + 1, gross: cur.gross + s.total, refunds: cur.refunds);
    }
    for (final r in returns) {
      final cur = map[r.method];
      map[r.method] = cur == null
          ? (txns: 0, gross: 0, refunds: r.amount)
          : (txns: cur.txns, gross: cur.gross, refunds: cur.refunds + r.amount);
    }
    if (map.isEmpty) return _empty('No payment activity in this period.');
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.gross.compareTo(a.value.gross));

    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final e = entries[i];
        final net = e.value.gross - e.value.refunds;
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.key,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    Text(
                        '${e.value.txns} transaction(s)'
                        '${e.value.refunds > 0 ? ' · Refunds ${_pkr(e.value.refunds)}' : ''}',
                        style: const TextStyle(
                            fontSize: 11.5, color: RptColors.muted)),
                  ],
                ),
              ),
              Text(_pkr(net),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: RptColors.brand)),
            ],
          ),
        );
      },
    );
  }

  Widget _returnsView(List<RptReturn> returns) {
    if (returns.isEmpty) return _empty('No returns recorded in this period.');
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: returns.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final r = returns[i];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: RptColors.line),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.invoice,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: RptColors.brand)),
                    Text('${r.method} · ${r.reason}',
                        style: const TextStyle(
                            fontSize: 12, color: RptColors.muted)),
                  ],
                ),
              ),
              Text('-${_pkr(r.amount)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, color: RptColors.red)),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: RptColors.muted)),
          Text(value,
              style:
                  const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }

  Widget _empty(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(msg,
            style: const TextStyle(color: RptColors.muted, fontSize: 13)),
      ),
    );
  }
}

