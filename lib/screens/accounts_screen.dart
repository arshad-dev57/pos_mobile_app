import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/utils/business_day.dart';
import 'package:bisonstechs_pos_mobile/screens/notifications_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/report_export_service.dart';
import 'package:bisonstechs_pos_mobile/services/stock_alert_service.dart';
import 'package:flutter/material.dart';

class AccColors {
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const pillBg = Color(0xFFF1F1F4);
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);

  // Pastel palette matching screenshot
  static const pastelBlue = Color(0xFFBCE3F7);
  static const pastelYellow = Color(0xFFFDF196);
  static const pastelGreen = Color(0xFFC9F2A8);
  static const pastelPurple = Color(0xFFC5B9F5);
  static const pastelCoral = Color(0xFFF9B994);

  static const ringPalette = [
    pastelCoral,
    pastelBlue,
    pastelYellow,
    pastelGreen,
    pastelPurple,
  ];
}

String _pkr(double v) {
  final neg = v < 0;
  final abs = v.abs();
  final fixed = abs.toStringAsFixed(2);
  final parts = fixed.split('.');
  final buf = StringBuffer();
  final intPart = parts[0];
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}PKR $buf.${parts[1]}';
}

String _dateStr(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${m[d.month - 1]} ${d.day.toString().padLeft(2, '0')}, ${d.year}';
}

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

class AccEntry {
  final DateTime date;
  final String voucher;
  final String particular;
  final String type; // sale | expense | income | cash_bank | supplier_payment | customer_payment
  final String account; // Cash | Bank | Sales | Expense | Receivable | Payable
  final String method;
  final String category;
  final double debit;
  final double credit;
  final String party;

  const AccEntry({
    required this.date,
    required this.voucher,
    required this.particular,
    required this.type,
    required this.account,
    required this.method,
    this.category = 'General',
    this.debit = 0,
    this.credit = 0,
    this.party = '',
  });

  double get amount => debit > 0 ? debit : credit;
  bool get isIncome =>
      type == 'income' ||
      type == 'sale' ||
      type == 'customer_payment' ||
      type == 'receivable' ||
      (debit > 0 && credit == 0);

  String get displayName =>
      party.trim().isNotEmpty ? party.trim() : particular.trim();
}

class _ClosingRecord {
  final DateTime date;
  final double expectedCash;
  final double actualCash;
  final double variance;
  final String notes;

  const _ClosingRecord({
    required this.date,
    required this.expectedCash,
    required this.actualCash,
    required this.variance,
    this.notes = '',
  });
}

class _ShiftRecord {
  final String id;
  final String cashier;
  final String terminal;
  final String status;
  final double openingCash;
  final double? expectedCash;
  final double? actualCash;
  final double? difference;
  final int salesCount;
  final DateTime openedAt;
  final DateTime? closedAt;

  const _ShiftRecord({
    required this.id,
    required this.cashier,
    required this.terminal,
    required this.status,
    required this.openingCash,
    this.expectedCash,
    this.actualCash,
    this.difference,
    this.salesCount = 0,
    required this.openedAt,
    this.closedAt,
  });
}

String _timeStr(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '${m[d.month - 1]} ${d.day}, $hh:$mm $ap';
}

class _CategorySummary {
  final String name;
  final String methods;
  final double amount;
  final Color color;
  final IconData icon;

  const _CategorySummary({
    required this.name,
    required this.methods,
    required this.amount,
    required this.color,
    required this.icon,
  });
}

// ── Accounts Module Screen ──────────────────────────────────────────────
class AccountsModuleScreen extends StatefulWidget {
  const AccountsModuleScreen({super.key});

  @override
  State<AccountsModuleScreen> createState() => _AccountsModuleScreenState();
}

