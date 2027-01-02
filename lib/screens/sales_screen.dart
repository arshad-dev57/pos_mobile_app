import 'order_documents_screen.dart';
import '../models/order_document_kind.dart';
import '../core/permissions/pos_page_permissions.dart';
import 'document_preview_screen.dart';
import 'pos_bin_screen.dart';
import '../services/sale_branding.dart';
import '../services/sale_pdf_document.dart';
import '../models/sales_overview.dart';
import '../core/database/local_db.dart';
import '../widgets/sales_total.dart';
import 'dart:async';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import '../widgets/share_format_sheet.dart';
import '../services/invoice_share_service.dart';
import 'sell_screen.dart';
import 'package:flutter/material.dart';

import '../models/pos_deal.dart';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/utils/business_day.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:bisonstechs_pos_mobile/services/whatsapp_share_service.dart';

class SalesColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF59E0B);
  static const blue = Color(0xFF111111);
  static const purple = Color(0xFF111111);
  static const pillBg = Color(0xFFF1F1F4);
}

String _pkr(num v) => 'PKR ${v.toDouble().toStringAsFixed(2)}';

double _numVal(dynamic v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}') ?? fallback;
}

class _SaleLine {
  final String unitName;
  final String name;
  final String sku;
  final double qty;
  final double unitPrice;
  final double costPrice;
  final double lineTotal;

  const _SaleLine({
    required this.unitName,
    required this.name,
    required this.sku,
    required this.qty,
    required this.unitPrice,
    required this.costPrice,
    required this.lineTotal,
  });

  double get profit => lineTotal - qty * costPrice;
}

class _SalePayment {
  final String method;
  final double amount;

  const _SalePayment({required this.method, required this.amount});
}

class _SaleRow {
  final String id;
  final String invoiceNumber;
  final DateTime? createdAt;
  final String customerName;
  final String cashierName;
  final double discount;
  final double tax;
  final double total;
  final bool isCredit;
  final List<_SaleLine> items;
  final List<_SalePayment> payments;
  final Map<String, int> deals;
  final Map<String, dynamic> raw;

  const _SaleRow({
    required this.id,
    required this.invoiceNumber,
    required this.createdAt,
    required this.customerName,
    required this.cashierName,
    required this.discount,
    required this.tax,
    required this.total,
    required this.isCredit,
    required this.items,
    required this.payments,
    required this.deals,
    required this.raw,
  });

  double get qtyTotal => items.fold(0.0, (s, i) => s + i.qty);
  double get costTotal => items.fold(0.0, (s, i) => s + i.qty * i.costPrice);
  double get profit => total - costTotal;
  String get shortDate => createdAt == null
      ? '—'
      : _SalesScreenState._day.format(createdAt!.toLocal());
  String get displayName =>
      [
        '',
        'walk-in',
        'walk-in customer',
        'walk in',
      ].contains(customerName.trim().toLowerCase())
      ? 'Cash Sale'
      : customerName;
  double get balance => creditDue.clamp(0, double.infinity).toDouble();
  String get status => balance < .005 ? 'Paid' : 'Unpaid';
  double get creditDue {
    final credit = payments.where((p) => p.method.toLowerCase() == 'credit');
    return _numVal(
      raw['balanceDue'],
      credit.isEmpty
          ? total -
                _numVal(
                  raw['amountPaid'] ?? raw['paidAmount'],
                  isCredit ? 0 : total,
                )
          : credit.fold<double>(0, (n, p) => n + p.amount),
    );
  }

  String get dealsSummary => deals.entries
      .map((deal) => deal.value == 1 ? deal.key : '${deal.key} × ${deal.value}')
      .join(', ');

  String get itemsSummary {
    if (deals.isNotEmpty) return dealsSummary;
    if (items.isEmpty) return '—';
    final first = items.first.name;
    if (items.length == 1) return first;
    return '$first +${items.length - 1} more';
  }

  String get paymentLabel {
    if (payments.isNotEmpty) {
      return payments
          .map((p) => p.method)
          .where((m) => m.isNotEmpty)
          .join(', ');
    }
    final pm = (raw['paymentMethod'] ?? '').toString().trim();
    if (pm.isNotEmpty) return pm;
    return isCredit ? 'Credit' : 'Cash';
  }

  String get dateFormatted {
    final d = createdAt;
    if (d == null) return '—';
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
    final h = d.hour == 0 ? 12 : (d.hour > 12 ? d.hour - 12 : d.hour);
    final m = d.minute.toString().padLeft(2, '0');
    final ap = d.hour < 12 ? 'AM' : 'PM';
    return '${d.day} ${months[d.month - 1]} ${d.year}, $h:$m $ap';
  }

