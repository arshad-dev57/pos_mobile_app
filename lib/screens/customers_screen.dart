import '../widgets/customer_input_decoration.dart';
import '../widgets/party_list_tile.dart';
import '../widgets/load_more_list.dart';
import '../widgets/party_selection.dart';
import 'package:uuid/uuid.dart';
import 'sell_screen.dart';
import 'party_ledger_screen.dart';
import 'dart:async';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/optical_customer_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class CustColors {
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
  static const pastelPalette = [
    Color(0xFFBCE3F7),
    Color(0xFFFDF196),
    Color(0xFFC9F2A8),
    Color(0xFFC5B9F5),
    Color(0xFFF9B994),
  ];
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

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+'));
  final out = parts.take(2).map((w) => w.isNotEmpty ? w[0] : '').join();
  return out.toUpperCase().isEmpty ? '?' : out.toUpperCase();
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

String _dateOnly(DateTime d) {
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
  return '${m[d.month - 1]} ${d.day}, ${d.year}';
}

// ── Models ────────────────────────────────────────────────────────────
class CustLedger {
  final DateTime date;
  final String label;
  final String reference;
  final String kind; // POINTS | CREDIT | ACCOUNT
  final int points;
  final double amount;
  const CustLedger({
    required this.date,
    required this.label,
    this.reference = '',
    required this.kind,
    this.points = 0,
    this.amount = 0,
  });
}

class CustPurchase {
  final DateTime date;
  final String invoice;
  final String methods;
  final int itemsCount;
  final double total;
  final int loyaltyEarned;
  const CustPurchase({
    required this.date,
    required this.invoice,
    required this.methods,
    required this.itemsCount,
    required this.total,
    this.loyaltyEarned = 0,
  });
}

class CustReturnRow {
  final DateTime date;
  final String invoice;
  final String refundMethod;
  final double amount;
  const CustReturnRow({
    required this.date,
    required this.invoice,
    required this.refundMethod,
    required this.amount,
  });
}

class PosCustomer {
  final List<Object?> extraSearchFields;
  final List<Object?> extraPhones;
  String id;
  String name;
  String phone;
  String email;
  String companyName;
  String taxId;
  String notes;
  String customerNumber;
  double creditLimit;
  String creditPolicy; // WARN | BLOCK | ALLOW
  double points;
  double storeCredit;
  double accountBalance;
  double receivableAmount;
  double totalSpent;
  int visits;
  DateTime? lastVisit;
  Map<String, dynamic>? opticalProfile;
  List<CustLedger> activity;
  List<CustPurchase> purchases;
  List<CustReturnRow> returns;

  PosCustomer({
    this.extraSearchFields = const [],
    this.extraPhones = const [],
    required this.id,
    required this.name,
    this.phone = '',
    this.email = '',
    this.companyName = '',
    this.taxId = '',
    this.notes = '',
    this.customerNumber = '',
    this.creditLimit = 0,
    this.creditPolicy = 'WARN',
    this.points = 0,
    this.storeCredit = 0,
    this.accountBalance = 0,
    this.receivableAmount = 0,
    this.totalSpent = 0,
    this.visits = 0,
    this.lastVisit,
    this.opticalProfile,
    List<CustLedger>? activity,
    List<CustPurchase>? purchases,
    List<CustReturnRow>? returns,
  }) : activity = activity ?? [],
       purchases = purchases ?? [],
       returns = returns ?? [];

  double get avgTicket => visits > 0 ? totalSpent / visits : 0;
}

// ── Customers Screen ──────────────────────────────────────────────────
class CustomersScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  final bool accountList, receivablesOnly;
  final Future<void> Function(String customerId)? onCustomerTap;

  const CustomersScreen({super.key, this.embedded = true, this.onBack})
    : accountList = false,
      receivablesOnly = false,
      onCustomerTap = null;

  const CustomersScreen.accountList({
    super.key,
    this.receivablesOnly = false,
    this.onCustomerTap,
  }) : embedded = true,
       onBack = null,
       accountList = true;

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> with PartySelection<CustomersScreen> {
  final _customers = <PosCustomer>[];
  final _searchCtrl = TextEditingController();
  final _detailRev = ValueNotifier<int>(0);
  String _search = '';
  String _filter = 'all'; // all | owes | credit | points
  PosCustomer? _selected;
  bool _searching = false;
  bool _openingParty = false;
  bool _loadingCustomers = true;
  String? _loadError;
  int _loadRevision = 0;
  int _page = 0, _total = 0;
  bool _hasMore = false, _loadingMore = false, _moreFailed = false;
  Timer? _searchTimer;
  void _changeSearch(String value) {
    _search = value.trim();
    _loadRevision++;
    _hasMore = false;
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 220), _loadCustomers);
  }

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);
  static const _filters = {
    'all': 'All',
    'owes': 'Owes',
  };

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers({bool append = false}) async {
    if (append && (!_hasMore || _loadingMore || _loadingCustomers)) return;
    _searchTimer?.cancel();
    final requested = append ? _page + 1 : 1;
    setState(() {
      _loadingMore = append;
      _moreFailed = false;
      _loadingCustomers = !append;
    });
    final revision = ++_loadRevision;
    final List<Map<String, dynamic>> rows;
    try {
      final body = await PosDataService.instance.liveCustomerPage(
        requested,
        _search,
        widget.receivablesOnly ? 'owes' : _filter,
        stillCurrent: () => mounted && revision == _loadRevision,
      );
      if (!mounted || revision != _loadRevision) return;
      rows = List<Map<String, dynamic>>.from(body['data']);
      final candidates = body['pagination']['total'] as int;
      _total = body['filteredOnDevice'] == true ? (append ? _customers.length : 0) + rows.length : candidates;
      _hasMore = requested * 20 < candidates;
      _page = requested;
    } catch (e) {
      if (mounted && revision == _loadRevision) {
        setState(() {
          _loadingMore = false;
          if (append) {
            _moreFailed = true;
            return;
          }
          _hasMore = false;
          _customers.clear();
          _selected = null;
          _loadingCustomers = false;
          _loadError = 'Live customer balances unavailable. ${e is StateError ? e.message : e}';
        });
        _detailRev.value++;
      }
      return;
    }
    if (!mounted || revision != _loadRevision) return;
    setState(() {
      _loadError = null;
      _loadingCustomers = false;
      _loadingMore = false;
      if (!append) _customers.clear();
      final ids = _customers.map((c) => c.id).toSet();
      _customers.addAll(
        rows
            .where((r) => ids.add(r['id'] as String))
            .map(
              (c) => PosCustomer(
                extraSearchFields: [c['code'], c['address'], c['city']],
                extraPhones: [c['mobile'], c['alternatePhone']],
                id: (c['id'] ?? c['_id'] ?? '').toString(),
                name: (c['name'] ?? 'Customer').toString(),
                phone: (c['phone'] ?? '').toString(),
                email: (c['email'] ?? '').toString(),
                companyName: (c['companyName'] ?? c['company'] ?? '')
                    .toString(),
                taxId: (c['taxId'] ?? '').toString(),
                notes: (c['notes'] ?? '').toString(),
                customerNumber: (c['customerNumber'] ?? '').toString(),
                creditLimit: double.tryParse('${c['creditLimit'] ?? 0}') ?? 0,
                creditPolicy: (c['creditPolicy'] ?? 'WARN').toString(),
                points:
                    double.tryParse(
                      '${c['loyaltyPoints'] ?? c['points'] ?? 0}',
                    ) ??
                    0,
                storeCredit: double.tryParse('${c['storeCredit'] ?? 0}') ?? 0,
                activity: [
                  for (final inv
                      in (c['posCreditInvoices'] as List? ?? const [])
                          .whereType<Map>())
                    CustLedger(
                      date:
                          DateTime.tryParse('${inv['createdAt']}')?.toLocal() ??
                          DateTime.now(),
                      label: inv['payment'] == true
                          ? 'Payment received'
                          : 'Sale on account',
                      reference: '${inv['reference']}',
                      kind: 'ACCOUNT',
                      amount:
                          (inv['charge'] as num).toDouble() -
                          (inv['refunded'] as num).toDouble(),
                    ),
                ]..sort((a, b) => b.date.compareTo(a.date)),
                accountBalance:
                    double.tryParse('${c['accountBalance'] ?? 0}') ?? 0,
                receivableAmount:
                    double.tryParse(
                      '${c['receivableAmount'] ?? c['openingReceivable'] ?? 0}',
                    ) ??
                    0,
                totalSpent: double.tryParse('${c['totalSpent'] ?? 0}') ?? 0,
                visits:
                    int.tryParse('${c['totalOrders'] ?? c['visits'] ?? 0}') ??
                    0,
                opticalProfile: c['opticalProfile'] is Map
                    ? Map<String, dynamic>.from(c['opticalProfile'] as Map)
                    : null,
              ),
            ),
      );
      _selected = _customers
          .where((row) => row.id == _selected?.id)
          .firstOrNull;
    });
    _detailRev.value++;
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    _searchCtrl.dispose();
    _detailRev.dispose();
    super.dispose();
  }

  List<PosCustomer> get _visible => _customers;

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

  int get _owingCount =>
      _customers.where((c) => c.accountBalance > 0.009).length;

  double get _receivablesTotal => _customers
      .where((customer) => customer.accountBalance > 0.009)
      .fold(0.0, (sum, customer) => sum + customer.accountBalance);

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

  Future<void> _chooseFilter() async {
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
                'Customer filter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              for (final e in _filters.entries)
                ListTile(
                  selected: e.key == _filter,
                  selectedColor: _blue,
                  leading: Icon(
                    e.key == _filter
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(e.value),
                  trailing: e.key==_filter ? Text('$_total') : null,
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _filter) return;
    setState(() => _filter = choice);
    await _loadCustomers();
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: pickedParties.isNotEmpty ? selectionBar(supplier:false,reload:_loadCustomers) : widget.accountList
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              foregroundColor: _ink,
              titleSpacing: 0,
              centerTitle: false,
              leading: BackButton(onPressed: widget.onBack),
              title: _searching
                  ? TextField(
                      controller: _searchCtrl,
                      autofocus: true,
                      onChanged: _changeSearch,
                      decoration: const InputDecoration(
                        hintText: 'Name, phone, email or customer no.',
                        hintStyle: TextStyle(fontSize: 14),
                        border: InputBorder.none,
                      ),
                    )
                  : const Text(
                      'All Parties',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
              actions: [
                IconButton(
                  tooltip: _searching ? 'Close search' : 'Search',
                  icon: Icon(
                    _searching ? Icons.close : Icons.search,
                    color: _hint,
                  ),
                  onPressed: () {
                    if (_searching) {
                      _searchCtrl.clear();
                      _changeSearch('');
                    }
                    setState(() => _searching = !_searching);
                  },
                ),
              ],
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          widget.accountList || MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: () => _openCustomerForm(null),
              icon: const Icon(Icons.add),
              label: const Text(
                'Add new party',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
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
                  child: Row(
                    children: [
                      const Icon(Icons.search, color: _blue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: _changeSearch,
                          decoration: const InputDecoration(
                            hintText: 'Search Parties',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      if (!widget.accountList)
                        IconButton(
                          onPressed: _chooseFilter,
                          tooltip: 'Filter parties',
                          icon: const Icon(
                            Icons.filter_alt_outlined,
                            color: _blue,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.receivablesOnly && !_loadingCustomers)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Text(
                  '$_owingCount ${_owingCount == 1 ? 'customer' : 'customers'} · ${_pkr(_receivablesTotal)} due in this list',
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Expanded(
              child: _wide && !widget.accountList
                  ? _tabletBody()
                  : _customerList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabletBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(flex: 11, child: _customerList()),
        Container(width: 1, color: const Color(0x33FFFFFF)),
        SizedBox(
          width: MediaQuery.sizeOf(context).width >= 1100 ? 420 : 370,
          child: ColoredBox(color: Colors.white, child: _detailPane()),
        ),
      ],
    );
  }

  // ── List ────────────────────────────────────────────────────────────
  Widget _customerList() {
    final rows = _visible;
    if (_loadingCustomers) {
      return const Center(child: CircularProgressIndicator());
    }
    if (rows.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadCustomers,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _loadError ??
                    (_hasMore ? 'No matching balances on this page.' : _search.isNotEmpty
                        ? 'No matching customers.'
                        : widget.receivablesOnly
                        ? 'No customers with an outstanding balance.'
                        : 'No customers found.'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: CustColors.muted),
              ),
            ),
            if (_hasMore || _loadError != null)
              TextButton(
                onPressed: _loadingMore ? null : () => _loadCustomers(append: _hasMore),
                child: Text(_loadingMore ? 'Loading…' : _hasMore ? 'Check next customers' : 'Retry'),
              ),
          ],
        ),
      );
    }
    return LoadMoreList(
      onLoadMore: _hasMore && !_loadingMore && !_moreFailed
          ? () => _loadCustomers(append: true)
          : null,
      child: RefreshIndicator(
        onRefresh: _loadCustomers,
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
          itemCount: rows.length + (_loadingMore || _moreFailed ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 1),
          itemBuilder: (_, i) => i < rows.length
              ? _customerTile(rows[i])
              : LoadMoreFooter(
                  loading: _loadingMore,
                  onRetry: () => _loadCustomers(append: true),
                ),
        ),
      ),
    );
  }

  Widget _customerTile(PosCustomer c) {
    return PartyListTile(
      name: c.name,
      subtitle: c.lastVisit == null ? c.phone : _dateOnly(c.lastVisit!),
      receivable: c.accountBalance,
      selecting: pickedParties.isNotEmpty,
      selected: pickedParties.containsKey(c.id),
      detailsLabel: 'Customer details',
      onDetails: widget.accountList ? null : () => _openDetailSheet(c),
      onLongPress: () => toggleParty(c.id, c.name),
      onTap: () async {
          if (pickedParties.isNotEmpty) {toggleParty(c.id,c.name);return;}
          if (_openingParty) return;
          _openingParty = true;
          try {
            final select = widget.onCustomerTap;
            if (select != null) {
              await select(c.id);
            } else {
              await PartyLedgerScreen.open(context, 'customer', c.id);
            }
            if (mounted) await _loadCustomers();
          } finally {
            _openingParty = false;
          }
        },
    );
  }

  Widget _avatar(String name, {double size = 42}) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xffedf6ff),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _initials(name),
        style: TextStyle(
          color: _blue,
          fontWeight: FontWeight.w800,
          fontSize: size * 0.34,
        ),
      ),
    );
  }

  // ── Detail (tablet side pane) ───────────────────────────────────────
  Widget _detailPane() {
    final c = _selected;
    if (c == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_outline_rounded,
                size: 48,
                color: CustColors.line,
              ),
              const SizedBox(height: 10),
              const Text(
                'Select a customer to see their account',
                textAlign: TextAlign.center,
                style: TextStyle(color: CustColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }
    return _detailBody(c);
  }

  void _openDetailSheet(PosCustomer c) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.9,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Customer account',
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
              Expanded(
                child: ValueListenableBuilder<int>(
                  valueListenable: _detailRev,
                  builder: (_, _, _) {
                    final live = _customers.where((row) => row.id == c.id).firstOrNull;
                    return live == null
                        ? Center(child: Text(_loadError ?? 'Customer no longer available.'))
                        : _detailBody(live);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailBody(PosCustomer c) {
    final owed = c.accountBalance;
    final available = c.creditLimit > 0 ? c.creditLimit - owed : double.nan;
    return DefaultTabController(
      length: 3,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              _avatar(c.name, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: CustColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        c.customerNumber,
                        c.phone,
                        c.email,
                        c.companyName,
                      ].where((v) => v.isNotEmpty).join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: CustColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                height: 36,
                child: OutlinedButton(
                  onPressed: () => _openCustomerForm(c),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: CustColors.brand,
                    side: const BorderSide(color: CustColors.brand),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text('Edit'),
                ),
              ),
            ],
          ),
          if (AuthController.instance.isOpticalPos) ...[
            const SizedBox(height: 10),
            Text(
              OpticalCustomerFormState.summary(c.opticalProfile).isEmpty
                  ? 'No optical profile yet'
                  : OpticalCustomerFormState.summary(c.opticalProfile),
              style: const TextStyle(fontSize: 12.5, color: CustColors.muted),
            ),
          ],
          const SizedBox(height: 14),
          // Balances
          Row(
            children: [
              Expanded(
                child: _balanceCard(
                  'Store credit',
                  _pkr(c.storeCredit),
                  'available to spend',
                  color: CustColors.green,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _balanceCard(
                  owed < -0.009 ? 'Account in credit' : 'Balance due',
                  _pkr(owed.abs()),
                  c.creditLimit > 0
                      ? 'limit ${_pkr(c.creditLimit)} · '
                            '${available >= 0 ? '${_pkr(available)} free' : '${_pkr(-available)} over'}'
                      : 'no credit limit set',
                  color: owed > 0.009 ? CustColors.red : CustColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Actions
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _actionBtn('Start sale', Icons.point_of_sale_rounded, () async {
                if (!AuthController.instance.canViewNavIndex(1)) {
                  _toast('You do not have permission for New Sale');
                  return;
                }
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SellScreen(
                      embedded: false,
                      initialCustomer: {
                        'id': c.id,
                        'name': c.name,
                        'phone': c.phone,
                        'accountBalance': c.accountBalance,
                      },
                    ),
                  ),
                );
                if (!mounted) return;
                await _loadCustomers();
                if (!mounted) return;
                final updated = _customers
                    .where((row) => row.id == c.id)
                    .firstOrNull;
                if (updated != null) {
                  setState(() => _selected = updated);
                  _detailRev.value++;
                }
              }),
              _actionBtn(
                'Receive payment',
                Icons.payments_outlined,
                owed > 0.009 ? () => _openLedgerSheet(c, 'PAYMENT') : null,
              ),
              _actionBtn(
                'Issue store credit',
                Icons.redeem_rounded,
                () => _openLedgerSheet(c, 'CREDIT'),
              ),
              _actionBtn(
                'View ledger',
                Icons.receipt_long_outlined,
                () => PartyLedgerScreen.open(context, 'customer', c.id),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Stats
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: CustColors.bg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CustColors.line),
            ),
            child: Row(
              children: [
                _stat('Visits', '${c.visits}'),
                _stat('Total spent', _pkr(c.totalSpent)),
                _stat('Avg. ticket', _pkr(c.avgTicket)),
                _stat(
                  'Last visit',
                  c.lastVisit == null ? '—' : _dateOnly(c.lastVisit!),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Subtabs
          Container(
            decoration: BoxDecoration(
              color: CustColors.bg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              labelColor: CustColors.brand,
              unselectedLabelColor: CustColors.muted,
              indicatorColor: CustColors.brand,
              indicatorWeight: 3,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: [
                const Tab(text: 'Account activity'),
                Tab(text: 'Purchases (${c.purchases.length})'),
                Tab(text: 'Returns (${c.returns.length})'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 220,
            child: TabBarView(
              children: [_ledgerTable(c), _purchasesTable(c), _returnsTable(c)],
            ),
          ),
        ],
      ),
    );
  }

  Widget _balanceCard(
    String label,
    String value,
    String sub, {
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CustColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CustColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11.5, color: CustColors.muted),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: CustColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(String label, IconData icon, VoidCallback? onTap) {
    return SizedBox(
      height: 38,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: CustColors.brand,
          side: const BorderSide(color: CustColors.line),
          textStyle: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: CustColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: CustColors.muted),
          ),
        ],
      ),
    );
  }

  Widget _ledgerTable(PosCustomer c) {
    final entries = c.activity.where((e) => e.kind != 'POINTS').toList();
    if (entries.isEmpty) return _emptySub('No account activity yet.');
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: entries.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: CustColors.line),
      itemBuilder: (_, i) {
        final e = entries[i];
        final value = e.kind == 'POINTS'
            ? '${e.points > 0 ? '+' : ''}${e.points} pts'
            : '${e.amount > 0 ? '+' : '−'}${_pkr(e.amount.abs())}';
        final tone =
            (e.kind == 'ACCOUNT'
                ? e.amount < 0
                : (e.points > 0 || e.amount > 0))
            ? CustColors.green
            : CustColors.red;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  _when(e.date),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: CustColors.muted,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      e.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (e.reference.isNotEmpty && e.reference != e.label)
                      Text(
                        e.reference,
                        style: const TextStyle(
                          fontSize: 11,
                          color: CustColors.muted,
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: tone,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _purchasesTable(PosCustomer c) {
    if (c.purchases.isEmpty) {
      return _emptySub('No purchases on this terminal yet.');
    }
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: c.purchases.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: CustColors.line),
      itemBuilder: (_, i) {
        final p = c.purchases[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  _when(p.date),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: CustColors.muted,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.invoice,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      p.methods,
                      style: const TextStyle(
                        fontSize: 11,
                        color: CustColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${p.itemsCount} items',
                style: const TextStyle(fontSize: 12, color: CustColors.muted),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _pkr(p.total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: CustColors.brand,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _returnsTable(PosCustomer c) {
    if (c.returns.isEmpty) return _emptySub('No returns.');
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: c.returns.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: CustColors.line),
      itemBuilder: (_, i) {
        final r = c.returns[i];
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 110,
                child: Text(
                  _when(r.date),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: CustColors.muted,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  r.invoice,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                r.refundMethod,
                style: const TextStyle(fontSize: 12, color: CustColors.muted),
              ),
              const SizedBox(width: 12),
              Text(
                '−${_pkr(r.amount)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: CustColors.red,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _emptySub(String msg) {
    return Center(
      child: Text(
        msg,
        textAlign: TextAlign.center,
        style: const TextStyle(color: CustColors.muted, fontSize: 13),
      ),
    );
  }

  // ── Sheets (forms) ──────────────────────────────────────────────────
  Future<void> _openCustomerForm(PosCustomer? existing) async {
    final c = existing;
    final isNew = c == null;
    final isOptical = AuthController.instance.isOpticalPos;
    var previewNumber = c?.customerNumber ?? '';
    if (isNew) {
      previewNumber = await PosDataService.instance.nextCustomerNumber();
    }
    if (!mounted) return;

    final idCtrl = TextEditingController(
      text: previewNumber.isEmpty ? 'Auto-generated' : previewNumber,
    );
    final receivableSeed = c?.receivableAmount ?? 0.0;
    final receivableCtrl = TextEditingController(
      text: receivableSeed.toStringAsFixed(2),
    );
    final nameCtrl = TextEditingController(text: c?.name ?? '');
    final phoneCtrl = TextEditingController(text: c?.phone ?? '');
    final emailCtrl = TextEditingController(text: c?.email ?? '');
    final companyCtrl = TextEditingController(text: c?.companyName ?? '');
    final taxCtrl = TextEditingController(text: c?.taxId ?? '');
    final limitCtrl = TextEditingController(
      text: c != null && c.creditLimit > 0
          ? c.creditLimit.toStringAsFixed(0)
          : '',
    );
    final notesCtrl = TextEditingController(text: c?.notes ?? '');
    final opticalKey = GlobalKey<OpticalCustomerFormState>();
    var policy = c?.creditPolicy ?? 'WARN';
    String? error;
    var savingCustomer = false;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(ctx).size.height * 0.92,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xffdce6f2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xffedf6ff),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xffdce6f2)),
                          ),
                          child: const Icon(
                            Icons.person_outline_rounded,
                            size: 19,
                            color: Color(0xff146bb5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isNew ? 'New Customer' : 'Edit ${c.name}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xff393c50),
                                ),
                              ),
                              const Text(
                                'Contact details, credit limit, and account info',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xff797f95),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: Color(0xffdce6f2)),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _labelField(
                            'Client ID',
                            idCtrl,
                            readOnly: true,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _labelField(
                            'Receivable amount',
                            receivableCtrl,
                            keyboard: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _labelField('Full name *', nameCtrl)),
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: IconButton(
                            tooltip: 'Pick from contacts',
                            onPressed: () async {
                              try {
                                var status = await FlutterContacts.permissions
                                    .check(PermissionType.read);
                                if (status != PermissionStatus.granted &&
                                    status != PermissionStatus.limited) {
                                  status = await FlutterContacts.permissions
                                      .request(PermissionType.read);
                                }
                                if (status != PermissionStatus.granted &&
                                    status != PermissionStatus.limited) {
                                  setSheet(
                                    () => error =
                                        'Contacts permission is needed to pick a contact.',
                                  );
                                  return;
                                }
                                final contact = await FlutterContacts.native
                                    .showPicker(
                                      properties: {ContactProperty.phone},
                                    );
                                if (contact == null) return;
                                final number = contact.phones
                                    .map(
                                      (p) =>
                                          (p.normalizedNumber?.isNotEmpty ??
                                              false)
                                          ? p.normalizedNumber!
                                          : p.number,
                                    )
                                    .firstWhere(
                                      (v) => v.trim().isNotEmpty,
                                      orElse: () => '',
                                    );
                                setSheet(() {
                                  if ((contact.displayName ?? '')
                                      .trim()
                                      .isNotEmpty) {
                                    nameCtrl.text = contact.displayName!
                                        .trim();
                                  }
                                  if (number.isNotEmpty) {
                                    phoneCtrl.text = number;
                                  }
                                });
                              } catch (_) {}
                            },
                            icon: const Icon(
                              Icons.contacts_outlined,
                              color: Color(0xff146bb5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(child: _labelField('Phone', phoneCtrl)),
                        const SizedBox(width: 10),
                        Expanded(child: _labelField('Email', emailCtrl)),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(child: _labelField('Company', companyCtrl)),
                        const SizedBox(width: 10),
                        Expanded(child: _labelField('Tax ID / NTN', taxCtrl)),
                      ],
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _labelField(
                                'Credit limit (on account)',
                                limitCtrl,
                                keyboard: TextInputType.number,
                              ),
                              const Padding(
                                padding: EdgeInsets.only(bottom: 8),
                                child: Text(
                                  '0 = no limit',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: CustColors.muted,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(bottom: 6),
                                child: Text(
                                  'When over the limit',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DropdownButtonFormField<String>(
                                initialValue: policy,
                                isDense: true,
                                decoration: _boxDeco(),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'WARN',
                                    child: Text('Warn cashier'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'BLOCK',
                                    child: Text('Block the sale'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'ALLOW',
                                    child: Text('Allow'),
                                  ),
                                ],
                                onChanged: (v) =>
                                    setSheet(() => policy = v ?? 'WARN'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (isOptical) ...[
                      const SizedBox(height: 12),
                      _labelField('Notes', notesCtrl, lines: 2),
                      OpticalCustomerForm(
                        key: opticalKey,
                        initial: c?.opticalProfile,
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xffffebee),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(
                              0xffed1539,
                            ).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          error!,
                          style: const TextStyle(
                            color: Color(0xffed1539),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff393c50),
                              minimumSize: const Size.fromHeight(48),
                              side: const BorderSide(color: Color(0xffdce6f2)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: savingCustomer ? null : () async {
                              final name = nameCtrl.text.trim();
                              if (name.isEmpty) {
                                setSheet(
                                  () => error = 'Customer name is required.',
                                );
                                return;
                              }
                              final limit =
                                  double.tryParse(limitCtrl.text.trim()) ?? 0;
                              final receivable =
                                  double.tryParse(receivableCtrl.text.trim()) ??
                                  0;
                              if (receivable < 0) {
                                setSheet(
                                  () => error =
                                      'Receivable amount cannot be negative.',
                                );
                                return;
                              }
                              final opticalProfile = isOptical
                                  ? opticalKey.currentState?.toProfile()
                                  : null;
                              final payload = <String, dynamic>{
                                'name': name,
                                'phone': phoneCtrl.text.trim(),
                                'email': emailCtrl.text.trim(),
                                'companyName': companyCtrl.text.trim(),
                                'company': companyCtrl.text.trim(),
                                'taxId': taxCtrl.text.trim(),
                                'notes': isOptical ? notesCtrl.text.trim() : '',
                                'creditLimit': limit,
                                'creditPolicy': policy,
                                'receivableAmount': receivable,
                                'customerNumber': previewNumber,
                                'opticalProfile': ?opticalProfile,
                              };
                              setSheet(() => savingCustomer = true);
                              try {
                                final service = PosDataService.instance;
                                final result = isNew
                                    ? await service.createCustomer(payload)
                                    : await service.updateCustomer(c.id, payload);
                                if (!mounted || !ctx.mounted) return;
                                if (!result.success) throw StateError(result.message);
                                Navigator.pop(ctx);
                                _toast(result.message.isNotEmpty ? result.message :
                                    (isNew ? 'Customer created' : 'Customer updated'));
                                await _loadCustomers();
                              } catch (e) {
                                if (ctx.mounted) {
                                  setSheet(() {
                                    savingCustomer = false;
                                    error = e.toString();
                                  });
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xff146bb5),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              isNew ? 'Create customer' : 'Save changes',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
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
        },
      ),
    );
  }

  Future<void> _openLedgerSheet(PosCustomer c, String kind) async {
    final amountCtrl = TextEditingController(
      text: kind == 'PAYMENT' ? c.accountBalance.toStringAsFixed(2) : '',
    );
    final noteCtrl = TextEditingController();
    var method = 'Cash';
    var saving = false;
    final paymentId = const Uuid().v4();
    var action = 'ISSUE';

    final title = kind == 'PAYMENT' ? 'Receive payment' : 'Store credit';
    final hint = kind == 'PAYMENT'
        ? '${c.name} owes ${_pkr(c.accountBalance)}.'
        : 'Current store credit: ${_pkr(c.storeCredit)}. Store credit is money you owe the customer — it is spent at checkout like cash.';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: CustColors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      hint,
                      style: const TextStyle(
                        color: CustColors.muted,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (kind == 'PAYMENT') ...[
                      _labelField(
                        'Amount received',
                        amountCtrl,
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Method',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: method,
                            isDense: true,
                            decoration: _boxDeco(),
                            items: const [
                              DropdownMenuItem(
                                value: 'Cash',
                                child: Text('Cash'),
                              ),
                              DropdownMenuItem(
                                value: 'Card',
                                child: Text('Card'),
                              ),
                              DropdownMenuItem(
                                value: 'Bank Transfer',
                                child: Text('Bank Transfer'),
                              ),
                              DropdownMenuItem(
                                value: 'Mobile Wallet',
                                child: Text('Mobile Wallet'),
                              ),
                              DropdownMenuItem(
                                value: 'Cheque',
                                child: Text('Cheque'),
                              ),
                            ],
                            onChanged: (v) =>
                                setSheet(() => method = v ?? 'Cash'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _labelField('Note', noteCtrl),
                    ] else if (kind == 'CREDIT') ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Action',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: action,
                            isDense: true,
                            decoration: _boxDeco(),
                            items: const [
                              DropdownMenuItem(
                                value: 'ISSUE',
                                child: Text('Issue credit (add)'),
                              ),
                              DropdownMenuItem(
                                value: 'REMOVE',
                                child: Text('Correct / remove credit'),
                              ),
                            ],
                            onChanged: (v) =>
                                setSheet(() => action = v ?? 'ISSUE'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _labelField(
                        'Amount',
                        amountCtrl,
                        keyboard: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _labelField('Reason', noteCtrl),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () async {
                          if (saving) return;
                          final note = noteCtrl.text.trim();
                          if (kind == 'PAYMENT') {
                            final amount =
                                double.tryParse(amountCtrl.text.trim()) ?? 0;
                            if (!amount.isFinite ||
                                amount <= 0 ||
                                amount > c.accountBalance + .001) {
                              _toast(
                                'Enter an amount up to the outstanding balance',
                              );
                              return;
                            }
                            saving = true;
                            try {
                              await PosDataService.instance.recordPartyPayment(
                                'customer',
                                c.id,
                                c.name,
                                amount,
                                method,
                                note,
                                clientId: paymentId,
                              );
                            } catch (e) {
                              saving = false;
                              _toast(e.toString());
                              return;
                            }
                            if (!mounted || !ctx.mounted) return;
                            Navigator.pop(ctx);
                            _toast('Payment saved');
                            await _loadCustomers();
                            return;
                          }
                          setState(() {
                            if (kind == 'CREDIT') {
                              final amt =
                                  double.tryParse(amountCtrl.text.trim()) ?? 0;
                              if (amt <= 0) return;
                              final issue = action == 'ISSUE';
                              c.storeCredit =
                                  (c.storeCredit + (issue ? amt : -amt)).clamp(
                                    0,
                                    double.infinity,
                                  );
                              c.activity.insert(
                                0,
                                CustLedger(
                                  date: DateTime.now(),
                                  label: issue
                                      ? 'Store credit issued'
                                      : 'Store credit corrected',
                                  reference: note,
                                  kind: 'CREDIT',
                                  amount: issue ? amt : -amt,
                                ),
                              );
                            }
                          });
                          _detailRev.value++;
                          Navigator.pop(ctx);
                          _toast('Saved to customer account');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CustColors.brand,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          kind == 'PAYMENT' ? 'Record payment' : 'Save',
                          style: const TextStyle(fontWeight: FontWeight.w800),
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
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────
  Widget _labelField(
    String label,
    TextEditingController ctrl, {
    TextInputType? keyboard,
    int lines = 1,
    bool readOnly = false,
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
            readOnly: readOnly,
            decoration: _boxDeco().copyWith(
              fillColor: readOnly
                  ? const Color(0xffedf6ff)
                  : const Color(0xfff7faff),
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco() => customerInputDecoration();
}
