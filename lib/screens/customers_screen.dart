import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/optical_customer_form.dart';
import 'package:flutter/material.dart';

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

// ── Loyalty program rules (like desktop PosLoyalty) ───────────────────
class LoyaltyProgram {
  LoyaltyProgram._();

  static bool enabled = true;
  static int earnPoints = 1; // points earned…
  static int earnPerAmount = 100; // …for every this much spent
  static double pointValue = 1; // currency value of 1 point when redeemed
  static int minRedeemPoints = 100; // balance needed before points can be used
  static int maxRedeemPercent = 50; // most of a bill that points may pay

  static int earnFor(double amount) {
    if (!enabled) return 0;
    return ((amount / earnPerAmount).floor() * earnPoints);
  }

  static double pointsValue(num points) => points * pointValue;

  static double backPercent() {
    if (earnPerAmount <= 0) return 0;
    return earnPoints * pointValue / earnPerAmount * 100;
  }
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

final _customers = <PosCustomer>[];

// ── Customers Screen ──────────────────────────────────────────────────
class CustomersScreen extends StatefulWidget {
  final bool embedded;
  const CustomersScreen({super.key, this.embedded = true});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  final _detailRev = ValueNotifier<int>(0);
  String _search = '';
  String _filter = 'all'; // all | owes | credit | points
  PosCustomer? _selected;

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    final rows = await PosDataService.instance.loadCustomers();
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _customers
        ..clear()
        ..addAll(rows.map((c) => PosCustomer(
              id: (c['id'] ?? c['_id'] ?? '').toString(),
              name: (c['name'] ?? 'Customer').toString(),
              phone: (c['phone'] ?? '').toString(),
              email: (c['email'] ?? '').toString(),
              companyName: (c['companyName'] ?? c['company'] ?? '').toString(),
              taxId: (c['taxId'] ?? '').toString(),
              notes: (c['notes'] ?? '').toString(),
              customerNumber: (c['customerNumber'] ?? '').toString(),
              creditLimit: double.tryParse('${c['creditLimit'] ?? 0}') ?? 0,
              creditPolicy: (c['creditPolicy'] ?? 'WARN').toString(),
              points: double.tryParse('${c['points'] ?? 0}') ?? 0,
              storeCredit: double.tryParse('${c['storeCredit'] ?? 0}') ?? 0,
              accountBalance:
                  double.tryParse('${c['accountBalance'] ?? 0}') ?? 0,
              receivableAmount: double.tryParse(
                    '${c['receivableAmount'] ?? c['openingReceivable'] ?? 0}',
                  ) ??
                  0,
              totalSpent: double.tryParse('${c['totalSpent'] ?? 0}') ?? 0,
              visits: int.tryParse('${c['visits'] ?? 0}') ?? 0,
              opticalProfile: c['opticalProfile'] is Map
                  ? Map<String, dynamic>.from(c['opticalProfile'] as Map)
                  : null,
            )));
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _detailRev.dispose();
    super.dispose();
  }

  List<PosCustomer> get _visible {
    return _customers.where((r) {
      final b = r;
      if (_filter == 'owes' && b.accountBalance <= 0.009) return false;
      if (_filter == 'credit' && b.storeCredit <= 0.009) return false;
      if (_filter == 'points' && b.points <= 0) return false;
      if (_search.isEmpty) return true;
      final hay = '${r.name} ${r.phone} ${r.email} ${r.companyName}'
          .toLowerCase();
      return hay.contains(_search);
    }).toList();
  }

  int _pointsOutstanding() =>
      _customers.fold(0, (s, c) => s + c.points.round());

  double _creditOutstanding() => _customers.fold(
    0.0,
    (s, c) => s + (c.storeCredit > 0 ? c.storeCredit : 0),
  );