  factory _SaleRow.fromMap(Map<String, dynamic> r) {
    final deals = <String, int>{};
    final rawDeals = r['deals'];
    if (rawDeals is List) {
      for (final rawDeal in rawDeals) {
        final deal = DealSaleReference.fromJson(rawDeal);
        if (deal != null) {
          deals.update(deal.label, (count) => count + 1, ifAbsent: () => 1);
        }
      }
    }
    final rawItems = r['items'] is List ? r['items'] as List : const [];
    final items = rawItems.whereType<Map>().map((i) {
      final qty = _numVal(i['quantity'] ?? i['qty'], 1);
      final price = _numVal(i['unitPrice'] ?? i['price'], 0);
      final cost = _numVal(i['costPrice'] ?? i['cost'], 0);
      final line = _numVal(i['lineTotal'] ?? i['total'], qty * price);
      return _SaleLine(
        unitName: (i['unitName'] ?? '').toString(),
        name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
        sku: (i['sku'] ?? i['barcode'] ?? '').toString(),
        qty: qty,
        unitPrice: price,
        costPrice: cost,
        lineTotal: line,
      );
    }).toList();

    final rawPays = r['payments'] is List ? r['payments'] as List : const [];
    final payments = rawPays.whereType<Map>().map((p) {
      return _SalePayment(
        method: (p['paymentMethod'] ?? p['method'] ?? 'Cash').toString(),
        amount: _numVal(p['amount'], 0),
      );
    }).toList();

    final custMap = r['customer'] is Map ? r['customer'] as Map : null;
    final shift = r['shift'];
    final cashierMap = shift is Map ? shift['cashier'] : null;
    final userMap = r['user'] is Map
        ? r['user'] as Map
        : (r['cashier'] is Map
              ? r['cashier'] as Map
              : cashierMap is Map
              ? cashierMap
              : null);
    final cashierFirst = (userMap?['firstName'] ?? '').toString().trim();
    final cashierLast = (userMap?['lastName'] ?? '').toString().trim();
    final cashierFull = '$cashierFirst $cashierLast'.trim();
    final cashier =
        (r['cashierName'] ??
                (cashierFull.isNotEmpty
                    ? cashierFull
                    : (userMap?['name'] ?? userMap?['email'] ?? 'Cashier')))
            .toString()
            .trim();

    final isCredit =
        _numVal(r['balanceDue'], 0) > 0 ||
        r['isCredit'] == true ||
        (r['paymentMethod'] ?? '').toString().toLowerCase() == 'credit' ||
        payments.any((p) => p.method.toLowerCase() == 'credit');

    final inv =
        (r['invoiceNumber'] ?? r['orderNumber'] ?? r['id'] ?? r['_id'] ?? '—')
            .toString();

    return _SaleRow(
      id: (r['id'] ?? r['_id'] ?? inv).toString(),
      invoiceNumber: inv,
      createdAt: DateTime.tryParse(
        (r['createdAt'] ?? r['orderDate'] ?? r['date'] ?? '').toString(),
      ),
      customerName: (r['customerName'] ?? custMap?['name'] ?? 'Walk-in')
          .toString(),
      cashierName: cashier.isEmpty ? 'Cashier' : cashier,
      discount: _numVal(
        r['discountAmount'] ?? r['discountTotal'] ?? r['discount'],
        0,
      ),
      tax: _numVal(
        r['taxAmount'] ?? r['taxTotal'] ?? r['totalTax'] ?? r['tax'],
        0,
      ),
      total: _numVal(r['totalAmount'] ?? r['grandTotal'] ?? r['total'], 0),
      isCredit: isCredit,
      items: items,
      payments: payments,
      deals: deals,
      raw: Map<String, dynamic>.from(r),
    );
  }
}

class _CashierStat {
  final String name;
  int count = 0;
  double total = 0;
  double credit = 0;
  _CashierStat(this.name);
}

