import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter/material.dart';

class AccColors {
  static const brand = Color(0xFF014582);
  static const navy = Color(0xFF0B1B4D);
  static const navyDeep = Color(0xFF071236);
  static const accent = Color(0xFF2563EB);
  static const gold = Color(0xFFF5B642);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF10B981);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
  static const purple = Color(0xFF8B5CF6);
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

String _dateStr(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  return '${m[d.month - 1]} ${d.day}, ${d.year}';
}

// ── Models ────────────────────────────────────────────────────────────
class AccNavItem {
  final String key;
  final String label;
  final IconData icon;
  const AccNavItem(this.key, this.label, this.icon);
}

const _accNavItems = [
  AccNavItem('dashboard', 'Dashboard', Icons.dashboard_rounded),
  AccNavItem('daybook', 'Day Book', Icons.menu_book_rounded),
  AccNavItem('cashbook', 'Cash Book', Icons.payments_rounded),
  AccNavItem('bankbook', 'Bank Book', Icons.account_balance_rounded),
  AccNavItem('ledgers', 'Ledgers', Icons.library_books_rounded),
  AccNavItem('cash', 'Cash & Bank Entry', Icons.swap_horiz_rounded),
  AccNavItem('expenses', 'Income / Expense', Icons.receipt_long_rounded),
  AccNavItem('customers', 'Receivables', Icons.call_received_rounded),
  AccNavItem('suppliers', 'Payables', Icons.call_made_rounded),
  AccNavItem('closing', 'Daily Closing', Icons.lock_clock_rounded),
  AccNavItem('reports', 'Reports', Icons.bar_chart_rounded),
];

class AccEntry {
  final DateTime date;
  final String voucher;
  final String particular;
  final String type; // sale | expense | income | cash_bank | supplier_payment | customer_payment
  final String account; // Cash | Bank | Sales | Expense | Receivable | Payable
  final String method;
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
    this.debit = 0,
    this.credit = 0,
    this.party = '',
  });
}

class AccClosingSnapshot {
  final DateTime date;
  final double expectedCash;
  final double actualCash;
  final double variance;
  final String notes;

  const AccClosingSnapshot({
    required this.date,
    required this.expectedCash,
    required this.actualCash,
    required this.variance,
    this.notes = '',
  });
}

final _accEntries = <AccEntry>[
  AccEntry(
    date: DateTime.now().subtract(const Duration(minutes: 35)),
    voucher: 'INV-2041',
    particular: 'POS Sale — Walk-in Customer',
    type: 'sale',
    account: 'Cash',
    method: 'Cash',
    debit: 4250,
  ),
  AccEntry(
    date: DateTime.now().subtract(const Duration(hours: 2)),
    voucher: 'INV-2040',
    particular: 'POS Sale — Ayesha Traders',
    type: 'sale',
    account: 'Bank',
    method: 'Card',
    debit: 18900,
    party: 'Ayesha Traders',
  ),
  AccEntry(
    date: DateTime.now().subtract(const Duration(hours: 3)),
    voucher: 'EXP-104',
    particular: 'Electricity Bill — Store Counter',
    type: 'expense',
    account: 'Cash',
    method: 'Cash',
    credit: 6400,
    party: 'Utilities',
  ),
  AccEntry(
    date: DateTime.now().subtract(const Duration(hours: 5)),
    voucher: 'CB-019',
    particular: 'Cash deposit to bank',
    type: 'cash_bank',
    account: 'Bank',
    method: 'Bank',
    debit: 25000,
  ),
  AccEntry(
    date: DateTime.now().subtract(const Duration(days: 1)),
    voucher: 'SUP-082',
    particular: 'Payment to Metro Distribution',
    type: 'supplier_payment',
    account: 'Bank',
    method: 'Bank',
    credit: 32000,
    party: 'Metro Distribution',
  ),
  AccEntry(
    date: DateTime.now().subtract(const Duration(days: 2)),
    voucher: 'RCV-041',
    particular: 'Payment received from Ayesha Traders',
    type: 'customer_payment',
    account: 'Cash',
    method: 'Cash',
    debit: 15000,
    party: 'Ayesha Traders',
  ),
];