class _AccountsModuleScreenState extends State<AccountsModuleScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tab = 0; // 0: Home, 1: Search, 2: Analytics, 3: Books
  int _homeKind = 0; // 0: Expenses, 1: Income
  int _selectedMonth = DateTime.now().month;
  double _openingBalance = 0;

  // Search & Filter state
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _searchPeriod = 'month'; // week | month | year
  String _filterCategory = 'All';
  DateTime? _filterFrom;
  DateTime? _filterTo;
  RangeValues _filterAmountRange = const RangeValues(0, 100000);

  // Books sub-pages: daybook | cashbook | bankbook | ledgers | cash | expenses | receivables | payables | closing | sales | shifts
  String _bookTab = 'daybook';
  String _ledgerKind = 'cash'; // cash | bank | customer | supplier
  String _selectedCustomerId = '';
  String _selectedSupplierName = '';
  DateTime _rangeFrom = BusinessDay.periodStart();
  DateTime _rangeTo =
      BusinessDay.periodEnd().subtract(const Duration(milliseconds: 1));
  String _reportType = 'profit';
  final _actualCashCtrl = TextEditingController();
  final _closingNotesCtrl = TextEditingController();

  bool _loading = false;
  bool _exporting = false;
  final List<AccEntry> _entries = [];
  final List<_ClosingRecord> _closings = [];
  final List<_ShiftRecord> _shifts = [];
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _suppliers = [];

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _actualCashCtrl.dispose();
    _closingNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAccounts() async {
    setState(() => _loading = true);
    try {
      final token = AuthController.instance.session?.accessToken ?? '';
      if (token.isNotEmpty) {
        final res = await PosApiService.instance.getSyncedPosAccounts(token);
        if (res.success && res.data is List && mounted) {
          final rows = (res.data as List).whereType<Map>().toList();
          if (rows.isNotEmpty) {
            await LocalDb.instance.saveAccountsLedger(
              rows.map((e) => Map<String, dynamic>.from(e)).toList(),
            );
          }
        }
      }
      final cached = await LocalDb.instance.getAccountsLedger();
      final custs = await PosDataService.instance.loadCustomers();
      final supps = await PosDataService.instance.loadSuppliers();
      final sales =
          await PosDataService.instance.loadSales(syncRemote: true);
      final shiftRows =
          await PosDataService.instance.loadShiftHistory(limit: 100);
      if (!mounted) return;
      setState(() {
        _customers = custs;
        _suppliers = supps;
        if (_selectedCustomerId.isEmpty && custs.isNotEmpty) {
          _selectedCustomerId = (custs.first['id'] ?? custs.first['_id'] ?? '').toString();
        }
        if (_selectedSupplierName.isEmpty && supps.isNotEmpty) {
          _selectedSupplierName = (supps.first['name'] ?? '').toString();
        }
        _entries
          ..clear()
          ..addAll(cached.map((e) {
            final type = (e['type'] ?? 'expense').toString();
            final cat = (e['category'] ??
                    (type == 'sale'
                        ? 'Sales'
                        : type == 'income'
                            ? 'Income'
                            : type == 'cash_bank'
                                ? 'Transfer'
                                : type == 'supplier_payment' ||
                                        type == 'payable'
                                    ? 'Payables'
                                    : type == 'customer_payment' ||
                                            type == 'receivable'
                                        ? 'Receivables'
                                        : 'Expense'))
                .toString();
            return AccEntry(
              date: DateTime.tryParse(
                      (e['date'] ?? e['createdAt'] ?? '').toString()) ??
                  DateTime.now(),
              voucher: (e['voucher'] ?? e['id'] ?? '#POS').toString(),
              particular: (e['particular'] ??
                      e['description'] ??
                      e['notes'] ??
                      'Entry')
                  .toString(),
              type: type,
              account: (e['account'] ?? 'Cash').toString(),
              method: (e['method'] ?? 'Cash').toString(),
              category: cat,
              debit: double.tryParse('${e['debit'] ?? 0}') ?? 0,
              credit: double.tryParse('${e['credit'] ?? 0}') ?? 0,
              party: (e['party'] ?? '').toString(),
            );
          }));

        // Merge POS sales into ledger so Day Book / Reports show live sales.
        final existing = _entries.map((e) => e.voucher.toLowerCase()).toSet();
        for (final s in sales) {
          final status = (s['status'] ?? 'Completed').toString().toLowerCase();
          if (status == 'void' ||
              status == 'voided' ||
              status == 'cancelled' ||
              status == 'held') {
            continue;
          }
          final inv = (s['invoiceNumber'] ??
                  s['orderNumber'] ??
                  s['id'] ??
                  '')
              .toString()
              .trim();
          if (inv.isEmpty || existing.contains(inv.toLowerCase())) continue;
          final total = double.tryParse(
                  '${s['grandTotal'] ?? s['totalAmount'] ?? s['total'] ?? 0}') ??
              0;
          if (total <= 0) continue;
          final method = (s['paymentMethod'] ?? 'Cash').toString();
          final methodLc = method.toLowerCase();
          final isCredit = methodLc == 'credit';
          final account = isCredit
              ? 'Receivable'
              : (methodLc == 'cash' ? 'Cash' : 'Bank');
          final cust = s['customer'] is Map ? s['customer'] as Map : null;
          final party = (cust?['name'] ?? s['customerName'] ?? '').toString();
          final date = DateTime.tryParse(
                  (s['createdAt'] ?? s['date'] ?? '').toString()) ??
              DateTime.now();
          _entries.add(AccEntry(
            date: date,
            voucher: inv,
            particular: 'POS Sale $inv',
            type: 'sale',
            account: account,
            method: method,
            category: 'Sales',
            debit: total,
            credit: 0,
            party: party,
          ));
          existing.add(inv.toLowerCase());
        }

        _shifts
          ..clear()
          ..addAll(shiftRows.map((s) {
            final cashier = s['cashier'] is Map ? s['cashier'] as Map : null;
            final term = s['terminal'] is Map ? s['terminal'] as Map : null;
            final countMap = s['_count'] is Map ? s['_count'] as Map : null;
            final named = cashier == null
                ? ''
                : '${cashier['firstName'] ?? ''} ${cashier['lastName'] ?? ''}'
                    .trim();
            final actual = s['actualCash'] ?? s['closingCash'];
            return _ShiftRecord(
              id: (s['id'] ?? '').toString(),
              cashier: named.isNotEmpty
                  ? named
                  : (s['cashierName'] ?? 'Cashier').toString(),
              terminal: (term?['name'] ?? 'Terminal').toString(),
              status: (s['status'] ?? 'Closed').toString(),
              openingCash:
                  double.tryParse('${s['openingCash'] ?? 0}') ?? 0,
              expectedCash: s['expectedCash'] != null
                  ? double.tryParse('${s['expectedCash']}')
                  : null,
              actualCash: actual != null ? double.tryParse('$actual') : null,
              difference: s['difference'] != null
                  ? double.tryParse('${s['difference']}')
                  : null,
              salesCount: int.tryParse('${countMap?['sales'] ?? 0}') ?? 0,
              openedAt: DateTime.tryParse(
                      (s['openedAt'] ?? '').toString()) ??
                  DateTime.now(),
              closedAt: s['closedAt'] != null
                  ? DateTime.tryParse(s['closedAt'].toString())
                  : null,
            );
          }));
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _persistEntries() async {
    await LocalDb.instance.saveAccountsLedger([
      for (final e in _entries)
        {
          'date': e.date.toIso8601String(),
          'voucher': e.voucher,
          'particular': e.particular,
          'type': e.type,
          'account': e.account,
          'method': e.method,
          'category': e.category,
          'debit': e.debit,
          'credit': e.credit,
          'party': e.party,
        },
    ]);
  }

  double get _totalDebit => _entries.fold(0.0, (s, e) => s + e.debit);
  double get _totalCredit => _entries.fold(0.0, (s, e) => s + e.credit);
  double get _netBalance => _openingBalance + _totalDebit - _totalCredit;

  double get _cashBalance => _entries
      .where((e) =>
          e.account.toLowerCase() == 'cash' ||
          e.method.toLowerCase() == 'cash')
      .fold(_openingBalance, (s, e) => s + e.debit - e.credit);

  double get _bankBalance => _entries
      .where((e) =>
          e.account.toLowerCase() == 'bank' ||
          e.method.toLowerCase() == 'bank' ||
          e.method.toLowerCase() == 'card')
      .fold(0.0, (s, e) => s + e.debit - e.credit);

  List<AccEntry> get _monthEntries =>
      _entries.where((e) => e.date.month == _selectedMonth).toList();

  List<AccEntry> get _homeKindEntries {
    final base = _monthEntries;
    if (_homeKind == 0) {
      return base.where((e) => !e.isIncome || e.credit > 0).toList();
    }
    return base.where((e) => e.isIncome).toList();
  }

  List<_CategorySummary> get _categoryBreakdown {
    final list = _homeKindEntries;
    final byCat = <String, List<AccEntry>>{};
    for (final e in list) {
      byCat.putIfAbsent(e.category, () => []).add(e);
    }
    final result = <_CategorySummary>[];
    int idx = 0;
    byCat.forEach((cat, items) {
      final sum = items.fold(0.0, (s, e) => s + e.amount);
      final methods = items.map((e) => e.method).toSet().join(' • ');
      final color = AccColors.ringPalette[idx % AccColors.ringPalette.length];
      result.add(_CategorySummary(
        name: cat,
        methods: methods.isEmpty ? 'Cash' : methods,
        amount: sum,
        color: color,
        icon: _iconForCategory(cat),
      ));
      idx++;
    });
    result.sort((a, b) => b.amount.compareTo(a.amount));
    return result;
  }

  IconData _iconForCategory(String cat) {
    final c = cat.toLowerCase();
    if (c.contains('shop') || c.contains('purchase')) {
      return Icons.shopping_bag_outlined;
    }
    if (c.contains('food') || c.contains('kitchen')) {
      return Icons.restaurant_outlined;
    }
    if (c.contains('grocer') || c.contains('stock')) {
      return Icons.shopping_cart_outlined;
    }
    if (c.contains('util') || c.contains('bill')) {
      return Icons.bolt_rounded;
    }
    if (c.contains('sale') || c.contains('income')) {
      return Icons.trending_up_rounded;
    }
    if (c.contains('bank') || c.contains('transfer')) {
      return Icons.account_balance_outlined;
    }
    if (c.contains('receivable')) return Icons.call_received_rounded;
    if (c.contains('payable')) return Icons.call_made_rounded;
    return Icons.receipt_long_outlined;
  }

  Color _colorForCategory(String cat) {
    final idx = cat.hashCode.abs() % AccColors.ringPalette.length;
    return AccColors.ringPalette[idx];
  }

  List<AccEntry> get _searchResults {
    final now = DateTime.now();
    return _entries.where((e) {
      if (_searchPeriod == 'week') {
        if (now.difference(e.date).inDays > 7) return false;
      } else if (_searchPeriod == 'month') {
        if (e.date.month != now.month || e.date.year != now.year) return false;
      } else if (_searchPeriod == 'year') {
        if (e.date.year != now.year) return false;
      }

      if (_filterFrom != null) {
        final f =
            DateTime(_filterFrom!.year, _filterFrom!.month, _filterFrom!.day);
        if (e.date.isBefore(f)) return false;
      }
      if (_filterTo != null) {
        final t = DateTime(
            _filterTo!.year, _filterTo!.month, _filterTo!.day, 23, 59, 59);
        if (e.date.isAfter(t)) return false;
      }

      if (_filterCategory != 'All' &&
          e.category.toLowerCase() != _filterCategory.toLowerCase()) {
        return false;
      }

      if (e.amount < _filterAmountRange.start ||
          e.amount > _filterAmountRange.end) {
        return false;
      }

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final hit = e.particular.toLowerCase().contains(q) ||
            e.category.toLowerCase().contains(q) ||
            e.voucher.toLowerCase().contains(q) ||
            e.method.toLowerCase().contains(q) ||
            e.party.toLowerCase().contains(q);
        if (!hit) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final bodyContent = IndexedStack(
      index: _tab,
      children: [
        _buildHomeTab(),
        _buildSearchTab(),
        _buildAnalyticsTab(),
        _buildBooksTab(),
      ],
    );

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AccColors.bg,
      drawer: wide
          ? null
          : Drawer(
              width: 276,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.transparent,
              child: _buildAccountsSidebar(inDrawer: true),
            ),
      body: SafeArea(
        bottom: false,
        child: wide
            ? Row(
                children: [
                  SizedBox(
                    width: 260,
                    child: _buildAccountsSidebar(inDrawer: false),
                  ),
                  Expanded(child: bodyContent),
                ],
              )
            : bodyContent,
      ),
      bottomNavigationBar: wide ? null : _buildBottomNav(),
    );
  }

  Widget _menuCircleBtn() {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: AccColors.line)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => _scaffoldKey.currentState?.openDrawer(),
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.menu_rounded, color: AccColors.ink, size: 20),
        ),
      ),
    );
  }

  Widget _buildAccountsSidebar({required bool inDrawer}) {
    const items = <(int, String?, IconData, String)>[
      (0, null, Icons.home_outlined, 'Dashboard'),
      (3, 'sales', Icons.receipt_long_outlined, 'POS Sales'),
      (3, 'shifts', Icons.schedule_rounded, 'Shifts'),
      (3, 'daybook', Icons.menu_book_outlined, 'Day Book'),
      (3, 'cashbook', Icons.payments_outlined, 'Cash Book'),
      (3, 'bankbook', Icons.account_balance_outlined, 'Bank Book'),
      (3, 'ledgers', Icons.receipt_long_outlined, 'Ledgers'),
      (3, 'cash', Icons.swap_horiz_rounded, 'Cash & Bank Entry'),
      (3, 'expenses', Icons.trending_up_rounded, 'Income / Expense'),
      (3, 'receivables', Icons.call_received_rounded, 'Receivables'),
      (3, 'payables', Icons.call_made_rounded, 'Payables'),
      (3, 'closing', Icons.lock_clock_outlined, 'Daily Closing'),
      (2, null, Icons.bar_chart_rounded, 'Reports'),
      (1, null, Icons.search_rounded, 'Search & Filter'),
    ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AccColors.line)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AccColors.ink,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.account_balance_wallet_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Accounts',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: AccColors.ink,
                          ),
                        ),
                        Text(
                          'Books & Ledger',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AccColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'ACCOUNTS MENU',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: AccColors.muted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final (tabIdx, bookKey, icon, label) = items[i];
                  final active = _tab == tabIdx &&
                      (bookKey == null || _bookTab == bookKey);
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        setState(() {
                          _tab = tabIdx;
                          if (bookKey != null) _bookTab = bookKey;
                        });
                        if (inDrawer) Navigator.of(context).pop();
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: active ? AccColors.ink : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              icon,
                              size: 19,
                              color: active ? Colors.white : AccColors.muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color:
                                      active ? Colors.white : AccColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            if (Navigator.of(context).canPop())
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () {
                      if (inDrawer) Navigator.of(context).pop();
                      Navigator.of(context).pop();
                    },
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Back to POS'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AccColors.ink,
                      backgroundColor: AccColors.pillBg,
                      side: const BorderSide(color: AccColors.line),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── TAB 0: HOME ───────────────────────────────────────────────────────
  Widget _buildHomeTab() {
    final user = AuthController.instance.currentUser;
    final firstName = (user?['firstName'] ??
            user?['name'] ??
            user?['email'] ??
            'Account')
        .toString()
        .split(' ')
        .first;
    final breakdown = _categoryBreakdown;
    final periodTotal = breakdown.fold(0.0, (s, c) => s + c.amount);

    return RefreshIndicator(
      onRefresh: _loadAccounts,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
        children: [
          Row(
            children: [
              if (MediaQuery.sizeOf(context).width < 900) ...[
                _menuCircleBtn(),
                const SizedBox(width: 10),
              ],
              InkWell(
                onTap: () => Navigator.of(context).pop(),
                borderRadius: BorderRadius.circular(24),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: AccColors.ink,
                      child: Text(
                        firstName.isNotEmpty
                            ? firstName[0].toUpperCase()
                            : 'A',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Hi, $firstName 👋',
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AccColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              FutureBuilder<List<StockAlertItem>>(
                future: StockAlertService.instance.getActiveAlerts(),
                builder: (context, snap) {
                  final hasAlerts = (snap.data ?? const []).isNotEmpty;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const NotificationsScreen()),
                          );
                        },
                        icon: const Icon(
                          Icons.notifications_none_rounded,
                          color: AccColors.ink,
                          size: 26,
                        ),
                      ),
                      if (hasAlerts)
                        Positioned(
                          right: 10,
                          top: 10,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: AccColors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Big Balance + Pencil
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  _pkr(_netBalance),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: AccColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: _editOpeningBalance,
                borderRadius: BorderRadius.circular(16),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.edit_outlined,
                      size: 19, color: AccColors.ink),
                ),
              ),
            ],
          ),
          InkWell(
            onTap: _showBalanceSummary,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Total Balance',
                    style: TextStyle(
                        fontSize: 12.5,
                        color: AccColors.muted,
                        fontWeight: FontWeight.w500),
                  ),
                  SizedBox(width: 4),
                  Icon(Icons.arrow_drop_down_rounded,
                      size: 18, color: AccColors.muted),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          // Expenses / Income pill toggle + Month pill
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AccColors.line),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _segPill('Expenses', _homeKind == 0,
                        () => setState(() => _homeKind = 0)),
                    _segPill('Income', _homeKind == 1,
                        () => setState(() => _homeKind = 1)),
                  ],
                ),
              ),
              const Spacer(),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: AccColors.pillBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _selectedMonth,
                    isDense: true,
                    icon: const Icon(Icons.arrow_drop_down_rounded,
                        color: AccColors.ink, size: 18),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AccColors.ink,
                    ),
                    items: [
                      for (int m = 1; m <= 12; m++)
                        DropdownMenuItem(
                          value: m,
                          child: Text(_monthNames[m - 1]),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedMonth = v);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),

          // Center Pastel Donut Chart
          Center(
            child: SizedBox(
              width: 240,
              height: 240,
              child: CustomPaint(
                painter: _DonutPainter(
                  segments: breakdown.isEmpty
                      ? [(amount: 1.0, color: AccColors.line)]
                      : [
                          for (final c in breakdown)
                            (amount: c.amount, color: c.color),
                        ],
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: AccColors.pillBg,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 18,
                          color: AccColors.ink,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${_homeKind == 0 ? 'Expenses' : 'Income'} Total in ${_monthNames[_selectedMonth - 1]}',
                        style: const TextStyle(
                            fontSize: 11, color: AccColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _pkr(periodTotal),
                        style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: AccColors.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 26),

          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (breakdown.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AccColors.line),
              ),
              child: Column(
                children: [
                  const Icon(Icons.receipt_long_outlined,
                      size: 36, color: AccColors.muted),
                  const SizedBox(height: 8),
                  Text(
                    'No ${_homeKind == 0 ? 'expenses' : 'income'} recorded in ${_monthNames[_selectedMonth - 1]}',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AccColors.muted),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Tap + below to record an entry',
                    style: TextStyle(fontSize: 12, color: AccColors.muted),
                  ),
                ],
              ),
            )
          else
            for (final c in breakdown) ...[
              _categoryRow(c, periodTotal),
              const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }

  Widget _segPill(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AccColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : AccColors.ink,
          ),
        ),
      ),
    );
  }

  Widget _categoryRow(_CategorySummary c, double total) {
    final pct = total > 0 ? ((c.amount / total) * 100).round() : 0;
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
          child: Icon(c.icon, size: 20, color: AccColors.ink),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.name,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AccColors.ink,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                c.methods,
                style:
                    const TextStyle(fontSize: 11.5, color: AccColors.muted),
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              _pkr(c.amount),
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AccColors.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$pct%',
              style: const TextStyle(fontSize: 11.5, color: AccColors.muted),
            ),
          ],
        ),
      ],
    );
  }

  // ── TAB 1: SEARCH ─────────────────────────────────────────────────────
  Widget _buildSearchTab() {
    final results = _searchResults;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => setState(() => _tab = 0),
                icon: const Icon(Icons.chevron_left_rounded,
                    size: 28, color: AccColors.ink),
              ),
              const Expanded(
                child: Text(
                  'Search',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AccColors.ink,
                  ),
                ),
              ),
              IconButton(
                onPressed: _openFilterSheet,
                icon: const Icon(Icons.filter_alt_outlined,
                    size: 24, color: AccColors.ink),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AccColors.line),
            ),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _searchQuery = v.trim()),
              decoration: const InputDecoration(
                hintText: 'Search category, merchant, voucher…',
                hintStyle: TextStyle(fontSize: 13.5, color: AccColors.muted),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                suffixIcon:
                    Icon(Icons.search_rounded, color: AccColors.ink, size: 22),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _periodPill('This week', 'week'),
              _periodPill('This month', 'month'),
              _periodPill('This year', 'year'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Expanded(
          child: results.isEmpty
              ? const Center(
                  child: Text(
                    'No matching entries found',
                    style: TextStyle(color: AccColors.muted, fontSize: 13.5),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                  itemCount: results.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, color: AccColors.line),
                  itemBuilder: (_, i) => _txRow(results[i]),
                ),
        ),
      ],
    );
  }

  Widget _periodPill(String label, String key) {
    final active = _searchPeriod == key;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          onTap: () => setState(() => _searchPeriod = key),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AccColors.ink : Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: active ? null : Border.all(color: AccColors.line),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: active ? Colors.white : AccColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _txRow(AccEntry e, {VoidCallback? onTap}) {
    final color = _colorForCategory(e.category);
    final name = e.displayName;
    return InkWell(
      onTap: onTap ?? () => _showEntryDetails(e),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(
                _iconForCategory(e.category),
                size: 19,
                color: AccColors.ink,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      e.category,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AccColors.ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AccColors.ink,
                    ),
                  ),
                  if (e.party.trim().isNotEmpty &&
                      e.particular.trim().isNotEmpty &&
                      e.particular.trim().toLowerCase() !=
                          e.party.trim().toLowerCase()) ...[
                    const SizedBox(height: 2),
                    Text(
                      e.particular,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AccColors.muted),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _timeStr(e.date),
                  style: const TextStyle(fontSize: 11, color: AccColors.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _pkr(e.amount),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AccColors.ink,
                  ),
                ),
                if (e.method.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    e.method,
                    style:
                        const TextStyle(fontSize: 10.5, color: AccColors.muted),
                  ),
                ],
              ],
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded,
                size: 18, color: AccColors.muted),
          ],
        ),
      ),
    );
  }

  void _showEntryDetails(AccEntry e) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            20 + MediaQuery.paddingOf(ctx).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AccColors.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                e.displayName,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AccColors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                e.category,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AccColors.muted,
                ),
              ),
              const SizedBox(height: 16),
              _detailKV('Amount', _pkr(e.amount)),
              _detailKV('Type', e.type),
              _detailKV('Account', e.account),
              _detailKV('Method', e.method.isEmpty ? '—' : e.method),
              _detailKV('Voucher', e.voucher),
              _detailKV('Date / Time', _timeStr(e.date)),
              if (e.party.trim().isNotEmpty)
                _detailKV(
                  e.type.contains('supplier') || e.type == 'payable'
                      ? 'Supplier'
                      : 'Customer',
                  e.party,
                ),
              if (e.particular.trim().isNotEmpty)
                _detailKV('Notes', e.particular),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  void _showPartyDetails({
    required String name,
    required String kindLabel,
    required double balance,
    required List<AccEntry> entries,
    String subtitle = '',
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final sorted = [...entries]..sort((a, b) => b.date.compareTo(a.date));
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.62,
          minChildSize: 0.4,
          maxChildSize: 0.92,
          builder: (_, scrollCtrl) {
            return ListView(
              controller: scrollCtrl,
              padding: EdgeInsets.fromLTRB(
                20,
                14,
                20,
                20 + MediaQuery.paddingOf(ctx).bottom,
              ),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AccColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AccColors.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  kindLabel,
                  style: const TextStyle(
                      fontSize: 12.5, color: AccColors.muted),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 12.5, color: AccColors.muted)),
                ],
                const SizedBox(height: 14),
                _statBox(
                  kindLabel.contains('Payable') ? 'Amount Payable' : 'Amount Due',
                  _pkr(balance),
                  kindLabel.contains('Payable')
                      ? AccColors.pastelCoral
                      : AccColors.pastelGreen,
                ),
                const SizedBox(height: 14),
                const Text(
                  'Entries',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AccColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                if (sorted.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('No ledger entries yet.',
                        style: TextStyle(color: AccColors.muted)),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AccColors.line),
                    ),
                    child: Column(
                      children: [
                        for (int i = 0; i < sorted.length; i++) ...[
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 14),
                            child: _txRow(sorted[i]),
                          ),
                          if (i != sorted.length - 1)
                            const Divider(height: 1, color: AccColors.line),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _detailKV(String k, String v) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              k,
              style: const TextStyle(
                fontSize: 12.5,
                color: AccColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              v,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AccColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _partyCard({
    required String name,
    required String subtitle,
    required double amount,
    required Color accent,
    required VoidCallback onTap,
    bool isPayable = false,
  }) {
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AccColors.line),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: accent,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: AccColors.ink,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AccColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AccColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _pkr(amount),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: isPayable ? AccColors.red : AccColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isPayable ? 'Payable' : 'Receivable',
                    style: const TextStyle(
                        fontSize: 10.5, color: AccColors.muted),
                  ),
                ],
              ),
              const Icon(Icons.chevron_right_rounded,
                  color: AccColors.muted),
            ],
          ),
        ),
      ),
    );
  }

  // ── FILTER BOTTOM SHEET ───────────────────────────────────────────────
  Future<void> _openFilterSheet() async {
    final categories = <String>{
      'All',
      for (final e in _entries) e.category,
    }.toList();
    String tempCat =
        categories.contains(_filterCategory) ? _filterCategory : 'All';
    String tempPeriod = _searchPeriod;
    DateTime? tempFrom = _filterFrom;
    DateTime? tempTo = _filterTo;
    RangeValues tempRange = _filterAmountRange;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) {
          final previewCount = _entries.where((e) {
            if (tempCat != 'All' &&
                e.category.toLowerCase() != tempCat.toLowerCase()) {
              return false;
            }
            if (tempFrom != null && e.date.isBefore(tempFrom!)) return false;
            if (tempTo != null &&
                e.date.isAfter(
                    tempTo!.add(const Duration(hours: 23, minutes: 59)))) {
              return false;
            }
            if (e.amount < tempRange.start || e.amount > tempRange.end) {
              return false;
            }
            return true;
          }).length;

          return Container(
            decoration: const BoxDecoration(
              color: Color(0xFFF6F6F8),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: 36),
                    const Expanded(
                      child: Text(
                        'Filter',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AccColors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded,
                          color: AccColors.ink),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Text('Category',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const Spacer(),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: tempCat,
                          isDense: true,
                          style: const TextStyle(
                              fontSize: 13.5,
                              color: AccColors.muted,
                              fontWeight: FontWeight.w600),
                          items: [
                            for (final c in categories)
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: (v) {
                            if (v != null) setModal(() => tempCat = v);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Text('Date',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                          const Spacer(),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: tempPeriod,
                              isDense: true,
                              style: const TextStyle(
                                  fontSize: 13,
                                  color: AccColors.muted,
                                  fontWeight: FontWeight.w600),
                              items: const [
                                DropdownMenuItem(
                                    value: 'week', child: Text('This week')),
                                DropdownMenuItem(
                                    value: 'month', child: Text('This month')),
                                DropdownMenuItem(
                                    value: 'year', child: Text('This year')),
                              ],
                              onChanged: (v) {
                                if (v != null) setModal(() => tempPeriod = v);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _pillTapBox(
                              tempFrom != null
                                  ? _dateStr(tempFrom!)
                                  : 'From date',
                              () async {
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: tempFrom ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (p != null) setModal(() => tempFrom = p);
                              },
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('—',
                                style: TextStyle(color: AccColors.muted)),
                          ),
                          Expanded(
                            child: _pillTapBox(
                              tempTo != null ? _dateStr(tempTo!) : 'To date',
                              () async {
                                final p = await showDatePicker(
                                  context: ctx,
                                  initialDate: tempTo ?? DateTime.now(),
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2035),
                                );
                                if (p != null) setModal(() => tempTo = p);
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Amount',
                          style: TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      RangeSlider(
                        values: tempRange,
                        min: 0,
                        max: 100000,
                        divisions: 100,
                        activeColor: AccColors.pastelPurple,
                        inactiveColor: AccColors.line,
                        onChanged: (v) => setModal(() => tempRange = v),
                      ),
                      Row(
                        children: [
                          Expanded(child: _pillBox(_pkr(tempRange.start))),
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 8),
                            child: Text('—',
                                style: TextStyle(color: AccColors.muted)),
                          ),
                          Expanded(child: _pillBox(_pkr(tempRange.end))),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _filterCategory = 'All';
                              _filterFrom = null;
                              _filterTo = null;
                              _filterAmountRange = const RangeValues(0, 100000);
                            });
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AccColors.ink,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text('Clear all',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _filterCategory = tempCat;
                              _searchPeriod = tempPeriod;
                              _filterFrom = tempFrom;
                              _filterTo = tempTo;
                              _filterAmountRange = tempRange;
                            });
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AccColors.ink,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: Text('Show ($previewCount)',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _pillTapBox(String text, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: _pillBox(text),
    );
  }

  Widget _pillBox(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AccColors.pillBg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: AccColors.ink),
      ),
    );
  }

  List<AccEntry> get _rangedEntries {
    final from = _rangeFrom;
    final to = _rangeTo;
    return _entries
        .where((e) => !e.date.isBefore(from) && !e.date.isAfter(to))
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));
  }

  List<_ShiftRecord> get _rangedShifts {
    bool inRange(DateTime dt) =>
        !dt.isBefore(_rangeFrom) && !dt.isAfter(_rangeTo);
    return _shifts
        .where((s) =>
            inRange(s.openedAt) ||
            (s.closedAt != null && inRange(s.closedAt!)))
        .toList()
      ..sort((a, b) => b.openedAt.compareTo(a.openedAt));
  }

  List<AccEntry> get _rangedSalesEntries =>
      _rangedEntries.where((e) => e.type == 'sale').toList();

  String get _rangeLabel =>
      '${_dateStr(_rangeFrom)} → ${_dateStr(_rangeTo)}';

  Widget _pdfDownloadBtn({VoidCallback? onPressed}) {
    return SizedBox(
      height: 36,
      child: ElevatedButton.icon(
        onPressed: _exporting ? null : onPressed,
        icon: _exporting
            ? const SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.picture_as_pdf_outlined, size: 16),
        label: Text(_exporting ? 'PDF…' : 'PDF'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AccColors.ink,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          textStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  Future<void> _runPdfExport(ReportExportData data) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    try {
      final res = await ReportExportService.instance.exportPdf(data);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.shared
                ? 'PDF report ready'
                : 'Saved PDF: ${res.filePath}',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('PDF export failed: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportLedgerBookPdf({
    required String title,
    required String fileSlug,
    required List<AccEntry> rows,
    List<(String, String)> extraSummary = const [],
  }) {
    final totalDr = rows.fold(0.0, (s, e) => s + e.debit);
    final totalCr = rows.fold(0.0, (s, e) => s + e.credit);
    return _runPdfExport(
      ReportExportData(
        title: title,
        periodLabel: _rangeLabel,
        fileSlug: fileSlug,
        summaryRows: [
          ('Entries', '${rows.length}'),
          ('Total Debit', _pkr(totalDr)),
          ('Total Credit', _pkr(totalCr)),
          ('Net', _pkr(totalDr - totalCr)),
          ...extraSummary,
        ],
        headers: const [
          'Date',
          'Voucher',
          'Particular',
          'Method',
          'Debit',
          'Credit',
        ],
        rows: [
          for (final e in rows)
            [
              _dateStr(e.date),
              e.voucher,
              e.displayName,
              e.method,
              e.debit > 0 ? _pkr(e.debit) : '',
              e.credit > 0 ? _pkr(e.credit) : '',
            ],
        ],
      ),
    );
  }

  Future<void> _exportPosSalesPdf() {
    final rows = _rangedSalesEntries;
    final total = rows.fold(0.0, (s, e) => s + e.amount);
    return _runPdfExport(
      ReportExportData(
        title: 'POS Sales Report',
        periodLabel: _rangeLabel,
        fileSlug: 'pos_sales_report',
        summaryRows: [
          ('Sales count', '${rows.length}'),
          ('Sales total', _pkr(total)),
        ],
        headers: const [
          'Date',
          'Invoice',
          'Customer',
          'Method',
          'Amount',
        ],
        rows: [
          for (final e in rows)
            [
              _dateStr(e.date),
              e.voucher,
              e.displayName,
              e.method,
              _pkr(e.amount),
            ],
        ],
      ),
    );
  }

  Future<void> _exportShiftsPdf() {
    final rows = _rangedShifts;
    final opened = rows.fold(0.0, (s, e) => s + e.openingCash);
    final closed = rows.fold(0.0, (s, e) => s + (e.actualCash ?? 0));
    final sales = rows.fold(0, (s, e) => s + e.salesCount);
    return _runPdfExport(
      ReportExportData(
        title: 'Shift Open → Close Report',
        periodLabel: _rangeLabel,
        fileSlug: 'shifts_report',
        summaryRows: [
          ('Shifts', '${rows.length}'),
          ('Opening total', _pkr(opened)),
          ('Closing total', _pkr(closed)),
          ('Sales count', '$sales'),
        ],
        headers: const [
          'Cashier',
          'Terminal',
          'Status',
          'Opened',
          'Closed',
          'Opening',
          'Expected',
          'Closing',
          'Diff',
          'Sales',
        ],
        rows: [
          for (final s in rows)
            [
              s.cashier,
              s.terminal,
              s.status,
              _timeStr(s.openedAt),
              s.closedAt != null ? _timeStr(s.closedAt!) : 'Open',
              _pkr(s.openingCash),
              s.expectedCash != null ? _pkr(s.expectedCash!) : '—',
              s.actualCash != null ? _pkr(s.actualCash!) : '—',
              s.difference != null ? _pkr(s.difference!) : '—',
              '${s.salesCount}',
            ],
        ],
      ),
    );
  }

  Future<void> _exportAnalyticsPdf(
    List<(String, String, String?)> reportRows,
    String reportTitle,
  ) {
    return _runPdfExport(
      ReportExportData(
        title: 'Accounts — $reportTitle',
        periodLabel: _rangeLabel,
        fileSlug: 'accounts_${_reportType}_report',
        summaryRows: [
          for (final r in reportRows) (r.$1, r.$2),
        ],
        headers: const ['Metric', 'Value', 'Detail'],
        rows: [
          for (final r in reportRows)
            [r.$1, r.$2, r.$3 ?? ''],
        ],
      ),
    );
  }

  Widget _buildDateRangeBar({VoidCallback? onPdf}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AccColors.line),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _pillTapBox('Today 10→10', () {
            final now = DateTime.now();
            setState(() {
              _rangeFrom = BusinessDay.periodStart(now);
              _rangeTo = BusinessDay.periodEnd(now)
                  .subtract(const Duration(milliseconds: 1));
            });
          }),
          _pillTapBox('This Month', () {
            final now = DateTime.now();
            setState(() {
              _rangeFrom =
                  DateTime(now.year, now.month, 1, BusinessDay.startHour);
              _rangeTo = BusinessDay.periodEnd(now)
                  .subtract(const Duration(milliseconds: 1));
            });
          }),
          _pillTapBox(
              '${_dateStr(_rangeFrom)} → ${_dateStr(_rangeTo)}', () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              initialDateRange: DateTimeRange(start: _rangeFrom, end: _rangeTo),
            );
            if (picked != null) {
              setState(() {
                // Map calendar days onto 10:00 → next-day 10:00 windows.
                _rangeFrom = DateTime(
                  picked.start.year,
                  picked.start.month,
                  picked.start.day,
                  BusinessDay.startHour,
                );
                _rangeTo = DateTime(
                  picked.end.year,
                  picked.end.month,
                  picked.end.day,
                  BusinessDay.startHour,
                ).add(const Duration(days: 1, milliseconds: -1));
              });
            }
          }),
          if (onPdf != null) _pdfDownloadBtn(onPressed: onPdf),
        ],
      ),
    );
  }

  // ── TAB 2: REPORTS (Mirrors accounting-desktop Reports) ──────────────
  Widget _buildAnalyticsTab() {
    final ranged = _rangedEntries;
    final income =
        ranged.where((e) => e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final expense =
        ranged.where((e) => !e.isIncome).fold(0.0, (s, e) => s + e.amount);
    final net = income - expense;

    const reportTypes = [
      ('profit', 'Profit summary'),
      ('cashflow', 'Cash flow'),
      ('expenses', 'Expense by category'),
      ('salesmix', 'Sales by payment method'),
      ('receivables', 'Receivables summary'),
      ('payables', 'Supplier payments'),
      ('trial', 'Account balances'),
    ];

    final reportRows = <(String, String, String?)>[];
    if (_reportType == 'profit') {
      reportRows.add(('Total Income', _pkr(income), null));
      reportRows.add(('Total Expenses', _pkr(expense), null));
      reportRows.add(('Net Profit / Loss', _pkr(net), null));
    } else if (_reportType == 'cashflow') {
      final cashIn = ranged
          .where((e) => e.method.toLowerCase() == 'cash' && e.debit > 0)
          .fold(0.0, (s, e) => s + e.debit);
      final cashOut = ranged
          .where((e) => e.method.toLowerCase() == 'cash' && e.credit > 0)
          .fold(0.0, (s, e) => s + e.credit);
      final bankIn = ranged
          .where((e) => e.method.toLowerCase() != 'cash' && e.debit > 0)
          .fold(0.0, (s, e) => s + e.debit);
      final bankOut = ranged
          .where((e) => e.method.toLowerCase() != 'cash' && e.credit > 0)
          .fold(0.0, (s, e) => s + e.credit);
      reportRows.add(('Cash In', _pkr(cashIn), null));
      reportRows.add(('Cash Out', _pkr(cashOut), null));
      reportRows.add(('Bank / Card In', _pkr(bankIn), null));
      reportRows.add(('Bank / Card Out', _pkr(bankOut), null));
      reportRows.add(('Net Cashflow', _pkr((cashIn + bankIn) - (cashOut + bankOut)), null));
    } else if (_reportType == 'expenses') {
      final byCat = <String, double>{};
      for (final e in ranged.where((e) => !e.isIncome)) {
        byCat[e.category] = (byCat[e.category] ?? 0) + e.amount;
      }
      for (final entry in byCat.entries) {
        reportRows.add((entry.key, _pkr(entry.value), null));
      }
    } else if (_reportType == 'salesmix') {
      final byMethod = <String, double>{};
      for (final e in ranged.where((e) => e.isIncome)) {
        byMethod[e.method] = (byMethod[e.method] ?? 0) + e.amount;
      }
      for (final entry in byMethod.entries) {
        reportRows.add((entry.key, _pkr(entry.value), null));
      }
    } else if (_reportType == 'receivables') {
      for (final c in _customers) {
        final bal = double.tryParse(
                '${c['balances']?['accountBalance'] ?? c['accountBalance'] ?? 0}') ??
            0;
        if (bal > 0.009) {
          reportRows.add(((c['name'] ?? 'Customer').toString(), _pkr(bal), (c['phone'] ?? '').toString()));
        }
      }
    } else if (_reportType == 'payables') {
      for (final e in ranged.where((e) => e.type == 'supplier_payment')) {
        reportRows.add((
          e.party.isNotEmpty ? e.party : e.particular,
          _pkr(e.amount),
          _dateStr(e.date),
        ));
      }
    } else {
      // Trial / Account balances
      final byAcc = <String, ({double dr, double cr})>{};
      for (final e in ranged) {
        final cur = byAcc[e.account] ?? (dr: 0, cr: 0);
        byAcc[e.account] = (dr: cur.dr + e.debit, cr: cur.cr + e.credit);
      }
      for (final entry in byAcc.entries) {
        reportRows.add((
          entry.key,
          'Dr ${_pkr(entry.value.dr)}',
          'Cr ${_pkr(entry.value.cr)}',
        ));
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 100),
      children: [
        Row(
          children: [
            if (MediaQuery.sizeOf(context).width < 900) ...[
              _menuCircleBtn(),
              const SizedBox(width: 10),
            ],
            const Expanded(
              child: Text(
                'Accounts Reports',
                style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AccColors.ink),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildDateRangeBar(
          onPdf: () => _exportAnalyticsPdf(
            reportRows,
            reportTypes.firstWhere((e) => e.$1 == _reportType).$2,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AccColors.line),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              value: _reportType,
              items: [
                for (final r in reportTypes)
                  DropdownMenuItem(value: r.$1, child: Text(r.$2)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _reportType = v);
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _statBox(
                  'Period Income', _pkr(income), AccColors.pastelGreen),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statBox(
                  'Period Expenses', _pkr(expense), AccColors.pastelCoral),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statBox(
                  'Cash in Hand', _pkr(_cashBalance), AccColors.pastelYellow),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _statBox(
                  'Bank & Card', _pkr(_bankBalance), AccColors.pastelPurple),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AccColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                reportTypes.firstWhere((e) => e.$1 == _reportType).$2,
                style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AccColors.ink),
              ),
              const SizedBox(height: 10),
              if (reportRows.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No records in this period.',
                        style: TextStyle(color: AccColors.muted)),
                  ),
                )
              else
                for (int i = 0; i < reportRows.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(reportRows[i].$1,
                                  style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: AccColors.ink)),
                              if (reportRows[i].$3 != null &&
                                  reportRows[i].$3!.isNotEmpty)
                                Text(reportRows[i].$3!,
                                    style: const TextStyle(
                                        fontSize: 12, color: AccColors.muted)),
                            ],
                          ),
                        ),
                        Text(reportRows[i].$2,
                            style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AccColors.ink)),
                      ],
                    ),
                  ),
                  if (i != reportRows.length - 1)
                    const Divider(height: 1, color: AccColors.line),
                ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _statBox(String label, String val, Color tint) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.48),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AccColors.ink)),
          const SizedBox(height: 6),
          Text(val,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AccColors.ink)),
        ],
      ),
    );
  }

  // ── TAB 3: BOOKS (All Accounts Pages in Same Design) ──────────────────
  Widget _buildBooksTab() {
    const subTabs = [
      ('sales', 'POS Sales'),
      ('shifts', 'Shifts'),
      ('daybook', 'Day Book'),
      ('cashbook', 'Cash Book'),
      ('bankbook', 'Bank Book'),
      ('ledgers', 'Ledgers'),
      ('cash', 'Cash & Bank'),
      ('expenses', 'Income / Expense'),
      ('receivables', 'Receivables'),
      ('payables', 'Payables'),
      ('closing', 'Daily Closing'),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: Row(
            children: [
              if (MediaQuery.sizeOf(context).width < 900) ...[
                _menuCircleBtn(),
                const SizedBox(width: 10),
              ],
              const Expanded(
                child: Text(
                  'Account Books',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: AccColors.ink),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 40,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: subTabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final key = subTabs[i].$1;
              final label = subTabs[i].$2;
              final active = _bookTab == key;
              return GestureDetector(
                onTap: () => setState(() => _bookTab = key),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active ? AccColors.ink : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: active ? null : Border.all(color: AccColors.line),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? Colors.white : AccColors.ink,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Expanded(child: _buildBookContent()),
      ],
    );
  }

  Widget _buildBookContent() {
    if (_bookTab == 'cash') {
      return _buildCashBankEntryPage();
    }
    if (_bookTab == 'expenses') {
      return _buildIncomeExpensePage();
    }
    if (_bookTab == 'closing') {
      return _buildClosingPage();
    }
    if (_bookTab == 'receivables') {
      return _buildReceivablesPage();
    }
    if (_bookTab == 'payables') {
      return _buildPayablesPage();
    }

    if (_bookTab == 'ledgers') {
      return _buildLedgersPage();
    }
    if (_bookTab == 'sales') {
      return _buildPosSalesPage();
    }
    if (_bookTab == 'shifts') {
      return _buildShiftsPage();
    }

    // Day Book | Cash Book | Bank Book (with date range + running balance)
    final ranged = _rangedEntries;
    final rows = ranged.where((e) {
      if (_bookTab == 'cashbook') {
        return e.account.toLowerCase() == 'cash' ||
            e.method.toLowerCase() == 'cash';
      }
      if (_bookTab == 'bankbook') {
        return e.account.toLowerCase() == 'bank' ||
            e.method.toLowerCase() == 'bank' ||
            e.method.toLowerCase() == 'card';
      }
      return true;
    }).toList();

    final totalDr = rows.fold(0.0, (s, e) => s + e.debit);
    final totalCr = rows.fold(0.0, (s, e) => s + e.credit);
    final closing = totalDr - totalCr;

    final bookTitle = _bookTab == 'cashbook'
        ? 'Cash Book Report'
        : _bookTab == 'bankbook'
            ? 'Bank Book Report'
            : 'Day Book Report';
    final bookSlug = _bookTab == 'cashbook'
        ? 'cash_book'
        : _bookTab == 'bankbook'
            ? 'bank_book'
            : 'day_book';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        _buildDateRangeBar(
          onPdf: () => _exportLedgerBookPdf(
            title: bookTitle,
            fileSlug: bookSlug,
            rows: rows,
            extraSummary: _bookTab != 'daybook'
                ? [('Closing', _pkr(closing))]
                : const [],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statBox('Total Debit', _pkr(totalDr), AccColors.pastelGreen),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox('Total Credit', _pkr(totalCr), AccColors.pastelCoral),
            ),
            if (_bookTab != 'daybook') ...[
              const SizedBox(width: 10),
              Expanded(
                child: _statBox('Closing', _pkr(closing), AccColors.pastelBlue),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: const Center(
              child: Text('No records in this period.',
                  style: TextStyle(color: AccColors.muted)),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _txRow(rows[i]),
                  ),
                  if (i != rows.length - 1)
                    const Divider(height: 1, color: AccColors.line),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildPosSalesPage() {
    final rows = _rangedSalesEntries;
    final total = rows.fold(0.0, (s, e) => s + e.amount);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        _buildDateRangeBar(onPdf: _exportPosSalesPdf),
        const SizedBox(height: 8),
        const Text(
          'POS day runs 10:00 → 10:00 (not midnight)',
          style: TextStyle(fontSize: 12, color: AccColors.muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statBox(
                  'Sales count', '${rows.length}', AccColors.pastelBlue),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox('Sales total', _pkr(total), AccColors.pastelGreen),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: const Center(
              child: Text('No POS sales in this period.',
                  style: TextStyle(color: AccColors.muted)),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _txRow(rows[i]),
                  ),
                  if (i != rows.length - 1)
                    const Divider(height: 1, color: AccColors.line),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildShiftsPage() {
    final rows = _rangedShifts;
    final opened = rows.fold(0.0, (s, e) => s + e.openingCash);
    final closed = rows.fold(
        0.0, (s, e) => s + (e.actualCash ?? 0));
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        _buildDateRangeBar(onPdf: _exportShiftsPdf),
        const SizedBox(height: 8),
        const Text(
          'Shift open/close times and amounts · day 10:00 → 10:00',
          style: TextStyle(fontSize: 12, color: AccColors.muted),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statBox(
                  'Shifts', '${rows.length}', AccColors.pastelPurple),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox('Opening total', _pkr(opened), AccColors.pastelYellow),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox('Closed total', _pkr(closed), AccColors.pastelCoral),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: const Center(
              child: Text('No shifts in this period.',
                  style: TextStyle(color: AccColors.muted)),
            ),
          )
        else
          Column(
            children: [
              for (final s in rows) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AccColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              s.cashier,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AccColors.ink,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AccColors.pillBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              s.status,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.terminal} · ${s.salesCount} sales',
                        style: const TextStyle(
                            fontSize: 12, color: AccColors.muted),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 16,
                        runSpacing: 6,
                        children: [
                          Text('Open amt: ${_pkr(s.openingCash)}',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600)),
                          if (s.expectedCash != null)
                            Text('Expected: ${_pkr(s.expectedCash!)}',
                                style: const TextStyle(fontSize: 12.5)),
                          Text(
                              'Close amt: ${s.actualCash != null ? _pkr(s.actualCash!) : '—'}',
                              style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600)),
                          if (s.difference != null)
                            Text('Diff: ${_pkr(s.difference!)}',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: s.difference == 0
                                      ? AccColors.green
                                      : AccColors.red,
                                  fontWeight: FontWeight.w600,
                                )),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Started: ${_timeStr(s.openedAt)}',
                        style: const TextStyle(
                            fontSize: 12, color: AccColors.muted),
                      ),
                      Text(
                        'Closed: ${s.closedAt != null ? _timeStr(s.closedAt!) : 'Still open'}',
                        style: const TextStyle(
                            fontSize: 12, color: AccColors.muted),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: _exporting
                              ? null
                              : () => _runPdfExport(
                                    ReportExportData(
                                      title:
                                          'Shift Report — ${s.cashier}',
                                      periodLabel:
                                          '${_timeStr(s.openedAt)} → ${s.closedAt != null ? _timeStr(s.closedAt!) : 'Open'}',
                                      fileSlug:
                                          'shift_${s.id.isEmpty ? 'row' : s.id}',
                                      summaryRows: [
                                        ('Cashier', s.cashier),
                                        ('Terminal', s.terminal),
                                        ('Status', s.status),
                                        ('Opening', _pkr(s.openingCash)),
                                        if (s.expectedCash != null)
                                          (
                                            'Expected',
                                            _pkr(s.expectedCash!)
                                          ),
                                        (
                                          'Closing',
                                          s.actualCash != null
                                              ? _pkr(s.actualCash!)
                                              : '—'
                                        ),
                                        if (s.difference != null)
                                          (
                                            'Difference',
                                            _pkr(s.difference!)
                                          ),
                                        ('Sales count', '${s.salesCount}'),
                                      ],
                                      headers: const [
                                        'Field',
                                        'Value',
                                      ],
                                      rows: [
                                        ['Cashier', s.cashier],
                                        ['Terminal', s.terminal],
                                        ['Status', s.status],
                                        [
                                          'Opened',
                                          _timeStr(s.openedAt)
                                        ],
                                        [
                                          'Closed',
                                          s.closedAt != null
                                              ? _timeStr(s.closedAt!)
                                              : 'Still open'
                                        ],
                                        [
                                          'Opening cash',
                                          _pkr(s.openingCash)
                                        ],
                                        [
                                          'Expected cash',
                                          s.expectedCash != null
                                              ? _pkr(s.expectedCash!)
                                              : '—'
                                        ],
                                        [
                                          'Closing cash',
                                          s.actualCash != null
                                              ? _pkr(s.actualCash!)
                                              : '—'
                                        ],
                                        [
                                          'Sales count',
                                          '${s.salesCount}'
                                        ],
                                      ],
                                    ),
                                  ),
                          icon: const Icon(
                            Icons.picture_as_pdf_outlined,
                            size: 16,
                          ),
                          label: const Text('Download PDF'),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Widget _buildLedgersPage() {
    final ranged = _rangedEntries;
    final custIds = _customers
        .map((c) => (c['id'] ?? c['_id'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toList();
    final suppNames = <String>{
      for (final s in _suppliers)
        if ((s['name'] ?? '').toString().trim().isNotEmpty)
          (s['name'] ?? '').toString().trim(),
      for (final e in _entries)
        if (e.type == 'supplier_payment' && e.party.trim().isNotEmpty)
          e.party.trim(),
    }.toList();

    final rows = ranged.where((e) {
      if (_ledgerKind == 'cash') {
        return e.account.toLowerCase() == 'cash' ||
            e.method.toLowerCase() == 'cash';
      }
      if (_ledgerKind == 'bank') {
        return e.account.toLowerCase() == 'bank' ||
            e.method.toLowerCase() == 'bank' ||
            e.method.toLowerCase() == 'card';
      }
      if (_ledgerKind == 'customer') {
        final cust = _customers.firstWhere(
          (c) => (c['id'] ?? c['_id'] ?? '').toString() == _selectedCustomerId,
          orElse: () => const {},
        );
        final name = (cust['name'] ?? '').toString().toLowerCase();
        if (name.isEmpty) return e.type == 'customer_payment' || e.type == 'sale';
        return e.party.toLowerCase() == name ||
            e.particular.toLowerCase().contains(name);
      }
      // supplier
      final sName = _selectedSupplierName.toLowerCase();
      if (sName.isEmpty) return e.type == 'supplier_payment';
      return e.party.toLowerCase() == sName ||
          e.particular.toLowerCase().contains(sName);
    }).toList();

    final dr = rows.fold(0.0, (s, e) => s + e.debit);
    final cr = rows.fold(0.0, (s, e) => s + e.credit);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        _buildDateRangeBar(
          onPdf: () => _exportLedgerBookPdf(
            title: 'Ledger Report ($_ledgerKind)',
            fileSlug: 'ledger_$_ledgerKind',
            rows: rows,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AccColors.line),
          ),
          child: Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _ledgerKind,
                decoration: InputDecoration(
                  labelText: 'Account Kind',
                  filled: true,
                  fillColor: AccColors.bg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AccColors.line),
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash Account')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank / Card Account')),
                  DropdownMenuItem(value: 'customer', child: Text('Customer Ledger')),
                  DropdownMenuItem(value: 'supplier', child: Text('Supplier Ledger')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _ledgerKind = v);
                },
              ),
              if (_ledgerKind == 'customer' && custIds.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: custIds.contains(_selectedCustomerId)
                      ? _selectedCustomerId
                      : custIds.first,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Customer',
                    filled: true,
                    fillColor: AccColors.bg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AccColors.line),
                    ),
                  ),
                  items: [
                    for (final c in _customers)
                      if ((c['id'] ?? c['_id'] ?? '').toString().isNotEmpty)
                        DropdownMenuItem(
                          value: (c['id'] ?? c['_id']).toString(),
                          child: Text(
                            '${c['name'] ?? 'Customer'} (${_pkr(double.tryParse('${c['balances']?['accountBalance'] ?? c['accountBalance'] ?? 0}') ?? 0)})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedCustomerId = v);
                  },
                ),
              ],
              if (_ledgerKind == 'supplier' && suppNames.isNotEmpty) ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: suppNames.contains(_selectedSupplierName)
                      ? _selectedSupplierName
                      : suppNames.first,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'Supplier',
                    filled: true,
                    fillColor: AccColors.bg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AccColors.line),
                    ),
                  ),
                  items: [
                    for (final s in suppNames)
                      DropdownMenuItem(
                        value: s,
                        child: Text(s, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedSupplierName = v);
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _statBox('Closing', _pkr(dr - cr), AccColors.pastelBlue),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _statBox('Lines', '${rows.length}', AccColors.pastelYellow),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (rows.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: const Center(
              child: Text('No ledger entries in this period',
                  style: TextStyle(color: AccColors.muted)),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AccColors.line),
            ),
            child: Column(
              children: [
                for (int i = 0; i < rows.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: _txRow(rows[i]),
                  ),
                  if (i != rows.length - 1)
                    const Divider(height: 1, color: AccColors.line),
                ],
              ],
            ),
          ),
      ],
    );
  }

  List<AccEntry> _entriesForParty(String name, {required bool payable}) {
    final key = name.trim().toLowerCase();
    return _entries.where((e) {
      final party = e.party.trim().toLowerCase();
      if (party.isEmpty || party != key) return false;
      if (payable) {
        return e.type == 'payable' ||
            e.type == 'supplier_payment' ||
            e.account.toLowerCase() == 'payable';
      }
      return e.type == 'receivable' ||
          e.type == 'customer_payment' ||
          e.account.toLowerCase() == 'receivable' ||
          (e.type == 'sale' && e.method.toLowerCase() == 'credit');
    }).toList();
  }

  double _partyReceivableBalance(String name) {
    final rows = _entriesForParty(name, payable: false);
    var bal = 0.0;
    for (final e in rows) {
      if (e.type == 'customer_payment') {
        bal -= e.amount;
      } else {
        bal += e.debit > 0 ? e.debit : e.amount;
      }
    }
    return bal;
  }

  double _partyPayableBalance(String name) {
    final rows = _entriesForParty(name, payable: true);
    var bal = 0.0;
    for (final e in rows) {
      if (e.type == 'supplier_payment') {
        bal -= e.amount;
      } else {
        bal += e.credit > 0 ? e.credit : e.amount;
      }
    }
    return bal;
  }

  Widget _buildReceivablesPage() {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();

    // Manual + ledger parties
    final partyNames = <String>{
      for (final e in _entries)
        if (e.party.trim().isNotEmpty &&
            (e.type == 'receivable' ||
                e.type == 'customer_payment' ||
                e.account.toLowerCase() == 'receivable' ||
                (e.type == 'sale' && e.method.toLowerCase() == 'credit')))
          e.party.trim(),
    };

    final cards = <({String name, double bal, String phone, List<AccEntry> rows})>[];
    for (final name in partyNames) {
      final bal = _partyReceivableBalance(name);
      if (bal.abs() < 0.009) continue;
      cards.add((
        name: name,
        bal: bal,
        phone: '',
        rows: _entriesForParty(name, payable: false),
      ));
    }

    // CRM customers with store balance (merge if same name)
    for (final c in _customers) {
      final name = (c['name'] ?? '').toString().trim();
      if (name.isEmpty) continue;
      final crmBal = double.tryParse(
              '${c['balances']?['accountBalance'] ?? c['accountBalance'] ?? 0}') ??
          0;
      if (crmBal <= 0.009) continue;
      final idx = cards.indexWhere(
          (x) => x.name.toLowerCase() == name.toLowerCase());
      final phone = (c['phone'] ?? '').toString();
      if (idx >= 0) {
        final existing = cards[idx];
        cards[idx] = (
          name: existing.name,
          bal: existing.bal + crmBal,
          phone: existing.phone.isNotEmpty ? existing.phone : phone,
          rows: existing.rows,
        );
      } else {
        cards.add((
          name: name,
          bal: crmBal,
          phone: phone,
          rows: _entriesForParty(name, payable: false),
        ));
      }
    }

    cards.sort((a, b) => b.bal.compareTo(a.bal));
    final totalDue = cards.fold(0.0, (s, c) => s + c.bal);

    return StatefulBuilder(
      builder: (ctx, setLocal) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            _statBox(
                'Total Receivables', _pkr(totalDue), AccColors.pastelGreen),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AccColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add Receivable',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AccColors.ink),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Customer ka naam likho aur amount — is se kitna lena hai.',
                    style: TextStyle(fontSize: 12.5, color: AccColors.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Customer Name',
                      hintText: 'e.g. Ahmed Traders',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: amountCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Amount to receive (PKR)',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: 'Notes (optional)',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () async {
                        final name = nameCtrl.text.trim();
                        final amt =
                            double.tryParse(amountCtrl.text.trim()) ?? 0;
                        if (name.isEmpty || amt <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Customer name and amount are required'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }
                        final note = noteCtrl.text.trim();
                        setState(() {
                          _entries.insert(
                            0,
                            AccEntry(
                              date: DateTime.now(),
                              voucher:
                                  '#AR-${DateTime.now().millisecondsSinceEpoch % 100000}',
                              particular: note.isNotEmpty
                                  ? note
                                  : 'Receivable · $name',
                              type: 'receivable',
                              account: 'Receivable',
                              method: 'Credit',
                              category: 'Receivables',
                              debit: amt,
                              party: name,
                            ),
                          );
                        });
                        await _persistEntries();
                        nameCtrl.clear();
                        amountCtrl.clear();
                        noteCtrl.clear();
                        setLocal(() {});
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AccColors.ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Save Receivable',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (cards.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AccColors.line),
                ),
                child: const Center(
                  child: Text(
                    'No receivables yet. Add a customer name and amount above.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AccColors.muted),
                  ),
                ),
              )
            else
              for (final c in cards) ...[
                _partyCard(
                  name: c.name,
                  subtitle: c.phone.isNotEmpty
                      ? c.phone
                      : '${c.rows.length} entries · tap for details',
                  amount: c.bal,
                  accent: AccColors.pastelBlue,
                  onTap: () => _showPartyDetails(
                    name: c.name,
                    kindLabel: 'Customer Receivable',
                    balance: c.bal,
                    entries: c.rows,
                    subtitle: c.phone,
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  Widget _buildPayablesPage() {
    final supplierCtrl = TextEditingController(text: _selectedSupplierName);
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    String mode = 'owe'; // owe | pay
    String method = 'Cash';

    final partyNames = <String>{
      for (final e in _entries)
        if (e.party.trim().isNotEmpty &&
            (e.type == 'payable' ||
                e.type == 'supplier_payment' ||
                e.account.toLowerCase() == 'payable'))
          e.party.trim(),
    };

    final cards = <({String name, double bal, List<AccEntry> rows})>[];
    for (final name in partyNames) {
      final bal = _partyPayableBalance(name);
      if (bal.abs() < 0.009 &&
          _entriesForParty(name, payable: true).isEmpty) {
        continue;
      }
      cards.add((
        name: name,
        bal: bal,
        rows: _entriesForParty(name, payable: true),
      ));
    }
    cards.sort((a, b) => b.bal.compareTo(a.bal));
    final totalDue = cards.fold(0.0, (s, c) => s + (c.bal > 0 ? c.bal : 0));

    return StatefulBuilder(
      builder: (ctx, setLocal) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            _statBox(
                'Total Payables', _pkr(totalDue), AccColors.pastelCoral),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AccColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Add Payable / Payment',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AccColors.ink),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Supplier ka naam + amount. “We owe” = dena hai, “Paid” = payment record.',
                    style: TextStyle(fontSize: 12.5, color: AccColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AccColors.pillBg,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Row(
                      children: [
                        for (final opt in [
                          ('owe', 'We owe'),
                          ('pay', 'Paid now'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setLocal(() => mode = opt.$1),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 9),
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: mode == opt.$1
                                      ? AccColors.ink
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  opt.$2,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: mode == opt.$1
                                        ? Colors.white
                                        : AccColors.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: supplierCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Supplier Name',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Amount (PKR)',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                        ),
                      ),
                      if (mode == 'pay') ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: method,
                            decoration: InputDecoration(
                              labelText: 'Method',
                              filled: true,
                              fillColor: AccColors.bg,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: AccColors.line),
                              ),
                            ),
                            items: const ['Cash', 'Bank', 'Card']
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text(m),
                                    ))
                                .toList(),
                            onChanged: (v) =>
                                setLocal(() => method = v ?? 'Cash'),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: 'Notes / Reference',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () async {
                        final amt =
                            double.tryParse(amountCtrl.text.trim()) ?? 0;
                        final supp = supplierCtrl.text.trim();
                        if (amt <= 0 || supp.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Supplier name and amount are required'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          return;
                        }
                        final note = noteCtrl.text.trim();
                        setState(() {
                          if (mode == 'owe') {
                            _entries.insert(
                              0,
                              AccEntry(
                                date: DateTime.now(),
                                voucher:
                                    '#AP-${DateTime.now().millisecondsSinceEpoch % 100000}',
                                particular: note.isNotEmpty
                                    ? note
                                    : 'Payable · $supp',
                                type: 'payable',
                                account: 'Payable',
                                method: 'Credit',
                                category: 'Payables',
                                credit: amt,
                                party: supp,
                              ),
                            );
                          } else {
                            _entries.insert(
                              0,
                              AccEntry(
                                date: DateTime.now(),
                                voucher:
                                    '#SUP-${DateTime.now().millisecondsSinceEpoch % 100000}',
                                particular: note.isNotEmpty
                                    ? note
                                    : 'Supplier payment · $supp',
                                type: 'supplier_payment',
                                account:
                                    method == 'Bank' ? 'Bank' : 'Cash',
                                method: method,
                                category: 'Payables',
                                credit: amt,
                                party: supp,
                              ),
                            );
                          }
                        });
                        await _persistEntries();
                        amountCtrl.clear();
                        noteCtrl.clear();
                        setLocal(() {});
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AccColors.ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        mode == 'owe'
                            ? 'Save Payable (we owe)'
                            : 'Save Supplier Payment',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (cards.isEmpty)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AccColors.line),
                ),
                child: const Center(
                  child: Text(
                    'No payables yet. Add a supplier name and amount above.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AccColors.muted),
                  ),
                ),
              )
            else
              for (final c in cards) ...[
                _partyCard(
                  name: c.name,
                  subtitle:
                      '${c.rows.length} entries · tap for details',
                  amount: c.bal,
                  accent: AccColors.pastelCoral,
                  isPayable: true,
                  onTap: () => _showPartyDetails(
                    name: c.name,
                    kindLabel: 'Supplier Payable',
                    balance: c.bal,
                    entries: c.rows,
                  ),
                ),
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }

  Widget _buildCashBankEntryPage() {
    String kind = 'deposit'; // deposit | withdraw | transfer
    String method = 'Cash';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final list = _entries
        .where((e) => e.type == 'cash_bank')
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return StatefulBuilder(
      builder: (ctx, setLocal) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AccColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Record Cash / Bank Entry',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AccColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AccColors.pillBg,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        for (final (k, lbl) in const [
                          ('deposit', 'Deposit'),
                          ('withdraw', 'Withdraw'),
                          ('transfer', 'Transfer'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setLocal(() => kind = k),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: kind == k
                                      ? AccColors.ink
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  lbl,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: kind == k
                                        ? Colors.white
                                        : AccColors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Amount (PKR)',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration: InputDecoration(
                            labelText: 'Account',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                          items: const ['Cash', 'Bank']
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setLocal(() => method = v ?? 'Cash'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    decoration: InputDecoration(
                      labelText: 'Particular / Description',
                      filled: true,
                      fillColor: AccColors.bg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AccColors.line),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () async {
                        final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                        if (amt <= 0) return;
                        final label = noteCtrl.text.trim().isNotEmpty
                            ? noteCtrl.text.trim()
                            : 'Cash & Bank $kind';
                        final isIn = kind == 'deposit';
                        setState(() {
                          _entries.insert(
                            0,
                            AccEntry(
                              date: DateTime.now(),
                              voucher:
                                  '#CB-${DateTime.now().millisecondsSinceEpoch % 10000}',
                              particular: label,
                              type: 'cash_bank',
                              account: method,
                              method: method,
                              category: 'Transfer',
                              debit: isIn ? amt : 0,
                              credit: isIn ? 0 : amt,
                            ),
                          );
                        });
                        await _persistEntries();
                        amountCtrl.clear();
                        noteCtrl.clear();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AccColors.ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: const Text(
                        'Save Entry',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No cash or bank entries yet.',
                    style: TextStyle(color: AccColors.muted),
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AccColors.line),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _txRow(list[i]),
                      ),
                      if (i != list.length - 1)
                        const Divider(height: 1, color: AccColors.line),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildIncomeExpensePage() {
    String kind = 'expense'; // expense | income
    String category = 'Utilities';
    String method = 'Cash';
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final list = _entries
        .where((e) => e.type == 'expense' || e.type == 'income')
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return StatefulBuilder(
      builder: (ctx, setLocal) {
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AccColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Record Income / Expense',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AccColors.ink,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AccColors.pillBg,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Row(
                      children: [
                        for (final (k, lbl) in const [
                          ('expense', 'Expense'),
                          ('income', 'Income'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: () => setLocal(() => kind = k),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  color: kind == k
                                      ? AccColors.ink
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  lbl,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: kind == k
                                        ? Colors.white
                                        : AccColors.muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: amountCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Amount (PKR)',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: category,
                          decoration: InputDecoration(
                            labelText: 'Category',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                          items: const [
                            'Utilities',
                            'Rent',
                            'Salaries',
                            'Supplies',
                            'Food',
                            'Other Income',
                            'General',
                          ]
                              .map((c) => DropdownMenuItem(
                                    value: c,
                                    child: Text(c),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setLocal(() => category = v ?? 'Utilities'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: method,
                          decoration: InputDecoration(
                            labelText: 'Method',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                          items: const ['Cash', 'Bank', 'Card']
                              .map((m) => DropdownMenuItem(
                                    value: m,
                                    child: Text(m),
                                  ))
                              .toList(),
                          onChanged: (v) =>
                              setLocal(() => method = v ?? 'Cash'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: noteCtrl,
                          decoration: InputDecoration(
                            labelText: 'Description / Note',
                            filled: true,
                            fillColor: AccColors.bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AccColors.line),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: () async {
                        final amt = double.tryParse(amountCtrl.text.trim()) ?? 0;
                        if (amt <= 0) return;
                        final label = noteCtrl.text.trim().isNotEmpty
                            ? noteCtrl.text.trim()
                            : '$category $kind';
                        final isInc = kind == 'income';
                        setState(() {
                          _entries.insert(
                            0,
                            AccEntry(
                              date: DateTime.now(),
                              voucher:
                                  '#${isInc ? 'INC' : 'EXP'}-${DateTime.now().millisecondsSinceEpoch % 10000}',
                              particular: label,
                              type: kind,
                              account: method == 'Bank' ? 'Bank' : 'Cash',
                              method: method,
                              category: category,
                              debit: isInc ? amt : 0,
                              credit: isInc ? 0 : amt,
                            ),
                          );
                        });
                        await _persistEntries();
                        amountCtrl.clear();
                        noteCtrl.clear();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AccColors.ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        kind == 'income' ? 'Save Income' : 'Save Expense',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'No income or expense entries yet.',
                    style: TextStyle(color: AccColors.muted),
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AccColors.line),
                ),
                child: Column(
                  children: [
                    for (int i = 0; i < list.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: _txRow(list[i]),
                      ),
                      if (i != list.length - 1)
                        const Divider(height: 1, color: AccColors.line),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildClosingPage() {
    final actual = double.tryParse(_actualCashCtrl.text.trim()) ?? 0;
    final variance = actual - _cashBalance;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 100),
      children: [
        _statBox(
            'Expected Cash in Hand', _pkr(_cashBalance), AccColors.pastelBlue),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AccColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Counted Cash',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              TextField(
                controller: _actualCashCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Enter physical cash amount',
                  filled: true,
                  fillColor: AccColors.pillBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _closingNotesCtrl,
                decoration: InputDecoration(
                  hintText: 'Closing notes (optional)',
                  filled: true,
                  fillColor: AccColors.pillBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Variance',
                      style: TextStyle(
                          fontSize: 13.5, fontWeight: FontWeight.w600)),
                  Text(
                    _pkr(variance),
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: variance == 0 ? AccColors.green : AccColors.red,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _closings.insert(
                        0,
                        _ClosingRecord(
                          date: DateTime.now(),
                          expectedCash: _cashBalance,
                          actualCash: actual,
                          variance: variance,
                          notes: _closingNotesCtrl.text.trim(),
                        ),
                      );
                      _actualCashCtrl.clear();
                      _closingNotesCtrl.clear();
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Daily closing recorded')),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AccColors.ink,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: const Text('Submit Daily Closing',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        if (_closings.isNotEmpty) ...[
          const SizedBox(height: 16),
          const Text('Closing History',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          for (final c in _closings) ...[
            Container(
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AccColors.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dateStr(c.date),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('Expected: ${_pkr(c.expectedCash)}',
                          style: const TextStyle(
                              fontSize: 12, color: AccColors.muted)),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_pkr(c.actualCash),
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('Var: ${_pkr(c.variance)}',
                          style: TextStyle(
                              fontSize: 12,
                              color: c.variance == 0
                                  ? AccColors.green
                                  : AccColors.red)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  // ── BOTTOM NAVIGATION BAR WITH CENTER BLACK + FAB ─────────────────────
  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(top: BorderSide(color: AccColors.line)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            children: [
              _navBtn(Icons.home_outlined, Icons.home_rounded, 'Home', 0),
              _navBtn(Icons.search_rounded, Icons.search_rounded, 'Search', 1),
              Expanded(
                child: Center(
                  child: GestureDetector(
                    onTap: _openAddEntrySheet,
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: const BoxDecoration(
                        color: AccColors.ink,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.add_rounded,
                          color: Colors.white, size: 28),
                    ),
                  ),
                ),
              ),
              _navBtn(Icons.bar_chart_rounded, Icons.bar_chart_rounded,
                  'Analytics', 2),
              _navBtn(Icons.account_balance_outlined,
                  Icons.account_balance_rounded, 'Books', 3),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navBtn(IconData icon, IconData activeIcon, String label, int idx) {
    final active = _tab == idx;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tab = idx),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              active ? activeIcon : icon,
              size: 23,
              color: active ? AccColors.ink : AccColors.muted,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AccColors.ink : AccColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── ADD ENTRY SHEET (+) ───────────────────────────────────────────────
  Future<void> _openAddEntrySheet() async {
    String kind = 'expense'; // expense | income | cash_bank | supplier_payment
    String method = 'Cash';
    String cat = 'Utilities';
    final amtCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            ),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('Add Entry',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _segPill('Expense', kind == 'expense',
                          () => setModal(() => kind = 'expense')),
                      const SizedBox(width: 6),
                      _segPill('Income', kind == 'income',
                          () => setModal(() => kind = 'income')),
                      const SizedBox(width: 6),
                      _segPill('Cash/Bank', kind == 'cash_bank',
                          () => setModal(() => kind = 'cash_bank')),
                      const SizedBox(width: 6),
                      _segPill('Supplier Pay', kind == 'supplier_payment',
                          () => setModal(() => kind = 'supplier_payment')),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amtCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Amount (PKR)',
                    filled: true,
                    fillColor: AccColors.pillBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: cat,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Category',
                          filled: true,
                          fillColor: AccColors.pillBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: 'Utilities', child: Text('Utilities')),
                          DropdownMenuItem(
                              value: 'Shopping', child: Text('Shopping')),
                          DropdownMenuItem(value: 'Food', child: Text('Food')),
                          DropdownMenuItem(
                              value: 'Groceries', child: Text('Groceries')),
                          DropdownMenuItem(
                              value: 'Sales', child: Text('Sales')),
                          DropdownMenuItem(
                              value: 'Transfer', child: Text('Transfer')),
                          DropdownMenuItem(
                              value: 'Payables', child: Text('Payables')),
                          DropdownMenuItem(
                              value: 'Other', child: Text('Other')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModal(() => cat = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: method,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'Method',
                          filled: true,
                          fillColor: AccColors.pillBg,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                          DropdownMenuItem(value: 'Card', child: Text('Card')),
                          DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                        ],
                        onChanged: (v) {
                          if (v != null) setModal(() => method = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(
                    labelText: 'Merchant / Party / Description',
                    filled: true,
                    fillColor: AccColors.pillBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                      if (amt <= 0) return;
                      final isDebit = kind == 'income';
                      final entry = AccEntry(
                        date: DateTime.now(),
                        voucher:
                            'ACC-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
                        particular: descCtrl.text.trim().isEmpty
                            ? cat
                            : descCtrl.text.trim(),
                        type: kind,
                        account: kind == 'supplier_payment'
                            ? 'Payable'
                            : (method == 'Cash' ? 'Cash' : 'Bank'),
                        method: method,
                        category: kind == 'supplier_payment' ? 'Payables' : cat,
                        debit: isDebit ? amt : 0,
                        credit: isDebit ? 0 : amt,
                      );
                      setState(() => _entries.insert(0, entry));
                      await _persistEntries();
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AccColors.ink,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25),
                      ),
                    ),
                    child: const Text('Save Entry',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), () {
      amtCtrl.dispose();
      descCtrl.dispose();
    });
  }

  Future<void> _editOpeningBalance() async {
    final ctrl =
        TextEditingController(text: _openingBalance.toStringAsFixed(0));
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Opening Balance'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(hintText: 'Enter amount (PKR)'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(ctx, double.tryParse(ctrl.text.trim())),
            style: ElevatedButton.styleFrom(
                backgroundColor: AccColors.ink, foregroundColor: Colors.white),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    Future.delayed(const Duration(milliseconds: 350), ctrl.dispose);
    if (val != null && mounted) {
      setState(() => _openingBalance = val);
    }
  }

  void _showBalanceSummary() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Balance Breakdown',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            _sumLine('Opening Balance', _pkr(_openingBalance)),
            _sumLine('Cash in Hand', _pkr(_cashBalance)),
            _sumLine('Bank & Card', _pkr(_bankBalance)),
            _sumLine('Total Income (Debit)', _pkr(_totalDebit)),
            _sumLine('Total Expenses (Credit)', _pkr(_totalCredit)),
            const Divider(),
            _sumLine('Net Balance', _pkr(_netBalance), bold: true),
          ],
        ),
      ),
    );
  }

  Widget _sumLine(String label, String val, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontSize: 14,
                  fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                  color: bold ? AccColors.ink : AccColors.muted)),
          Text(val,
              style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                  color: AccColors.ink)),
        ],
      ),
    );
  }
}

// ── Pastel Donut Chart Painter ──────────────────────────────────────────
class _DonutPainter extends CustomPainter {
  final List<({double amount, Color color})> segments;
  const _DonutPainter({required this.segments});

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold(0.0, (s, e) => s + e.amount);
    if (total <= 0) return;

    const stroke = 34.0;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );

    double startAngle = -math.pi / 2;
    const gap = 0.04;
    for (final seg in segments) {
      final sweep = (seg.amount / total) * (2 * math.pi);
      final drawSweep =
          segments.length > 1 ? (sweep - gap).clamp(0.05, sweep) : sweep;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, drawSweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}