// ── Sales Register Screen (mirrors accounting-desktop #tab-sales) ───────
class SalesScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  final Future<List<Map<String, dynamic>>> Function()? loadCloudSales;
  final Future<bool> Function()? checkOnline;

  /// Deep-link: open this sale's detail sheet as soon as the register loads.
  /// Accepts a sale id or invoice number.
  final String? focusInvoice;
  const SalesScreen({
    super.key,
    this.embedded = true,
    this.onBack,
    this.loadCloudSales,
    this.checkOnline,
    this.focusInvoice,
  });

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> with WidgetsBindingObserver {
  Timer? _monitor;
  bool _checking = false;
  bool _offline = false;

  void _watchNetwork() {
    _monitor?.cancel();
    _monitor = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkNetwork(),
    );
  }

  Future<bool> _online() async {
    try {
      return await (widget.checkOnline ??
          PosApiService.instance.salesReachable)();
    } catch (_) {
      return false;
    }
  }

  void _showOffline() {
    ++_request;
    setState(() {
      _offline = true;
      _loading = false;
      _allSales = const [];
      _selectedIds.clear();
      _salesError = 'Offline. Connect to the internet to view sales.';
    });
  }

  Future<void> _checkNetwork() async {
    if (_checking || !mounted) return;
    _checking = true;
    final request = _request;
    final online = await _online();
    _checking = false;
    if (!mounted || request != _request) return;
    if (!online && !_offline) {
      _showOffline();
    } else if (online && _offline) {
      await _loadSales();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _watchNetwork();
      unawaited(_loadSales());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _monitor?.cancel();
      ++_request;
      setState(() {
        _allSales = const [];
        _selectedIds.clear();
      });
    }
  }

  final _searchCtrl = TextEditingController();
  String _search = '';
  DateTime? _dateFrom = BusinessDay.periodStart();
  DateTime? _dateTo = BusinessDay.periodEnd().subtract(
    const Duration(milliseconds: 1),
  );
  int _pageSize = 25;
  int _page = 1;
  bool _loading = false;
  List<_SaleRow> _allSales = const [];

  /// Selected sale ids (header checkbox = select all visible invoices).
  final Set<String> _selectedIds = {};
  bool _whatsAppOn = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watchNetwork();
    _loadSales();
    _loadWhatsAppFlag();
  }

  Future<void> _loadWhatsAppFlag() async {
    final on = await WhatsAppShareService.instance.isEnabled();
    if (mounted) setState(() => _whatsAppOn = on);
  }

  @override
  void dispose() {
    _monitor?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _searchCtrl.dispose();
    super.dispose();
  }

  int? _totalPaisa;
  bool get _hasTotal => !_loading && _salesError == null && _totalPaisa != null;

  String? _salesError;
  int _request = 0;

  bool _focusHandled = false;

  void _openFocusedSale(List<_SaleRow> sales) {
    if (_focusHandled) return;
    final key = (widget.focusInvoice ?? '').trim().toLowerCase();
    if (key.isEmpty) return;
    _focusHandled = true;
    final row = sales
        .where(
          (s) =>
              s.id.toLowerCase() == key ||
              s.invoiceNumber.toLowerCase() == key ||
              '${s.raw['invoiceId'] ?? s.raw['saleId'] ?? ''}'
                      .toLowerCase() ==
                  key,
        )
        .firstOrNull;
    if (row == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _openSaleDetail(row);
    });
  }

  Future<void> _loadSales() async {
    final request = ++_request;
    final db = LocalDb.instance;
    final company = db.activeCompanyId;
    setState(() {
      _loading = true;
      _totalPaisa = null;
      _offline = false;
      _allSales = const [];
      _selectedIds.clear();
      _salesError = null;
    });
    try {
      final online = await _online();
      if (!mounted || request != _request) return;
      if (!online) {
        _showOffline();
        return;
      }
      final rows =
          await (widget.loadCloudSales ??
              PosDataService.instance.registerSales)();
      if (!mounted || request != _request) return;
      if (company != db.activeCompanyId) {
        throw StateError('Company changed. Refresh Sales.');
      }
      final sales = rows
          .where((row) {
            final st = '${row['status'] ?? ''}'.trim().toLowerCase();
            return !const ['cancelled', 'voided', 'held'].contains(st);
          })
          .map(_SaleRow.fromMap)
          .toList();
      final overview = SalesOverview.fromSales(
        sales.map(
          (sale) =>
              (date: sale.createdAt, amount: sale.total, units: sale.qtyTotal),
        ),
      );
      if (company.isNotEmpty) {
        try {
          await db.saveSalesOverview(overview);
        } catch (error) {
          debugPrint('Dashboard sales total could not be saved: $error');
          if (mounted) _toast('Could not save sales for offline use.');
        }
      }
      if (!mounted || request != _request || company != db.activeCompanyId) {
        return;
      }
      setState(() {
        _allSales = sales;
        _totalPaisa = overview.totalPaisa;
      });
      _openFocusedSale(sales);
      unawaited(_loadWhatsAppFlag());
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _allSales = [];
        _selectedIds.clear();
        _salesError = error is StateError
            ? error.message
            : 'Could not load cloud sales.';
      });
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  List<_SaleRow> get _selectedSales =>
      _allSales.where((s) => _selectedIds.contains(s.id)).toList();

  Future<void> _printSelected() async {
    final rows = _selectedSales;
    if (rows.isEmpty) {
      _toast('Select sales first');
      return;
    }
    await SalePrintService.instance.printSales(rows.map((s) => s.raw).toList());
  }

  List<_SaleRow> get _filtered {
    final status = _wide ? 'All' : _status;
    return _allSales.where((s) {
      if (status != 'All' && s.status != status) return false;
      if (_dateFrom != null && s.createdAt != null) {
        if (s.createdAt!.isBefore(_dateFrom!)) return false;
      }
      if (_dateTo != null && s.createdAt != null) {
        if (s.createdAt!.isAfter(_dateTo!)) return false;
      }
      if (_search.isNotEmpty) {
        final q = _search;
        final hit =
            s.invoiceNumber.toLowerCase().contains(q) ||
            s.customerName.toLowerCase().contains(q) ||
            s.displayName.toLowerCase().contains(q) ||
            s.cashierName.toLowerCase().contains(q) ||
            s.dealsSummary.toLowerCase().contains(q) ||
            s.items.any(
              (i) =>
                  i.name.toLowerCase().contains(q) ||
                  i.sku.toLowerCase().contains(q),
            );
        if (!hit) return false;
      }
      return true;
    }).toList();
  }

  bool get _wide => MediaQuery.of(context).size.width >= 900;

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = (isFrom ? _dateFrom : _dateTo) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        // Business-day start at 10:00
        _dateFrom = DateTime(
          picked.year,
          picked.month,
          picked.day,
          BusinessDay.startHour,
        );
      } else {
        // Inclusive end = next calendar day 10:00 − 1ms
        _dateTo = DateTime(
          picked.year,
          picked.month,
          picked.day,
          BusinessDay.startHour,
        ).add(const Duration(days: 1, milliseconds: -1));
      }
      _page = 1;
    });
  }

  String _fmtShortDate(DateTime? d, String placeholder) {
    if (d == null) return placeholder;
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    final hh = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd $hh:$min';
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filtered;
    final totalInvoices = visible.length;
    final grossSales = visible.fold(0.0, (s, r) => s + r.total);
    final estProfit = visible.fold(0.0, (s, r) => s + r.profit);
    final creditSales = visible
        .where((r) => r.isCredit)
        .fold(0.0, (s, r) => s + r.creditDue);

    final byUser = <String, _CashierStat>{};
    for (final s in visible) {
      final stat = byUser.putIfAbsent(
        s.cashierName,
        () => _CashierStat(s.cashierName),
      );
      stat.count += 1;
      stat.total += s.total;
      if (s.isCredit) stat.credit += s.creditDue;
    }
    final cashiers = byUser.values.toList()
      ..sort((a, b) => b.total.compareTo(a.total));

    if (!_wide) {
      return _mobileList(visible, grossSales, estProfit, creditSales, cashiers);
    }
    final pages = (totalInvoices / _pageSize).ceil().clamp(1, 9999);
    final currentPage = _page.clamp(1, pages);
    final start = (currentPage - 1) * _pageSize;
    final end = (start + _pageSize).clamp(0, totalInvoices);
    final pageRows = visible.sublist(start, end);

    final content = ListView(
      padding: EdgeInsets.all(_wide ? 20 : 14),
      children: [
        // Header
        const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Sales register',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: SalesColors.ink,
              ),
            ),
            SizedBox(height: 2),
            Text(
              'Cloud sales for the active company',
              style: TextStyle(fontSize: 12.5, color: SalesColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (AuthController.instance.canViewPosPage(PosPagePermissions.estimates))
              OutlinedButton.icon(
                onPressed: _openEstimates,
                icon: const Icon(Icons.request_quote_outlined),
                label: const Text('Estimates'),
              ),
            OutlinedButton.icon(
              key: const Key('sales-print'),
              onPressed: _printSelected,
              icon: const Icon(Icons.print_rounded, size: 17),
              label: const Text('Print'),
            ),
            OutlinedButton.icon(
              onPressed: () => _shareSales(_selectedSales),
              icon: const Icon(Icons.share_outlined, size: 17),
              label: const Text('Share invoice'),
            ),
            if (_whatsAppOn)
              FilledButton.icon(
                key: const Key('sales-whatsapp'),
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF128C7E),
                ),
                onPressed: () => _shareSales(_selectedSales, whatsapp: true),
                icon: const Icon(Icons.chat_rounded, size: 17),
                label: const Text('WhatsApp'),
              ),
            OutlinedButton.icon(
              onPressed: _openBin,
              icon: const Icon(Icons.delete_outline, size: 17),
              label: const Text('Bin'),
            ),
            OutlinedButton.icon(
              onPressed: _loading ? null : _loadSales,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 17),
              label: Text(_loading ? 'Loading…' : 'Refresh'),
              style: OutlinedButton.styleFrom(
                foregroundColor: SalesColors.brand,
                side: const BorderSide(color: SalesColors.line),
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        if (_hasTotal) ...[
          SalesTotal(paisa: _totalPaisa),
          const SizedBox(height: 12),
        ],
        // 5 KPI cards (Invoices, Gross sales, Est. profit, Credit sales, Cashiers)
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 900 ? 5 : (c.maxWidth >= 520 ? 3 : 2);
            const gap = 10.0;
            final w = (c.maxWidth - gap * (cols - 1)) / cols;
            final kpis = [
              ('Invoices', '$totalInvoices', SalesColors.ink),
              ('Filtered sales', _pkr(grossSales), SalesColors.brand),
              (
                'Est. profit',
                _pkr(estProfit),
                estProfit >= 0 ? SalesColors.green : SalesColors.red,
              ),
              ('Credit sales', _pkr(creditSales), SalesColors.orange),
              ('Cashiers', '${cashiers.length}', SalesColors.purple),
            ];
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final k in kpis)
                  SizedBox(width: w, child: _kpiCard(k.$1, k.$2, k.$3)),
              ],
            );
          },
        ),
        const SizedBox(height: 14),

        // Toolbar + Table / Cards panel
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SalesColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Toolbar
              Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: _wide ? 280 : double.infinity,
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: _fieldDeco(
                        hint: 'Search invoice, customer, item, SKU or deal…',
                        icon: Icons.search_rounded,
                      ),
                      onChanged: (v) => setState(() {
                        _search = v.trim().toLowerCase();
                        _page = 1;
                      }),
                    ),
                  ),
                  _dateChip(
                    label: 'Today 10→10',
                    onTap: () => setState(() {
                      final now = DateTime.now();
                      _dateFrom = BusinessDay.periodStart(now);
                      _dateTo = BusinessDay.periodEnd(
                        now,
                      ).subtract(const Duration(milliseconds: 1));
                      _page = 1;
                    }),
                  ),
                  _dateChip(
                    label: _fmtShortDate(_dateFrom, 'From 10:00'),
                    onTap: () => _pickDate(isFrom: true),
                  ),
                  const Text('–', style: TextStyle(color: SalesColors.muted)),
                  _dateChip(
                    label: _fmtShortDate(_dateTo, 'To 10:00'),
                    onTap: () => _pickDate(isFrom: false),
                  ),
                  if (_dateFrom != null || _dateTo != null)
                    TextButton(
                      onPressed: () => setState(() {
                        _dateFrom = null;
                        _dateTo = null;
                        _page = 1;
                      }),
                      child: const Text('All dates'),
                    ),
                  SizedBox(
                    width: 135,
                    child: DropdownButtonFormField<int>(
                      initialValue: _pageSize,
                      isDense: true,
                      isExpanded: true,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: SalesColors.bg,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: SalesColors.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: SalesColors.line),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: 10, child: Text('10 / page')),
                        DropdownMenuItem(value: 25, child: Text('25 / page')),
                        DropdownMenuItem(value: 50, child: Text('50 / page')),
                        DropdownMenuItem(value: 100, child: Text('100 / page')),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _pageSize = v;
                            _page = 1;
                          });
                        }
                      },
                    ),
                  ),
                  FilterChip(
                    label: Text('Select all (${_selectedIds.length})'),
                    selected:
                        visible.isNotEmpty &&
                        visible.every((s) => _selectedIds.contains(s.id)),
                    onSelected: (v) => _toggleSelectAllVisible(visible, v),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_salesError != null)
                Center(child: Text(_salesError!))
              else if (pageRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Center(
                    child: Text(
                      'No POS sales found for this filter.',
                      style: TextStyle(color: SalesColors.muted, fontSize: 13),
                    ),
                  ),
                )
              else
                _desktopTable(pageRows, visible),
              if (visible.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  runSpacing: 8,
                  children: [
                    Text(
                      'Showing ${start + 1} to $end of $totalInvoices entries',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: SalesColors.muted,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        OutlinedButton(
                          onPressed: currentPage <= 1
                              ? null
                              : () => setState(() => _page = currentPage - 1),
                          child: const Text('Previous'),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'Page $currentPage / $pages',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        OutlinedButton(
                          onPressed: currentPage >= pages
                              ? null
                              : () => setState(() => _page = currentPage + 1),
                          child: const Text('Next'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // By cashier panel
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SalesColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'By cashier',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: SalesColors.ink,
                ),
              ),
              const SizedBox(height: 10),
              if (cashiers.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Center(
                    child: Text(
                      'No cashier sales yet.',
                      style: TextStyle(color: SalesColors.muted, fontSize: 13),
                    ),
                  ),
                )
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    headingRowHeight: 38,
                    dataRowMinHeight: 40,
                    dataRowMaxHeight: 44,
                    columns: const [
                      DataColumn(label: Text('Cashier')),
                      DataColumn(label: Text('Sales'), numeric: true),
                      DataColumn(label: Text('Total'), numeric: true),
                      DataColumn(label: Text('Credit'), numeric: true),
                    ],
                    rows: [
                      for (final c in cashiers)
                        DataRow(
                          cells: [
                            DataCell(
                              Text(
                                c.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            DataCell(Text('${c.count}')),
                            DataCell(
                              Text(
                                _pkr(c.total),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            DataCell(Text(_pkr(c.credit))),
                          ],
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(color: SalesColors.bg, child: content);
    }
    return Scaffold(
      backgroundColor: SalesColors.bg,
      appBar: AppBar(
        backgroundColor: SalesColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Sales register'),
      ),
      body: content,
    );
  }

  Widget _kpiCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: SalesColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: SalesColors.muted,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dateChip({required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: SalesColors.pillBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: SalesColors.line),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              size: 14,
              color: SalesColors.ink,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: SalesColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSaleSelected(String id, bool? selected) {
    setState(() {
      if (selected == true) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleSelectAllVisible(List<_SaleRow> allVisible, bool? selected) {
    setState(() {
      if (selected == true) {
        for (final s in allVisible) {
          _selectedIds.add(s.id);
        }
      } else {
        for (final s in allVisible) {
          _selectedIds.remove(s.id);
        }
      }
    });
  }

  Widget _desktopTable(List<_SaleRow> pageRows, List<_SaleRow> allVisible) {
    final pageQty = pageRows.fold(0.0, (n, s) => n + s.qtyTotal);
    final pageDisc = pageRows.fold(0.0, (n, s) => n + s.discount);
    final pageTax = pageRows.fold(0.0, (n, s) => n + s.tax);
    final pageTotal = pageRows.fold(0.0, (n, s) => n + s.total);
    final pageProfit = pageRows.fold(0.0, (n, s) => n + s.profit);

    final grandQty = allVisible.fold(0.0, (n, s) => n + s.qtyTotal);
    final grandDisc = allVisible.fold(0.0, (n, s) => n + s.discount);
    final grandTax = allVisible.fold(0.0, (n, s) => n + s.tax);
    final grandTotal = allVisible.fold(0.0, (n, s) => n + s.total);
    final grandProfit = allVisible.fold(0.0, (n, s) => n + s.profit);

    final selectedVisible = allVisible
        .where((s) => _selectedIds.contains(s.id))
        .length;
    final bool? headerSelectValue = allVisible.isEmpty
        ? false
        : (selectedVisible == allVisible.length
              ? true
              : (selectedVisible == 0 ? false : null));

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(SalesColors.bg),
        // Custom checkbox column — header selects all invoices; does not open detail.
        showCheckboxColumn: false,
        columns: [
          DataColumn(
            label: Checkbox(
              tristate: true,
              value: headerSelectValue,
              onChanged: allVisible.isEmpty
                  ? null
                  : (v) => _toggleSelectAllVisible(allVisible, v == true),
            ),
          ),
          const DataColumn(label: Text('Invoice')),
          const DataColumn(label: Text('Date')),
          const DataColumn(label: Text('Customer')),
          const DataColumn(label: Text('Items')),
          const DataColumn(label: Text('Qty'), numeric: true),
          const DataColumn(label: Text('Discount'), numeric: true),
          const DataColumn(label: Text('Tax'), numeric: true),
          const DataColumn(label: Text('Total'), numeric: true),
          const DataColumn(label: Text('Est. profit'), numeric: true),
          const DataColumn(label: Text('Payment')),
          const DataColumn(label: Text('Cashier')),
        ],
        rows: [
          for (final s in pageRows)
            DataRow(
              selected: _selectedIds.contains(s.id),
              cells: [
                DataCell(
                  Checkbox(
                    value: _selectedIds.contains(s.id),
                    onChanged: (v) => _toggleSaleSelected(s.id, v),
                  ),
                ),
                DataCell(
                  Text(
                    s.invoiceNumber,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: SalesColors.brand,
                    ),
                  ),
                  onTap: () => _editSale(s),
                ),
                DataCell(
                  Text(s.dateFormatted, style: const TextStyle(fontSize: 12)),
                  onTap: () => _editSale(s),
                ),
                DataCell(Text(s.customerName), onTap: () => _editSale(s)),
                DataCell(
                  SizedBox(
                    width: 150,
                    child: Text(
                      s.itemsSummary,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  onTap: () => _editSale(s),
                ),
                DataCell(Text(s.qtyTotal.toStringAsFixed(0))),
                DataCell(Text(s.discount > 0 ? '-${_pkr(s.discount)}' : '—')),
                DataCell(Text(s.tax > 0 ? _pkr(s.tax) : '—')),
                DataCell(
                  Text(
                    _pkr(s.total),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                DataCell(
                  Text(
                    _pkr(s.profit),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: s.profit >= 0
                          ? SalesColors.green
                          : SalesColors.red,
                    ),
                  ),
                ),
                DataCell(Text(s.paymentLabel)),
                DataCell(Text(s.cashierName)),
              ],
            ),
          DataRow(
            color: WidgetStateProperty.all(SalesColors.bg),
            cells: [
              const DataCell(SizedBox.shrink()),
              const DataCell(
                Text(
                  'Page total',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const DataCell(Text('')),
              const DataCell(Text('')),
              const DataCell(Text('')),
              DataCell(
                Text(
                  pageQty.toStringAsFixed(0),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              DataCell(Text(_pkr(pageDisc))),
              DataCell(Text(_pkr(pageTax))),
              DataCell(
                Text(
                  _pkr(pageTotal),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              DataCell(
                Text(
                  _pkr(pageProfit),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const DataCell(Text('')),
              const DataCell(Text('')),
            ],
          ),
          DataRow(
            color: WidgetStateProperty.all(const Color(0xFFEFF6FF)),
            cells: [
              const DataCell(SizedBox.shrink()),
              DataCell(
                Text(
                  'Grand total (${allVisible.length})',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const DataCell(Text('')),
              const DataCell(Text('')),
              const DataCell(Text('')),
              DataCell(
                Text(
                  grandQty.toStringAsFixed(0),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              DataCell(Text(_pkr(grandDisc))),
              DataCell(Text(_pkr(grandTax))),
              DataCell(
                Text(
                  _pkr(grandTotal),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              DataCell(
                Text(
                  _pkr(grandProfit),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const DataCell(Text('')),
              const DataCell(Text('')),
            ],
          ),
        ],
      ),
    );
  }

  static const _ink = Color(0xff393c50);
  static const _hint = Color(0xff797f95);
  static final _money = NumberFormat("'Rs '#,##0.00", 'en_US');
  static final _day = DateFormat('d MMM, yy', 'en_US');
  bool _searching = false;
  String _status = 'All';
  String _period = 'Today';

  Future<void> _chooseFilter(bool dates) async {
    final options = dates
        ? ['Today', 'Yesterday', 'All dates', 'Custom range']
        : ['All', 'Paid', 'Unpaid'];
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dates ? 'Sale date' : 'Payment status',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (dates)
                const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text('Business days start at 10 AM'),
                ),
              for (final option in options)
                ListTile(
                  title: Text(option),
                  selected: option == (dates ? _period : _status),
                  trailing: option == (dates ? _period : _status)
                      ? const Icon(Icons.check_circle)
                      : null,
                  onTap: () => Navigator.pop(ctx, option),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null) return;
    DateTime? from, to;
    if (dates && choice == 'Custom range') {
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035, 12, 31),
      );
      if (!mounted || range == null) return;
      DateTime boundary(DateTime d, int offset) =>
          DateTime(d.year, d.month, d.day + offset, BusinessDay.startHour);
      from = boundary(range.start, 0);
      to = boundary(range.end, 1);
    } else if (dates && choice != 'All dates') {
      from = choice == 'Today'
          ? BusinessDay.periodStart()
          : BusinessDay.previousPeriodStart();
      to = BusinessDay.periodEnd(from);
    }
    setState(() {
      if (dates) {
        _period = choice;
        _dateFrom = from;
        _dateTo = to?.subtract(const Duration(microseconds: 1));
      } else {
        _status = choice;
      }
      _selectedIds.clear();
      _page = 1;
    });
  }

  bool _sharingSales = false;

  Future<void> _openEstimates() async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => const OrderDocumentsScreen(kind: OrderDocumentKind.estimate)));
    if (mounted) await _loadSales();
  }

  Widget _previewButton(_SaleRow row) => IconButton(
    tooltip: 'Preview invoice',
    icon: const Icon(Icons.visibility_outlined),
    onPressed: () => DocumentPreviewScreen.open(
      context,
      reference: row.invoiceNumber,
      partyName: row.customerName,
      loadPdf: () {
        final service = SalePrintService.instance;
        return service.buildNewSaleInvoice(service.saleFromMap(row.raw));
      },
    ),
  );

  Future<void> _shareSales(
    List<_SaleRow> rows, {
    bool register = false,
    bool whatsapp = false,
  }) async {
    if (_sharingSales) return;
    if (rows.isEmpty) {
      _toast('Select sales first');
      return;
    }
    final format = await pickShareFormat(
      context,
      title: whatsapp
          ? 'Send on WhatsApp'
          : register
          ? 'Share sales list'
          : 'Share invoice',
    );
    if (!mounted || format == null) return;
    _sharingSales = true;
    final parties = rows.map((row) => row.displayName).toSet();
    final partyName = parties.length == 1 ? parties.single : null;
    final box = context.findRenderObject() as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    try {
      if (register) {
        final doc = await salePdfDocument();
        final branding = await SaleBranding.load();
        doc.addPage(
          pw.MultiPage(
            maxPages: rows.length + 2,
            header: (_) => branding.header(),
            build: (_) => [
              pw.Header(text: 'Sale list'),
              pw.Text(
                'Total Sale   ${_money.format(rows.fold<double>(0, (n, s) => n + s.total))}',
              ),
              pw.SizedBox(height: 14),
              pw.TableHelper.fromTextArray(
                headers: [
                  'Invoice',
                  'Date',
                  'Customer',
                  'Status',
                  'Amount',
                  'Balance',
                ],
                data: [
                  for (final s in rows)
                    [
                      s.invoiceNumber,
                      s.shortDate,
                      s.displayName,
                      s.status,
                      _money.format(s.total),
                      _money.format(s.balance),
                    ],
                ],
                cellStyle: const pw.TextStyle(fontSize: 9),
                headerStyle: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        );
        final bytes = await doc.save();
        if (mounted) {
          await InvoiceShareService.share(
            bytes,
            'Sale-list',
            origin,
            partyName: partyName ?? 'Multiple Customers',
            documentType: 'Sales Register',
            format: format,
          );
        }
      } else {
        final service = SalePrintService.instance;
        final invoices = rows
            .map((row) => service.saleFromMap(row.raw))
            .toList();
        final bytes = await service.buildInvoices(invoices);
        if (!mounted) return;
        // A batch can contain different customers. Always let the user pick its recipient.
        final single = invoices.length == 1 ? invoices.single : null;
        final phone = whatsapp ? (single?.customerPhone ?? '') : null;
        await InvoiceShareService.share(
          bytes,
          single?.invoiceNumber ?? 'Sales-${invoices.length}',
          origin,
          partyName: partyName ?? 'Multiple Customers',
          whatsappPhone: phone,
          format: format,
        );
      }
    } catch (e) {
      if (mounted) _toast('Unable to share. Please try again.');
    } finally {
      _sharingSales = false;
    }
  }

  Future<void> _addSale() async {
    if (!AuthController.instance.canViewNavIndex(1)) {
      _toast('You do not have permission for New Sale');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const SellScreen(embedded: false)),
    );
    if (mounted) await _loadSales();
  }

  Widget _mobileList(
    List<_SaleRow> rows,
    double gross,
    double profit,
    double credit,
    List<_CashierStat> cashiers,
  ) {
    final selecting = _selectedIds.isNotEmpty;
    void search(String value) => setState(() {
      _search = value.trim().toLowerCase();
      _selectedIds.clear();
    });
    void summary() => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text('${rows.length} invoices'),
              trailing: Text(_money.format(gross)),
            ),
            ListTile(
              title: const Text('Estimated profit'),
              trailing: Text(_money.format(profit)),
            ),
            ListTile(
              title: const Text('Credit due'),
              trailing: Text(_money.format(credit)),
            ),
            const Divider(),
            for (final c in cashiers)
              ListTile(
                title: Text(c.name),
                subtitle: Text(
                  '${c.count} sales · Credit ${_money.format(c.credit)}',
                ),
                trailing: Text(_money.format(c.total)),
              ),
          ],
        ),
      ),
    );
    Widget filter(IconData icon, String name, bool dates) => TextButton.icon(
      style: TextButton.styleFrom(
        backgroundColor: const Color(0xffedf6ff),
        foregroundColor: const Color(0xff146bb5),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        minimumSize: const Size(0, 32),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
      onPressed: () => _chooseFilter(dates),
      icon: Icon(icon, size: 15),
      label: Text(name),
    );
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: selecting
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(_selectedIds.clear),
              )
            : BackButton(onPressed: widget.onBack),
        title: selecting
            ? Text(
                '${_selectedIds.length} selected',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16),
              )
            : _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: search,
                decoration: const InputDecoration(
                  hintText: 'Invoice, customer or item',
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Sale list',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
        actions: selecting
            ? [
                IconButton(
                  tooltip: 'Select all',
                  onPressed: () => _toggleSelectAllVisible(rows, true),
                  icon: const Icon(Icons.select_all),
                ),
                IconButton(
                  tooltip: 'Print selected',
                  onPressed: _printSelected,
                  icon: const Icon(Icons.print_outlined),
                ),
                IconButton(
                  tooltip: 'Share selected invoices',
                  onPressed: () => _shareSales(_selectedSales),
                  icon: const Icon(Icons.share_outlined),
                ),
                if (_whatsAppOn)
                  IconButton(
                    tooltip: 'WhatsApp',
                    onPressed: () =>
                        _shareSales(_selectedSales, whatsapp: true),
                    icon: const Icon(Icons.chat_outlined),
                  ),
              ]
            : [
                if (AuthController.instance.canViewPosPage(PosPagePermissions.estimates))
                  IconButton(
                    tooltip: 'Estimates',
                    icon: const Icon(Icons.request_quote_outlined),
                    onPressed: _openEstimates,
                  ),
                IconButton(
                  tooltip: 'Sales Bin',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _openBin,
                ),
                IconButton(
                  tooltip: _searching ? 'Close search' : 'Search',
                  icon: Icon(
                    _searching ? Icons.close : Icons.search,
                    color: _hint,
                  ),
                  onPressed: () {
                    _searchCtrl.clear();
                    search('');
                    setState(() => _searching = !_searching);
                  },
                ),
                IconButton(
                  tooltip: 'Share sales list',
                  onPressed: rows.isEmpty
                      ? null
                      : () => _shareSales(rows, register: true),
                  icon: const Icon(
                    Icons.picture_as_pdf,
                    color: Color(0xffdd493f),
                  ),
                ),
              ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          selecting || MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              backgroundColor: const Color(0xffed1539),
              foregroundColor: Colors.white,
              onPressed: _addSale,
              icon: const Icon(Icons.add),
              label: const Text(
                'Add Sale',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xff89c8ff), Color(0xffe5f3ff)],
            stops: [0, .12],
          ),
        ),
        child: RefreshIndicator(
          onRefresh: _loadSales,
          child: ListView.builder(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(9, 12, 9, 100),
            itemCount: rows.isEmpty || _loading ? 2 : rows.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_hasTotal) SalesTotal(paisa: _totalPaisa),
                    _panel(
                      InkWell(
                        onTap: summary,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Wrap(
                                spacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                alignment: WrapAlignment.spaceBetween,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Filtered sales',
                                        style: TextStyle(
                                          color: _hint,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        _money.format(gross),
                                        style: const TextStyle(
                                          color: _ink,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 6,
                                    children: [
                                      filter(
                                        Icons.calendar_today_outlined,
                                        _period == 'Custom range'
                                            ? 'Dates'
                                            : _period,
                                        true,
                                      ),
                                      filter(
                                        Icons.tune,
                                        _status == 'All' ? 'Status' : _status,
                                        false,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              if (_period == 'Custom range')
                                Text(
                                  '${_day.format(_dateFrom!)} – ${_day.format(BusinessDay.periodStart(_dateTo!))}',
                                  style: const TextStyle(
                                    color: _hint,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              }
              if (_loading) {
                return const Center(child: CircularProgressIndicator());
              }
              if (rows.isEmpty) {
                return Center(
                  child: Text(_salesError ?? 'No sales match these filters.'),
                );
              }
              return _mobileSaleCard(rows[i - 1]);
            },
          ),
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Card(
    margin: const EdgeInsets.only(bottom: 11),
    color: Colors.white,
    surfaceTintColor: Colors.white,
    shadowColor: Colors.black38,
    elevation: 3,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    child: child,
  );

  Widget _mobileSaleCard(_SaleRow s) {
    final paid = s.status == 'Paid';
    final selected = _selectedIds.contains(s.id);
    void toggle() => _toggleSaleSelected(s.id, !selected);
    const muted = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      InkWell(
        onLongPress: toggle,
        onTap: _selectedIds.isEmpty ? () => _editSale(s) : toggle,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 10, 0, 0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Row(
                  children: [
                    if (selected)
                      const Icon(
                        Icons.check_circle,
                        color: Colors.blue,
                        size: 19,
                      ),
                    Expanded(
                      flex: 3,
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              s.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: _ink, fontSize: 15),
                            ),
                          ),
                          const SizedBox(width: 5),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: paid
                                  ? const Color(0xffd2f3ea)
                                  : const Color(0xfffff2dc),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              child: Text(
                                s.status.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: paid
                                      ? const Color(0xff008c69)
                                      : const Color(0xffbc7000),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        s.invoiceNumber,
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _money.format(s.total),
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(s.shortDate, style: muted),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              IconTheme(
                data: const IconThemeData(color: _hint, size: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Balance: ${_money.format(s.balance)}',
                        style: muted,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Print',
                      onPressed: () async {
                        try {
                          await SalePrintService.instance.printSale(s.raw);
                        } catch (_) {
                          if (mounted) _toast('Unable to print sale');
                        }
                      },
                      icon: const Icon(Icons.print_outlined),
                    ),
                    _previewButton(s),
                    IconButton(
                      tooltip: 'Share invoice',
                      onPressed: () => _shareSales([s]),
                      icon: const Icon(Icons.shortcut),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (action) {
                        if (action == 'details') _openSaleDetail(s);
                        if (action == 'delete') _deleteSale(s);
                        if (action == 'select') toggle();
                        if (action == 'chat') _shareSales([s], whatsapp: true);
                      },
                      itemBuilder: (_) => [
                        const PopupMenuItem(
                          value: 'details',
                          child: Text('Sale details'),
                        ),
                        if (AuthController.instance.isManagerUser())
                          const PopupMenuItem(value:'delete',child:Text('Delete sale')),
                        PopupMenuItem(
                          value: 'select',
                          child: Text(selected ? 'Deselect' : 'Select'),
                        ),
                        if (_whatsAppOn)
                          const PopupMenuItem(
                            value: 'chat',
                            child: Text('WhatsApp'),
                          ),
                      ],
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

  Future<void> _deleteSale(_SaleRow sale,{BuildContext? sheet}) async {
    final ok=await showDialog<bool>(context:sheet ?? context,builder:(d)=>AlertDialog(
      title:const Text('Delete sale?'),
      content:Text('Move invoice ${sale.invoiceNumber} to the company Bin?'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(d,false),child:const Text('Cancel')),
        TextButton(onPressed:()=>Navigator.pop(d,true),child:const Text('Delete')),
      ],
    ));
    if (ok!=true || !mounted) return;
    try {
      final result=await PosDataService.instance.deleteSale(sale.id);
      if(!mounted) return;
      if(!result.success) { _toast(result.message); return; }
      if(sheet!=null && sheet.mounted) Navigator.pop(sheet);
      _toast('Sale moved to Bin');
      await _loadSales();
    } catch(e) { if(mounted) _toast(e.toString()); }
  }

  Future<void> _editSale(_SaleRow sale) async {
    if (!AuthController.instance.canViewNavIndex(1) ||
        sale.items.isEmpty ||
        sale.payments.where((p) => p.method.toLowerCase() != 'credit').length >
            2 ||
        sale.raw['invoiceId'] != null ||
        sale.raw['orderId'] != null ||
        [
          'cancelled',
          'returned',
          'voided',
        ].contains('${sale.raw['status']}'.toLowerCase())) {
      _openSaleDetail(sale);
      return;
    }
    if (sale.raw['syncStatus'] == 'synced' &&
        !AuthController.instance.isManagerUser()) {
      _toast('Only managers or admins can edit synced sales.');
      _openSaleDetail(sale);
      return;
    }
    final original = await PosDataService.instance.versionedSale(sale.raw);
    if (!mounted) return;
    if (original == null) {
      _toast('Cannot open this invoice for editing. Refresh from cloud.');
      return;
    }
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SellScreen(embedded: false, editSale: original),
      ),
    );
    if (!mounted) return;
    if (changed == true) {
      await _loadSales();
      if (mounted) _toast('Sale updated');
    }
  }

  Future<void> _openBin() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PosBinScreen(kind: 'sales')),
    );
    if (mounted) await _loadSales();
  }

  void _openSaleDetail(_SaleRow s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.88,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: SalesColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Sale details',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${s.itemsSummary} · ${s.paymentLabel}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: SalesColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const Divider(color: SalesColors.line),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  _metaItem('Invoice', s.invoiceNumber),
                  _metaItem('Date', s.dateFormatted),
                  _metaItem('Cashier', s.cashierName),
                  _metaItem('Customer', s.customerName),
                  _metaItem('Payment', s.paymentLabel),
                  _metaItem('Total', _pkr(s.total)),
                  if (s.deals.isNotEmpty) _metaItem('Deals', s.dealsSummary),
                ],
              ),
              const SizedBox(height: 14),
              const Text(
                'Line items',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: DataTable(
                  headingRowHeight: 36,
                  dataRowMinHeight: 36,
                  dataRowMaxHeight: 42,
                  columns: const [
                    DataColumn(label: Text('Item')),
                    DataColumn(label: Text('Stock code')),
                    DataColumn(label: Text('Qty'), numeric: true),
                    DataColumn(label: Text('Price'), numeric: true),
                    DataColumn(label: Text('Cost'), numeric: true),
                    DataColumn(label: Text('Profit'), numeric: true),
                    DataColumn(label: Text('Total'), numeric: true),
                  ],
                  rows: [
                    for (final item in s.items)
                      DataRow(
                        cells: [
                          DataCell(Text(item.name)),
                          DataCell(Text(item.sku.isEmpty ? '—' : item.sku)),
                          DataCell(
                            Text(
                              '${item.qty % 1 == 0 ? item.qty.toStringAsFixed(0) : item.qty} ${item.unitName}'
                                  .trim(),
                            ),
                          ),
                          DataCell(Text(_pkr(item.unitPrice))),
                          DataCell(Text(_pkr(item.costPrice))),
                          DataCell(Text(_pkr(item.profit))),
                          DataCell(
                            Text(
                              _pkr(item.lineTotal),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    DataRow(
                      color: WidgetStateProperty.all(SalesColors.bg),
                      cells: [
                        const DataCell(
                          Text(
                            'Sale totals',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        const DataCell(Text('')),
                        DataCell(Text(s.qtyTotal.toStringAsFixed(0))),
                        const DataCell(Text('')),
                        DataCell(Text(_pkr(s.costTotal))),
                        DataCell(
                          Text(
                            _pkr(s.profit),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        DataCell(
                          Text(
                            _pkr(s.total),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Payments',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              if (s.payments.isEmpty)
                Text(
                  '${s.paymentLabel}: ${_pkr(s.total)}',
                  style: const TextStyle(fontSize: 13),
                )
              else
                for (final p in s.payments)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(p.method, style: const TextStyle(fontSize: 13)),
                        Text(
                          _pkr(p.amount),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          SalePrintService.instance.printSale(s.raw),
                      icon: const Icon(Icons.print_rounded, size: 17),
                      label: const Text('Print'),
                    ),
                  ),
                  _previewButton(s),
                  IconButton(
                    tooltip: 'Share invoice',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => _shareSales([s]),
                  ),
                  if (_whatsAppOn) ...[
                    const SizedBox(width: 4),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF128C7E),
                        ),
                        onPressed: () => _shareSales([s], whatsapp: true),
                        icon: const Icon(Icons.chat_rounded, size: 17),
                        label: const Text('WhatsApp'),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: AuthController.instance.isManagerUser() ? () => _deleteSale(s,sheet:ctx) : null,
                      icon: const Icon(Icons.delete_outline_rounded, size: 17),
                      label: const Text('Delete'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: SalesColors.red,
                        side: const BorderSide(color: SalesColors.red),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SalesColors.brand,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Close'),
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

  Widget _metaItem(String label, String val) {
    return SizedBox(
      width: 150,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: SalesColors.muted),
          ),
          Text(
            val,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: SalesColors.ink,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: SalesColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 19, color: SalesColors.muted),
      filled: true,
      fillColor: SalesColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.brand),
      ),
    );
  }
}