final _accReceivables = <({String name, String phone, double balance})>[
  (name: 'Ayesha Traders', phone: '0300 1234567', balance: 18900),
  (name: 'Hassan Store', phone: '0311 5558899', balance: 12400),
  (name: 'Faisal Electronics', phone: '0345 4441122', balance: 7500),
];

final _accPayables = <({String name, double balance})>[
  (name: 'Metro Distribution', balance: 28500),
  (name: 'ABC Textiles', balance: 14200),
  (name: 'TechSource', balance: 9800),
];

final _closingHistory = <AccClosingSnapshot>[
  AccClosingSnapshot(
    date: DateTime.now().subtract(const Duration(days: 1)),
    expectedCash: 48200,
    actualCash: 48000,
    variance: -200,
    notes: 'Minor change rounding',
  ),
];

// ── Accounts Module Screen (Separate module with its own Sidebar) ─────
class AccountsModuleScreen extends StatefulWidget {
  const AccountsModuleScreen({super.key});

  @override
  State<AccountsModuleScreen> createState() => _AccountsModuleScreenState();
}

class _AccountsModuleScreenState extends State<AccountsModuleScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _section = 'dashboard';
  String _period = 'month'; // today | month | all

  // Ledger state
  String _ledgerKind = 'cash';
  String _ledgerParty = '';

  // Cash & Bank form
  String _cashType = 'deposit';
  final _cashAmountCtrl = TextEditingController();
  final _cashNotesCtrl = TextEditingController();

  // Income / Expense form
  String _expKind = 'expense';
  String _expMethod = 'Cash';
  final _expCatCtrl = TextEditingController(text: 'Utilities');
  final _expAmtCtrl = TextEditingController();
  final _expDescCtrl = TextEditingController();

  // Supplier payment form
  final _supNameCtrl = TextEditingController();
  final _supAmtCtrl = TextEditingController();
  String _supMethod = 'Cash';
  final _supNotesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAccounts();
  }

  Future<void> _loadAccounts() async {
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
    if (!mounted || cached.isEmpty) return;
    setState(() {
      _accEntries
        ..clear()
        ..addAll(cached.map((e) => AccEntry(
              date: DateTime.tryParse(
                      (e['date'] ?? e['createdAt'] ?? '').toString()) ??
                  DateTime.now(),
              voucher: (e['voucher'] ?? e['id'] ?? '#POS').toString(),
              particular:
                  (e['particular'] ?? e['description'] ?? e['notes'] ?? 'Entry')
                      .toString(),
              type: (e['type'] ?? e['kind'] ?? 'expense').toString(),
              account: (e['account'] ?? e['category'] ?? 'Cash').toString(),
              method: (e['method'] ?? 'Cash').toString(),
              debit: double.tryParse('${e['debit'] ?? e['amount'] ?? 0}') ?? 0,
              credit: double.tryParse('${e['credit'] ?? 0}') ?? 0,
              party: (e['party'] ?? '').toString(),
            )));
    });
  }

  // Daily closing form
  final _closingActualCtrl = TextEditingController();
  final _closingNotesCtrl = TextEditingController();

  // Reports
  String _reportType = 'profit';

  // Customer ledger drill-down
  String? _selectedCustomer;

  bool get _wide => MediaQuery.sizeOf(context).width >= 900;

  @override
  void dispose() {
    _cashAmountCtrl.dispose();
    _cashNotesCtrl.dispose();
    _expCatCtrl.dispose();
    _expAmtCtrl.dispose();
    _expDescCtrl.dispose();
    _supNameCtrl.dispose();
    _supAmtCtrl.dispose();
    _supNotesCtrl.dispose();
    _closingActualCtrl.dispose();
    _closingNotesCtrl.dispose();
    super.dispose();
  }

  List<AccEntry> get _filteredEntries {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monthStart = DateTime(now.year, now.month, 1);
    return _accEntries.where((e) {
      if (_period == 'today') return !e.date.isBefore(today);
      if (_period == 'month') return !e.date.isBefore(monthStart);
      return true;
    }).toList();
  }

  double get _cashBalance {
    const opening = 25000.0;
    return opening +
        _accEntries
            .where((e) => e.account == 'Cash')
            .fold(0.0, (s, e) => s + e.debit - e.credit);
  }

  double get _bankBalance {
    const opening = 140000.0;
    return opening +
        _accEntries
            .where((e) => e.account == 'Bank')
            .fold(0.0, (s, e) => s + e.debit - e.credit);
  }

  double get _totalReceivables =>
      _accReceivables.fold(0.0, (s, c) => s + c.balance);

  double get _totalPayables => _accPayables.fold(0.0, (s, p) => s + p.balance);

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AccColors.red : null,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  void _selectSection(String key, {bool closeDrawer = false}) {
    setState(() {
      _section = key;
      _selectedCustomer = null;
    });
    if (closeDrawer) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AccColors.bg,
      drawer: _wide
          ? null
          : Drawer(
              width: 280,
              backgroundColor: AccColors.navy,
              shape: const RoundedRectangleBorder(),
              child: _sidebar(closeDrawer: true),
            ),
      body: Row(
        children: [
          if (_wide)
            SizedBox(
              width: 256,
              child: _sidebar(closeDrawer: false),
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _topBar(),
                  _filterBar(),
                  Expanded(child: _sectionBody()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Accounts Sidebar ────────────────────────────────────────────────
  Widget _sidebar({required bool closeDrawer}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AccColors.navy, AccColors.navyDeep],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AccColors.gold,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.account_balance_wallet_rounded,
                        color: AccColors.navy, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Accounts',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        Text('Ledgers & Books',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    if (closeDrawer) Navigator.of(context).pop();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                  label: const Text('Back to POS'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _accNavItems.length,
                itemBuilder: (_, i) {
                  final item = _accNavItems[i];
                  final active = _section == item.key;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          _selectSection(item.key, closeDrawer: closeDrawer),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          color: active ? AccColors.accent : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(item.icon,
                                size: 19,
                                color: active ? Colors.white : Colors.white60),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? Colors.white : Colors.white70,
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
          ],
        ),
      ),
    );
  }

  Widget _topBar() {
    final current = _accNavItems.firstWhere((i) => i.key == _section);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          if (!_wide)
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded, color: AccColors.navy),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Accounts · ${current.label}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AccColors.ink,
                  ),
                ),
                const Text(
                  'Ledgers, cash books & reports — offline first',
                  style: TextStyle(fontSize: 11.5, color: AccColors.muted),
                ),
              ],
            ),
          ),
          if (!_wide)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.point_of_sale_rounded, size: 17),
              label: const Text('POS'),
            ),
        ],
      ),
    );
  }

  Widget _filterBar() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      child: Row(
        children: [
          _periodChip('Today', 'today'),
          const SizedBox(width: 6),
          _periodChip('This month', 'month'),
          const SizedBox(width: 6),
          _periodChip('All', 'all'),
          const Spacer(),
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              setState(() {});
              _toast('Accounts refreshed');
            },
            icon: const Icon(Icons.refresh_rounded, color: AccColors.brand),
          ),
        ],
      ),
    );
  }

  Widget _periodChip(String label, String val) {
    final active = _period == val;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      selectedColor: AccColors.brand,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: active ? Colors.white : AccColors.ink,
      ),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _period = val),
    );
  }

  Widget _sectionBody() {
    return switch (_section) {
      'dashboard' => _dashboardView(),
      'daybook' => _dayBookView(),
      'cashbook' => _bookView('Cash'),
      'bankbook' => _bookView('Bank'),
      'ledgers' => _ledgersView(),
      'cash' => _cashEntryView(),
      'expenses' => _expensesView(),
      'customers' => _receivablesView(),
      'suppliers' => _payablesView(),
      'closing' => _closingView(),
      _ => _reportsView(),
    };
  }

  // ── 1. Dashboard ────────────────────────────────────────────────────
  Widget _dashboardView() {
    final rows = _filteredEntries;
    final sales = rows
        .where((e) => e.type == 'sale')
        .fold(0.0, (s, e) => s + e.debit);
    final expenses = rows
        .where((e) => e.type == 'expense')
        .fold(0.0, (s, e) => s + e.credit);
    final profit = sales - expenses;

    final kpis = [
      ('Cash in hand', _pkr(_cashBalance), AccColors.green),
      ('Bank balance', _pkr(_bankBalance), AccColors.brand),
      ('Receivables', _pkr(_totalReceivables), AccColors.orange),
      ('Payables', _pkr(_totalPayables), AccColors.red),
      ('Period sales', _pkr(sales), AccColors.accent),
      ('Period expenses', _pkr(expenses), AccColors.red),
      ('Net est.', _pkr(profit), AccColors.purple),
      ('Pending sync', '0', AccColors.muted),
    ];

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final cols = c.maxWidth >= 700 ? 4 : 2;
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
                      decoration: _cardDeco(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(k.$1,
                              style: const TextStyle(
                                  fontSize: 11.5, color: AccColors.muted)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(k.$2,
                                style: TextStyle(
                                    fontSize: 16.5,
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
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Recent activity',
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AccColors.ink)),
              const SizedBox(height: 10),
              for (final e in rows.take(6)) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dayBookView() {
    final rows = _filteredEntries;
    final totDr = rows.fold(0.0, (s, e) => s + e.debit);
    final totCr = rows.fold(0.0, (s, e) => s + e.credit);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(child: _miniKpi('Total Debit', _pkr(totDr), AccColors.green)),
            const SizedBox(width: 10),
            Expanded(child: _miniKpi('Total Credit', _pkr(totCr), AccColors.red)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Day Book',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                const Text('No records in this period.',
                    style: TextStyle(color: AccColors.muted))
              else
                for (final e in rows) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bookView(String account) {
    final opening = account == 'Cash' ? 25000.0 : 140000.0;
    final rows =
        _filteredEntries.where((e) => e.account == account).toList();
    final closing = account == 'Cash' ? _cashBalance : _bankBalance;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(child: _miniKpi('Opening', _pkr(opening), AccColors.ink)),
            const SizedBox(width: 8),
            Expanded(
                child: _miniKpi(
                    'Closing',
                    _pkr(closing),
                    closing >= 0 ? AccColors.green : AccColors.red)),
            const SizedBox(width: 8),
            Expanded(
                child: _miniKpi('Entries', '${rows.length}', AccColors.brand)),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$account Book',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              if (rows.isEmpty)
                const Text('No entries in this period.',
                    style: TextStyle(color: AccColors.muted))
              else
                for (final e in rows) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _ledgersView() {
    final rows = _filteredEntries.where((e) {
      return switch (_ledgerKind) {
        'cash' => e.account == 'Cash',
        'bank' => e.account == 'Bank',
        'sales' => e.type == 'sale',
        'expense' => e.type == 'expense',
        'customer' => _ledgerParty.isEmpty || e.party == _ledgerParty,
        'supplier' => _ledgerParty.isEmpty || e.party == _ledgerParty,
        _ => true,
      };
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Account Ledger',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _ledgerKind,
                isDense: true,
                decoration: _boxDeco(),
                items: const [
                  DropdownMenuItem(value: 'cash', child: Text('Cash in Hand')),
                  DropdownMenuItem(value: 'bank', child: Text('Bank')),
                  DropdownMenuItem(
                      value: 'sales', child: Text('Sales / Revenue')),
                  DropdownMenuItem(value: 'expense', child: Text('Expenses')),
                  DropdownMenuItem(value: 'customer', child: Text('Customer')),
                  DropdownMenuItem(value: 'supplier', child: Text('Supplier')),
                ],
                onChanged: (v) => setState(() {
                  _ledgerKind = v ?? 'cash';
                  _ledgerParty = '';
                }),
              ),
              if (_ledgerKind == 'customer' || _ledgerKind == 'supplier') ...[
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _ledgerParty.isEmpty ? null : _ledgerParty,
                  isDense: true,
                  hint: Text('Select $_ledgerKind...'),
                  decoration: _boxDeco(),
                  items: [
                    if (_ledgerKind == 'customer')
                      for (final c in _accReceivables)
                        DropdownMenuItem(value: c.name, child: Text(c.name))
                    else
                      for (final s in _accPayables)
                        DropdownMenuItem(value: s.name, child: Text(s.name)),
                  ],
                  onChanged: (v) => setState(() => _ledgerParty = v ?? ''),
                ),
              ],
              const SizedBox(height: 12),
              if (rows.isEmpty)
                const Text('No ledger lines in this period.',
                    style: TextStyle(color: AccColors.muted))
              else
                for (final e in rows) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  // ── 6. Cash & Bank Entry ────────────────────────────────────────────
  Widget _cashEntryView() {
    final entries =
        _accEntries.where((e) => e.type == 'cash_bank').toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Cash & Bank Entry',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _cashType,
                isDense: true,
                decoration: _boxDeco(),
                items: const [
                  DropdownMenuItem(
                      value: 'deposit', child: Text('Cash deposit to bank')),
                  DropdownMenuItem(
                      value: 'withdrawal',
                      child: Text('Cash withdrawal from bank')),
                  DropdownMenuItem(
                      value: 'transfer', child: Text('Transfer (cash ↔ bank)')),
                ],
                onChanged: (v) => setState(() => _cashType = v ?? 'deposit'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cashAmountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _boxDeco(hint: 'Amount *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cashNotesCtrl,
                decoration: _boxDeco(hint: 'Notes / reference'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    final amt = double.tryParse(_cashAmountCtrl.text.trim()) ?? 0;
                    if (amt <= 0) {
                      _toast('Enter a valid amount', isError: true);
                      return;
                    }
                    final isDeposit = _cashType == 'deposit';
                    setState(() {
                      _accEntries.insert(
                        0,
                        AccEntry(
                          date: DateTime.now(),
                          voucher: 'CB-${100 + _accEntries.length}',
                          particular: _cashNotesCtrl.text.trim().isNotEmpty
                              ? _cashNotesCtrl.text.trim()
                              : (isDeposit
                                  ? 'Cash deposit to bank'
                                  : 'Cash withdrawal from bank'),
                          type: 'cash_bank',
                          account: isDeposit ? 'Bank' : 'Cash',
                          method: isDeposit ? 'Bank' : 'Cash',
                          debit: amt,
                        ),
                      );
                      _cashAmountCtrl.clear();
                      _cashNotesCtrl.clear();
                    });
                    _toast('Cash & bank entry saved');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AccColors.brand,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save entry',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Recent Cash & Bank Entries',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final e in entries) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _expensesView() {
    final entries = _accEntries
        .where((e) => e.type == 'expense' || e.type == 'income')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Income & Expenses',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _expKind,
                      isDense: true,
                      decoration: _boxDeco(),
                      items: const [
                        DropdownMenuItem(
                            value: 'expense', child: Text('Expense')),
                        DropdownMenuItem(
                            value: 'income', child: Text('Other income')),
                      ],
                      onChanged: (v) =>
                          setState(() => _expKind = v ?? 'expense'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _expMethod,
                      isDense: true,
                      decoration: _boxDeco(),
                      items: const [
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                        DropdownMenuItem(value: 'Card', child: Text('Card')),
                      ],
                      onChanged: (v) =>
                          setState(() => _expMethod = v ?? 'Cash'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _expCatCtrl,
                decoration: _boxDeco(hint: 'Category (e.g. Utilities, Rent)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _expAmtCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _boxDeco(hint: 'Amount *'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _expDescCtrl,
                decoration: _boxDeco(hint: 'Description *'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    final amt = double.tryParse(_expAmtCtrl.text.trim()) ?? 0;
                    final desc = _expDescCtrl.text.trim();
                    if (amt <= 0 || desc.isEmpty) {
                      _toast('Amount and description are required',
                          isError: true);
                      return;
                    }
                    final isExp = _expKind == 'expense';
                    setState(() {
                      _accEntries.insert(
                        0,
                        AccEntry(
                          date: DateTime.now(),
                          voucher:
                              '${isExp ? 'EXP' : 'INC'}-${105 + _accEntries.length}',
                          particular: '${_expCatCtrl.text.trim()}: $desc',
                          type: _expKind,
                          account: _expMethod == 'Cash' ? 'Cash' : 'Bank',
                          method: _expMethod,
                          debit: isExp ? 0 : amt,
                          credit: isExp ? amt : 0,
                          party: _expCatCtrl.text.trim(),
                        ),
                      );
                      _expAmtCtrl.clear();
                      _expDescCtrl.clear();
                    });
                    _toast('Saved');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AccColors.brand,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save entry',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('History',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final e in entries) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _receivablesView() {
    if (_selectedCustomer != null) {
      final rows =
          _accEntries.where((e) => e.party == _selectedCustomer).toList();
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _cardDeco(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('$_selectedCustomer — Ledger',
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _selectedCustomer = null),
                      child: const Text('Back to list'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (rows.isEmpty)
                  const Text('No ledger entries.',
                      style: TextStyle(color: AccColors.muted))
                else
                  for (final e in rows) _entryTile(e),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _miniKpi(
            'Total Receivables', _pkr(_totalReceivables), AccColors.orange),
        const SizedBox(height: 12),
        for (final c in _accReceivables)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _selectedCustomer = c.name),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: _cardDeco(),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w700)),
                          Text(c.phone,
                              style: const TextStyle(
                                  fontSize: 12, color: AccColors.muted)),
                        ],
                      ),
                    ),
                    Text(_pkr(c.balance),
                        style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: AccColors.red)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _payablesView() {
    final payments =
        _accEntries.where((e) => e.type == 'supplier_payment').toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        _miniKpi('Total Payables', _pkr(_totalPayables), AccColors.red),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Record supplier payment',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              TextField(
                controller: _supNameCtrl,
                decoration: _boxDeco(hint: 'Supplier name *'),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _supAmtCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: _boxDeco(hint: 'Amount *'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _supMethod,
                      isDense: true,
                      decoration: _boxDeco(),
                      items: const [
                        DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                        DropdownMenuItem(value: 'Card', child: Text('Card')),
                      ],
                      onChanged: (v) =>
                          setState(() => _supMethod = v ?? 'Cash'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _supNotesCtrl,
                decoration: _boxDeco(hint: 'Reference / notes'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    final sup = _supNameCtrl.text.trim();
                    final amt = double.tryParse(_supAmtCtrl.text.trim()) ?? 0;
                    if (sup.isEmpty || amt <= 0) {
                      _toast('Supplier name and amount are required',
                          isError: true);
                      return;
                    }
                    setState(() {
                      _accEntries.insert(
                        0,
                        AccEntry(
                          date: DateTime.now(),
                          voucher: 'SUP-${100 + _accEntries.length}',
                          particular: 'Payment to $sup',
                          type: 'supplier_payment',
                          account: _supMethod == 'Cash' ? 'Cash' : 'Bank',
                          method: _supMethod,
                          credit: amt,
                          party: sup,
                        ),
                      );
                      _supNameCtrl.clear();
                      _supAmtCtrl.clear();
                      _supNotesCtrl.clear();
                    });
                    _toast('Supplier payment saved');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AccColors.brand,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save payment',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Supplier payment history',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (final e in payments) _entryTile(e),
            ],
          ),
        ),
      ],
    );
  }

  Widget _closingView() {
    final expected = _cashBalance;
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Daily cash closing',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text('Expected drawer cash: ${_pkr(expected)}',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AccColors.brand)),
              const SizedBox(height: 12),
              TextField(
                controller: _closingActualCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: _boxDeco(hint: 'Actual closing cash'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _closingNotesCtrl,
                decoration: _boxDeco(hint: 'Notes'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: ElevatedButton(
                  onPressed: () {
                    final actual =
                        double.tryParse(_closingActualCtrl.text.trim()) ??
                            expected;
                    setState(() {
                      _closingHistory.insert(
                        0,
                        AccClosingSnapshot(
                          date: DateTime.now(),
                          expectedCash: expected,
                          actualCash: actual,
                          variance: actual - expected,
                          notes: _closingNotesCtrl.text.trim(),
                        ),
                      );
                      _closingActualCtrl.clear();
                      _closingNotesCtrl.clear();
                    });
                    _toast('Closing snapshot saved');
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AccColors.brand,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Save closing snapshot',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final c in _closingHistory)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: _cardDeco(),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_dateStr(c.date),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          'Expected ${_pkr(c.expectedCash)} · Actual ${_pkr(c.actualCash)}',
                          style: const TextStyle(
                              fontSize: 12, color: AccColors.muted)),
                    ],
                  ),
                ),
                Text(
                  '${c.variance >= 0 ? '+' : ''}${_pkr(c.variance)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: c.variance >= 0 ? AccColors.green : AccColors.red,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ── 11. Accounts Reports ────────────────────────────────────────────
  Widget _reportsView() {
    final rows = _filteredEntries;
    final sales = rows
        .where((e) => e.type == 'sale')
        .fold(0.0, (s, e) => s + e.debit);
    final expenses = rows
        .where((e) => e.type == 'expense')
        .fold(0.0, (s, e) => s + e.credit);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: _cardDeco(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Accounts reports',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _reportType,
                isDense: true,
                decoration: _boxDeco(),
                items: const [
                  DropdownMenuItem(
                      value: 'profit', child: Text('Profit summary')),
                  DropdownMenuItem(value: 'cashflow', child: Text('Cash flow')),
                  DropdownMenuItem(
                      value: 'trial', child: Text('Account balances')),
                ],
                onChanged: (v) => setState(() => _reportType = v ?? 'profit'),
              ),
              const SizedBox(height: 14),
              if (_reportType == 'profit') ...[
                _kv('Period Sales', _pkr(sales)),
                _kv('Period Expenses', _pkr(expenses)),
                _kv('Net Profit Est.', _pkr(sales - expenses)),
              ] else if (_reportType == 'cashflow') ...[
                _kv(
                    'Total Cash In',
                    _pkr(rows
                        .where((e) => e.account == 'Cash')
                        .fold(0.0, (s, e) => s + e.debit))),
                _kv(
                    'Total Cash Out',
                    _pkr(rows
                        .where((e) => e.account == 'Cash')
                        .fold(0.0, (s, e) => s + e.credit))),
                _kv('Cash in Hand', _pkr(_cashBalance)),
              ] else ...[
                _kv('Cash in Hand', _pkr(_cashBalance)),
                _kv('Bank Balance', _pkr(_bankBalance)),
                _kv('Accounts Receivable', _pkr(_totalReceivables)),
                _kv('Accounts Payable', _pkr(_totalPayables)),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _kv(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: const TextStyle(fontSize: 13, color: AccColors.muted)),
          Text(v,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _entryTile(AccEntry e) {
    final isDr = e.debit > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AccColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AccColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.particular,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                Text('${_dateStr(e.date)} · ${e.voucher} · ${e.account}',
                    style: const TextStyle(
                        fontSize: 11, color: AccColors.muted)),
              ],
            ),
          ),
          Text(
            isDr ? '+${_pkr(e.debit)}' : '-${_pkr(e.credit)}',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: isDr ? AccColors.green : AccColors.red,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniKpi(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11.5, color: AccColors.muted)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w800, color: color)),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDeco() {
    return BoxDecoration(
      color: AccColors.card,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AccColors.line),
    );
  }

  InputDecoration _boxDeco({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AccColors.muted),
      filled: true,
      fillColor: AccColors.bg,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AccColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AccColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AccColors.brand),
      ),
    );
  }
}