  double _receivables() => _customers.fold(
    0.0,
    (s, c) => s + (c.accountBalance > 0 ? c.accountBalance : 0),
  );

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
      return ColoredBox(color: CustColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: CustColors.bg,
      appBar: AppBar(
        backgroundColor: CustColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Customers'),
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
          child: Column(
            children: [
              _toolbar(),
              Expanded(child: _customerList()),
            ],
          ),
        ),
        Container(width: 1, color: CustColors.line),
        SizedBox(
          width: MediaQuery.sizeOf(context).width >= 1100 ? 420 : 370,
          child: _detailPane(),
        ),
      ],
    );
  }

  Widget _mobileBody() {
    return Column(
      children: [
        _toolbar(),
        Expanded(child: _customerList()),
      ],
    );
  }

  // ── Toolbar (KPIs + search + filters) ───────────────────────────────
  Widget _toolbar() {
    final owing = _customers.where((c) => c.accountBalance > 0.009).length;
    final loyalty = LoyaltyProgram.enabled
        ? 'liability ${_pkr(LoyaltyProgram.pointsValue(_pointsOutstanding()))}'
        : 'program off';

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
                  'Customers',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: CustColors.ink,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Loyalty program',
                onPressed: _openLoyaltySettings,
                icon: const Icon(
                  Icons.card_giftcard_rounded,
                  color: CustColors.brand,
                  size: 22,
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: () => _openCustomerForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New customer'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: CustColors.brand,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _kpiRow(owing, loyalty),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: _fieldDeco(
                    hint: 'Search name, phone, email, company...',
                    icon: Icons.search_rounded,
                  ),
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _filterChip('All', 'all'),
              _filterChip('Owes', 'owes'),
              _filterChip('Credit', 'credit'),
              _filterChip('Points', 'points'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiRow(int owing, String loyaltySub) {
    final kpis = [
      ('Customers', '${_customers.length}', ''),
      ('Points outstanding', '${_pointsOutstanding()}', loyaltySub),
      ('Store credit', _pkr(_creditOutstanding()), 'owed to customers'),
      ('Receivables', _pkr(_receivables()), '$owing customer(s) owe'),
    ];
    return LayoutBuilder(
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
                  decoration: BoxDecoration(
                    color: CustColors.bg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: CustColors.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        k.$1,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: CustColors.muted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          k.$2,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: CustColors.ink,
                          ),
                        ),
                      ),
                      if (k.$3.isNotEmpty)
                        Text(
                          k.$3,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: CustColors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: CustColors.brand,
      backgroundColor: CustColors.pillBg,
      side: const BorderSide(color: CustColors.line),
      shape: const StadiumBorder(),
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: active ? Colors.white : CustColors.ink,
      ),
      visualDensity: VisualDensity.compact,
    );
  }

  // ── List ────────────────────────────────────────────────────────────
  Widget _customerList() {
    final rows = _visible;
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.people_alt_outlined, size: 48, color: CustColors.line),
              const SizedBox(height: 10),
              Text(
                _customers.isEmpty
                    ? 'No customers yet. "New customer" se add karein.'
                    : 'No customers match this filter.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: CustColors.muted),
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final c = rows[i];
        return _customerTile(c);
      },
    );
  }

  Widget _customerTile(PosCustomer c) {
    final owed = c.accountBalance;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        setState(() => _selected = c);
        if (!_wide) _openDetailSheet(c);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: CustColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _selected?.id == c.id && _wide
                ? CustColors.brand
                : CustColors.line,
            width: _selected?.id == c.id && _wide ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            _avatar(c.name, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: CustColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    c.phone.isNotEmpty
                        ? c.phone
                        : (c.email.isNotEmpty
                              ? c.email
                              : (c.companyName.isNotEmpty
                                    ? c.companyName
                                    : '—')),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: CustColors.muted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (c.points > 0)
                        _miniBadge(
                          '${c.points.round()} pts',
                          CustColors.purple,
                        ),
                      if (c.storeCredit > 0)
                        _miniBadge(_pkr(c.storeCredit), CustColors.green),
                      if (owed > 0.009)
                        _miniBadge('owes ${_pkr(owed)}', CustColors.red),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  _pkr(c.totalSpent),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: CustColors.brand,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${c.visits} visits',
                  style: const TextStyle(fontSize: 11, color: CustColors.muted),
                ),
                const SizedBox(height: 2),
                Text(
                  c.lastVisit == null ? '—' : _dateOnly(c.lastVisit!),
                  style: const TextStyle(fontSize: 11, color: CustColors.muted),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _avatar(String name, {double size = 42}) {
    final idx = name.isEmpty ? 0 : name.codeUnitAt(0) % CustColors.pastelPalette.length;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: CustColors.pastelPalette[idx],
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials(name),
        style: TextStyle(
          color: CustColors.ink,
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
                  builder: (_, _, _) => _detailBody(c),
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
                  'Loyalty points',
                  '${c.points.round()}',
                  LoyaltyProgram.enabled
                      ? 'worth ${_pkr(LoyaltyProgram.pointsValue(c.points))}'
                      : 'program is off',
                  color: CustColors.purple,
                ),
              ),
              const SizedBox(width: 8),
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
              _actionBtn(
                'Start sale',
                Icons.point_of_sale_rounded,
                () => _toast(
                  'Sale started for ${c.name} — customer select ho gaya',
                ),
              ),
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
                'Adjust points',
                Icons.stars_rounded,
                () => _openLedgerSheet(c, 'POINTS'),
              ),
              _actionBtn(
                'Print statement',
                Icons.print_outlined,
                () => _toast('${c.name} ka statement print ho raha hai…'),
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
    if (c.activity.isEmpty) return _emptySub('No account activity yet.');
    return ListView.separated(
      padding: EdgeInsets.zero,
      itemCount: c.activity.length,
      separatorBuilder: (_, _) =>
          const Divider(height: 1, color: CustColors.line),
      itemBuilder: (_, i) {
        final e = c.activity[i];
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
                  if (p.loyaltyEarned > 0)
                    Text(
                      '+${p.loyaltyEarned} pts',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: CustColors.purple,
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
    final receivableSeed = c == null
        ? 0.0
        : (c.accountBalance > 0.009 ? c.accountBalance : c.receivableAmount);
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
                          color: CustColors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isNew ? 'New customer' : 'Edit ${c.name}',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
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
                    _labelField('Full name *', nameCtrl),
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
                      Text(
                        error!,
                        style: const TextStyle(
                          color: CustColors.red,
                          fontSize: 12.5,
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
                              if (isNew) {
                                final id =
                                    'c${DateTime.now().millisecondsSinceEpoch}';
                                setState(() {
                                  _customers.insert(
                                    0,
                                    PosCustomer(
                                      id: id,
                                      name: name,
                                      phone: phoneCtrl.text.trim(),
                                      email: emailCtrl.text.trim(),
                                      companyName: companyCtrl.text.trim(),
                                      taxId: taxCtrl.text.trim(),
                                      notes: isOptical
                                          ? notesCtrl.text.trim()
                                          : '',
                                      customerNumber: previewNumber,
                                      creditLimit: limit,
                                      creditPolicy: policy,
                                      accountBalance: receivable,
                                      receivableAmount: receivable,
                                      opticalProfile: opticalProfile,
                                    ),
                                  );
                                  _selected = _customers.first;
                                });
                                PosDataService.instance.createCustomer({
                                  'id': id,
                                  ...payload,
                                });
                              } else {
                                final target = c;
                                setState(() {
                                  target.name = name;
                                  target.phone = phoneCtrl.text.trim();
                                  target.email = emailCtrl.text.trim();
                                  target.companyName = companyCtrl.text.trim();
                                  target.taxId = taxCtrl.text.trim();
                                  target.notes = isOptical
                                      ? notesCtrl.text.trim()
                                      : target.notes;
                                  target.creditLimit = limit;
                                  target.creditPolicy = policy;
                                  target.accountBalance = receivable;
                                  target.receivableAmount = receivable;
                                  if (opticalProfile != null) {
                                    target.opticalProfile = opticalProfile;
                                  }
                                });
                                PosDataService.instance.updateCustomer(
                                  target.id,
                                  {
                                    'id': target.id,
                                    ...payload,
                                  },
                                );
                                _detailRev.value++;
                              }
                              Navigator.pop(ctx);
                              _toast(
                                isNew ? 'Customer created' : 'Customer updated',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: CustColors.brand,
                              foregroundColor: Colors.white,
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
    final pointsCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var method = 'Cash';
    var action = kind == 'CREDIT' ? 'ISSUE' : 'ADD';

    final title = kind == 'PAYMENT'
        ? 'Receive payment'
        : (kind == 'CREDIT' ? 'Store credit' : 'Adjust loyalty points');
    final hint = kind == 'PAYMENT'
        ? '${c.name} owes ${_pkr(c.accountBalance)}.'
        : (kind == 'CREDIT'
              ? 'Current store credit: ${_pkr(c.storeCredit)}. Store credit is money you owe the customer — it is spent at checkout like cash.'
              : 'Current balance: ${c.points.round()} points. Every adjustment is kept in the account history.');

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
                    ] else ...[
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
                                value: 'ADD',
                                child: Text('Add points'),
                              ),
                              DropdownMenuItem(
                                value: 'REMOVE',
                                child: Text('Remove points'),
                              ),
                            ],
                            onChanged: (v) =>
                                setSheet(() => action = v ?? 'ADD'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _labelField(
                        'Points',
                        pointsCtrl,
                        keyboard: TextInputType.number,
                      ),
                      const SizedBox(height: 12),
                      _labelField('Reason *', noteCtrl),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          final note = noteCtrl.text.trim();
                          setState(() {
                            if (kind == 'PAYMENT') {
                              final amt =
                                  double.tryParse(amountCtrl.text.trim()) ?? 0;
                              if (amt <= 0) return;
                              c.accountBalance = (c.accountBalance - amt).clamp(
                                0,
                                double.infinity,
                              );
                              c.activity.insert(
                                0,
                                CustLedger(
                                  date: DateTime.now(),
                                  label: 'Payment received',
                                  reference: note,
                                  kind: 'ACCOUNT',
                                  amount: -amt,
                                ),
                              );
                            } else if (kind == 'CREDIT') {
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
                            } else {
                              final pts =
                                  int.tryParse(pointsCtrl.text.trim()) ?? 0;
                              if (pts <= 0 || note.isEmpty) return;
                              final add = action == 'ADD';
                              c.points = (c.points + (add ? pts : -pts)).clamp(
                                0,
                                double.infinity,
                              );
                              c.activity.insert(
                                0,
                                CustLedger(
                                  date: DateTime.now(),
                                  label: 'Points adjustment',
                                  reference: note,
                                  kind: 'POINTS',
                                  points: add ? pts : -pts,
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

  Future<void> _openLoyaltySettings() async {
    var enabled = LoyaltyProgram.enabled;
    final earnCtrl = TextEditingController(
      text: '${LoyaltyProgram.earnPoints}',
    );
    final perCtrl = TextEditingController(
      text: '${LoyaltyProgram.earnPerAmount}',
    );
    final valueCtrl = TextEditingController(
      text: '${LoyaltyProgram.pointValue}',
    );
    final minCtrl = TextEditingController(
      text: '${LoyaltyProgram.minRedeemPoints}',
    );
    final maxCtrl = TextEditingController(
      text: '${LoyaltyProgram.maxRedeemPercent}',
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          String preview() {
            final earn = int.tryParse(earnCtrl.text) ?? 0;
            final per = int.tryParse(perCtrl.text) ?? 1;
            final value = double.tryParse(valueCtrl.text) ?? 0;
            final pts = per > 0 ? (1000 ~/ per) * earn : 0;
            final back = per > 0 ? earn * value / per * 100 : 0;
            return 'A ${_pkr(1000)} purchase earns $pts points worth '
                '${_pkr(pts * value)} — customers get about '
                '${back.toStringAsFixed(2)}% back.';
          }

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
                    const Text(
                      'Loyalty program',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Loyalty program is active',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      value: enabled,
                      activeThumbColor: CustColors.brand,
                      onChanged: (v) => setSheet(() => enabled = v),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _labelField(
                            'Points earned',
                            earnCtrl,
                            keyboard: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _labelField(
                            '…for every (amount spent)',
                            perCtrl,
                            keyboard: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _labelField(
                            'Value of 1 point when redeemed',
                            valueCtrl,
                            keyboard: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _labelField(
                            'Minimum points to redeem',
                            minCtrl,
                            keyboard: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: _labelField(
                            'Max share of a bill paid with points (%)',
                            maxCtrl,
                            keyboard: TextInputType.number,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(child: SizedBox()),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CustColors.bg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CustColors.line),
                      ),
                      child: Text(
                        preview(),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: CustColors.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          LoyaltyProgram.enabled = enabled;
                          LoyaltyProgram.earnPoints =
                              int.tryParse(earnCtrl.text) ?? 0;
                          LoyaltyProgram.earnPerAmount =
                              int.tryParse(perCtrl.text) ?? 1;
                          LoyaltyProgram.pointValue =
                              double.tryParse(valueCtrl.text) ?? 0;
                          LoyaltyProgram.minRedeemPoints =
                              int.tryParse(minCtrl.text) ?? 0;
                          LoyaltyProgram.maxRedeemPercent =
                              (int.tryParse(maxCtrl.text) ?? 0).clamp(0, 100);
                          Navigator.pop(ctx);
                          setState(() {});
                          _detailRev.value++;
                          _toast('Loyalty program saved');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: CustColors.brand,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Save program',
                          style: TextStyle(fontWeight: FontWeight.w800),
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
              fillColor: readOnly ? const Color(0xFFF3F4F6) : CustColors.bg,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco() {
    return InputDecoration(
      filled: true,
      fillColor: CustColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.brand),
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: CustColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: CustColors.muted),
      filled: true,
      fillColor: CustColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: CustColors.brand),
      ),
    );
  }
}
