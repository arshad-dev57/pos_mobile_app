import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop POS Management + Flutter POS shell ───
class AdminColors {
  static const brand = Color(0xFF014582);
  static const navy = Color(0xFF0B1B4D);
  static const navyDeep = Color(0xFF071236);
  static const accent = Color(0xFF2563EB);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF047857);
  static const greenBg = Color(0xFFD1FAE5);
  static const red = Color(0xFFDC2626);
  static const redBg = Color(0xFFFEE2E2);
  static const amber = Color(0xFFB45309);
  static const amberBg = Color(0xFFFEF3C7);
  static const gold = Color(0xFFF5B642);
}

// ── Dummy models ─────────────────────────────────────────────────────
class _Terminal {
  String id;
  String name;
  String code;
  bool isActive;
  String assignedUser;
  String assignedEmail;

  _Terminal({
    required this.id,
    required this.name,
    required this.code,
    this.isActive = true,
    this.assignedUser = '',
    this.assignedEmail = '',
  });
}

class _PosUser {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String role;
  final String locations;
  String assignedTerminalId;

  _PosUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.role = 'cashier',
    this.locations = '',
    this.assignedTerminalId = '',
  });

  String get displayName =>
      [firstName, lastName].where((s) => s.isNotEmpty).join(' ');
}

class _Shift {
  final String id;
  final String cashier;
  final String terminal;
  final String status;
  final double openingCash;
  final double? actualCash;
  final DateTime openedAt;
  final DateTime? closedAt;

  const _Shift({
    required this.id,
    required this.cashier,
    required this.terminal,
    required this.status,
    required this.openingCash,
    this.actualCash,
    required this.openedAt,
    this.closedAt,
  });
}

class _Sale {
  final String id;
  final String invoiceNumber;
  final String customer;
  final double total;
  final String status;
  final DateTime date;

  const _Sale({
    required this.id,
    required this.invoiceNumber,
    required this.customer,
    required this.total,
    required this.status,
    required this.date,
  });
}

class _AuditEntry {
  final String action;
  final String user;
  final String details;
  final DateTime date;

  const _AuditEntry({
    required this.action,
    required this.user,
    required this.details,
    required this.date,
  });
}

// ── Sample data ──────────────────────────────────────────────────────
final _terminals = <_Terminal>[
  _Terminal(
    id: 't1',
    name: 'Main Counter',
    code: 'TERM-01',
    assignedUser: 'Arshad Nasir',
    assignedEmail: 'arshad@bisonstechs.com',
  ),
  _Terminal(
    id: 't2',
    name: 'Express Lane',
    code: 'TERM-02',
    assignedUser: 'Bilal Ahmed',
    assignedEmail: 'bilal@bisonstechs.com',
  ),
  _Terminal(
    id: 't3',
    name: 'Back Office',
    code: 'TERM-03',
    isActive: false,
  ),
];

final _users = <_PosUser>[
  _PosUser(
    id: 'u1',
    firstName: 'Arshad',
    lastName: 'Nasir',
    email: 'arshad@bisonstechs.com',
    role: 'cashier',
    locations: 'Main Store',
    assignedTerminalId: 't1',
  ),
  _PosUser(
    id: 'u2',
    firstName: 'Bilal',
    lastName: 'Ahmed',
    email: 'bilal@bisonstechs.com',
    role: 'cashier',
    locations: 'Main Store',
    assignedTerminalId: 't2',
  ),
  _PosUser(
    id: 'u3',
    firstName: 'Sara',
    lastName: 'Khan',
    email: 'sara@bisonstechs.com',
    role: 'admin',
    locations: 'Main Store, Warehouse',
  ),
];

final _shifts = <_Shift>[
  _Shift(
    id: 's1',
    cashier: 'Arshad Nasir',
    terminal: 'Main Counter',
    status: 'Open',
    openingCash: 25000,
    openedAt: DateTime.now().subtract(const Duration(hours: 3)),
  ),
  _Shift(
    id: 's2',
    cashier: 'Bilal Ahmed',
    terminal: 'Express Lane',
    status: 'Closed',
    openingCash: 15000,
    actualCash: 28400,
    openedAt: DateTime.now().subtract(const Duration(days: 1, hours: 8)),
    closedAt: DateTime.now().subtract(const Duration(days: 1)),
  ),
  _Shift(
    id: 's3',
    cashier: 'Sara Khan',
    terminal: 'Main Counter',
    status: 'Closed',
    openingCash: 20000,
    actualCash: 45200,
    openedAt: DateTime.now().subtract(const Duration(days: 2, hours: 9)),
    closedAt: DateTime.now().subtract(const Duration(days: 2, hours: 1)),
  ),
];

final _sales = <_Sale>[
  _Sale(
    id: 'sal1',
    invoiceNumber: '#INV-2041',
    customer: 'Walk-in Customer',
    total: 4250,
    status: 'Completed',
    date: DateTime.now().subtract(const Duration(hours: 1)),
  ),
  _Sale(
    id: 'sal2',
    invoiceNumber: '#INV-2040',
    customer: 'Ayesha Traders',
    total: 18900,
    status: 'Completed',
    date: DateTime.now().subtract(const Duration(hours: 2)),
  ),
  _Sale(
    id: 'sal3',
    invoiceNumber: '#INV-2039',
    customer: 'Bilal Ahmed',
    total: 2780,
    status: 'Completed',
    date: DateTime.now().subtract(const Duration(hours: 3)),
  ),
  _Sale(
    id: 'sal4',
    invoiceNumber: '#INV-2038',
    customer: 'Walk-in Customer',
    total: 960,
    status: 'Held',
    date: DateTime.now().subtract(const Duration(hours: 4)),
  ),
  _Sale(
    id: 'sal5',
    invoiceNumber: '#INV-2037',
    customer: 'Hassan Store',
    total: 12400,
    status: 'Returned',
    date: DateTime.now().subtract(const Duration(hours: 5)),
  ),
  _Sale(
    id: 'sal6',
    invoiceNumber: '#INV-2036',
    customer: 'Ali Mobile',
    total: 5500,
    status: 'Voided',
    date: DateTime.now().subtract(const Duration(hours: 6)),
  ),
];

final _auditLog = <_AuditEntry>[
  _AuditEntry(
    action: 'SHIFT_OPEN',
    user: 'arshad@bisonstechs.com',
    details: 'Opened shift on Main Counter with PKR 25,000',
    date: DateTime.now().subtract(const Duration(hours: 3)),
  ),
  _AuditEntry(
    action: 'SALE_COMPLETED',
    user: 'arshad@bisonstechs.com',
    details: 'Invoice #INV-2041 · PKR 4,250',
    date: DateTime.now().subtract(const Duration(hours: 1)),
  ),
  _AuditEntry(
    action: 'SALE_VOIDED',
    user: 'sara@bisonstechs.com',
    details: 'Invoice #INV-2036 voided — reason: duplicate entry',
    date: DateTime.now().subtract(const Duration(hours: 6)),
  ),
  _AuditEntry(
    action: 'TERMINAL_CREATED',
    user: 'sara@bisonstechs.com',
    details: 'Created terminal "Back Office" (TERM-03)',
    date: DateTime.now().subtract(const Duration(days: 2)),
  ),
  _AuditEntry(
    action: 'USER_ASSIGNED',
    user: 'sara@bisonstechs.com',
    details: 'Assigned Bilal Ahmed to Express Lane',
    date: DateTime.now().subtract(const Duration(days: 3)),
  ),
];

// ── Helpers ──────────────────────────────────────────────────────────
String _money(double n) => n.toStringAsFixed(2);

String _when(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '${m[d.month - 1]} ${d.day}, $hh:$mm $ap';
}

// ── Navigation items ─────────────────────────────────────────────────
class AdminNavItem {
  final String key;
  final String label;
  final IconData icon;
  const AdminNavItem(this.key, this.label, this.icon);
}

const _adminNavItems = [
  AdminNavItem('terminals', 'Terminals', Icons.point_of_sale_rounded),
  AdminNavItem('users', 'Users', Icons.manage_accounts_rounded),
  AdminNavItem('shifts', 'Shifts', Icons.schedule_rounded),
  AdminNavItem('sales', 'Sales', Icons.receipt_long_rounded),
  AdminNavItem('returns', 'Returns', Icons.assignment_return_rounded),
  AdminNavItem('receipt', 'Receipt', Icons.receipt_rounded),
  AdminNavItem('tax', 'Tax', Icons.percent_rounded),
  AdminNavItem('audit', 'Audit Log', Icons.history_rounded),
];

// ── POS Admin Module Screen (Separate module with its own Sidebar) ───
class PosAdminScreen extends StatefulWidget {
  const PosAdminScreen({super.key});

  @override
  State<PosAdminScreen> createState() => _PosAdminScreenState();
}

class _PosAdminScreenState extends State<PosAdminScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _section = 'terminals';
  String _salesFilter = '';
  bool _taxEnabled = true;

  bool get _wideSidebar => MediaQuery.sizeOf(context).width >= 900;
  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadAdminData();
  }

  Future<void> _loadAdminData() async {
    final token = AuthController.instance.session?.accessToken ?? '';
    if (token.isEmpty) return;

    final api = PosApiService.instance;
    final termRes = await api.listTerminals(token);
    final userRes = await api.listCompanyUsers(token);
    final shiftRes = await api.getShiftHistory(token);
    final taxRes = await api.fetchTaxContext(token);

    if (!mounted) return;
    setState(() {
      if (termRes.success && termRes.data is List) {
        final rows = (termRes.data as List).whereType<Map>().toList();
        if (rows.isNotEmpty) {
          _terminals
            ..clear()
            ..addAll(rows.map((t) => _Terminal(
                  id: (t['id'] ?? '').toString(),
                  name: (t['name'] ?? 'Terminal').toString(),
                  code: (t['code'] ?? '').toString(),
                  isActive: t['isActive'] != false,
                )));
        }
      }
      if (userRes.success && userRes.data is List) {
        final rows = (userRes.data as List).whereType<Map>().toList();
        if (rows.isNotEmpty) {
          _users
            ..clear()
            ..addAll(rows.map((u) => _PosUser(
                  id: (u['id'] ?? '').toString(),
                  firstName: (u['firstName'] ?? '').toString(),
                  lastName: (u['lastName'] ?? '').toString(),
                  email: (u['email'] ?? '').toString(),
                  role: (u['role'] ?? 'cashier').toString(),
                  assignedTerminalId:
                      (u['assignedTerminalId'] ?? '').toString(),
                )));
        }
      }
      if (shiftRes.success && shiftRes.data is List) {
        final rows = (shiftRes.data as List).whereType<Map>().toList();
        if (rows.isNotEmpty) {
          _shifts
            ..clear()
            ..addAll(rows.map((s) {
              final cashier = s['cashier'] is Map ? s['cashier'] as Map : null;
              final term = s['terminal'] is Map ? s['terminal'] as Map : null;
              return _Shift(
                id: (s['id'] ?? '').toString(),
                cashier:
                    (cashier?['name'] ?? s['cashierName'] ?? 'Cashier')
                        .toString(),
                terminal: (term?['name'] ?? 'Terminal').toString(),
                status: (s['status'] ?? 'Closed').toString(),
                openingCash:
                    double.tryParse('${s['openingCash'] ?? 0}') ?? 0,
                actualCash: s['actualCash'] != null
                    ? double.tryParse('${s['actualCash']}')
                    : null,
                openedAt: DateTime.tryParse(
                        (s['openedAt'] ?? '').toString()) ??
                    DateTime.now(),
                closedAt: s['closedAt'] != null
                    ? DateTime.tryParse(s['closedAt'].toString())
                    : null,
              );
            }));
        }
      }
      if (taxRes.success && taxRes.data is Map) {
        _taxEnabled = (taxRes.data as Map)['enabled'] != false;
      }
    });
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AdminColors.red : null,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  void _selectSection(String key, {bool closeDrawer = false}) {
    setState(() => _section = key);
    if (closeDrawer) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: AdminColors.bg,
      drawer: _wideSidebar
          ? null
          : Drawer(
              width: 280,
              backgroundColor: AdminColors.navy,
              shape: const RoundedRectangleBorder(),
              child: _sidebar(closeDrawer: true),
            ),
      body: Row(
        children: [
          if (_wideSidebar)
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
                  Expanded(child: _sectionBody()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── POS Admin Sidebar ──────────────────────────────────────────────
  Widget _sidebar({required bool closeDrawer}) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AdminColors.navy, AdminColors.navyDeep],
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
                      color: AdminColors.gold,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.admin_panel_settings_rounded,
                        color: AdminColors.navy, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('POS Admin',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        Text('Management & Config',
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
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.25)),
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
                itemCount: _adminNavItems.length,
                itemBuilder: (_, i) {
                  final item = _adminNavItems[i];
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
                          color: active
                              ? AdminColors.accent
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(item.icon,
                                size: 19,
                                color:
                                    active ? Colors.white : Colors.white60),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color:
                                      active ? Colors.white : Colors.white70,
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

  // ── Top bar ────────────────────────────────────────────────────────
  Widget _topBar() {
    final current = _adminNavItems.firstWhere((i) => i.key == _section);
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          if (!_wideSidebar)
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded, color: AdminColors.navy),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'POS Admin · ${current.label}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
                const Text(
                  'Terminals, users, shifts, sales, receipt, tax & audit',
                  style: TextStyle(fontSize: 11.5, color: AdminColors.muted),
                ),
              ],
            ),
          ),
          if (!_wideSidebar)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.point_of_sale_rounded, size: 17),
              label: const Text('POS'),
            ),
        ],
      ),
    );
  }

  Widget _sectionBody() {
    return switch (_section) {
      'terminals' => _terminalsPanel(),
      'users' => _usersPanel(),
      'shifts' => _shiftsPanel(),
      'sales' => _salesPanel(),
      'returns' => _returnsPanel(),
      'receipt' => _receiptPanel(),
      'tax' => _taxPanel(),
      'audit' => _auditPanel(),
      _ => _terminalsPanel(),
    };
  }

  // ══════════════════════════════════════════════════════════════════
  //  1. TERMINALS
  // ══════════════════════════════════════════════════════════════════
  Widget _terminalsPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Terminals (${_terminals.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              _actionBtn('+ New Terminal', AdminColors.brand, Colors.white,
                  () => _toast('Create terminal flow (connect backend)')),
            ],
          ),
          const SizedBox(height: 14),
          _wide ? _terminalsTable() : _terminalsCards(),
        ],
      ),
    );
  }

  Widget _terminalsTable() {
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('Name')),
            DataColumn(label: Text('Code')),
            DataColumn(label: Text('Assigned User')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: [
            for (final t in _terminals)
              DataRow(cells: [
                DataCell(Text(t.name,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text(t.code,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12))),
                DataCell(t.assignedUser.isNotEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.assignedUser,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(t.assignedEmail,
                              style: const TextStyle(
                                  fontSize: 11, color: AdminColors.muted)),
                        ],
                      )
                    : const Text('—',
                        style: TextStyle(color: AdminColors.muted))),
                DataCell(_statusBadge(t.isActive ? 'Active' : 'Inactive')),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _actionBtn(
                      t.isActive ? 'Disable' : 'Enable',
                      t.isActive ? AdminColors.redBg : AdminColors.greenBg,
                      t.isActive ? AdminColors.red : AdminColors.green,
                      () {
                        setState(() => t.isActive = !t.isActive);
                        _toast(
                            '${t.name} ${t.isActive ? "enabled" : "disabled"}');
                      },
                    ),
                    const SizedBox(width: 6),
                    _actionBtn('Delete', AdminColors.redBg, AdminColors.red,
                        () {
                      setState(() => _terminals.remove(t));
                      _toast('Terminal deleted');
                    }),
                  ],
                )),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _terminalsCards() {
    return Column(
      children: [
        for (final t in _terminals) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.name,
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(t.code,
                                style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    color: AdminColors.muted)),
                          ],
                        ),
                      ),
                      _statusBadge(t.isActive ? 'Active' : 'Inactive'),
                    ],
                  ),
                  if (t.assignedUser.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            size: 16, color: AdminColors.muted),
                        const SizedBox(width: 6),
                        Text(t.assignedUser,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600)),
                        const SizedBox(width: 8),
                        Text(t.assignedEmail,
                            style: const TextStyle(
                                fontSize: 11, color: AdminColors.muted)),
                      ],
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _actionBtn(
                        t.isActive ? 'Disable' : 'Enable',
                        t.isActive ? AdminColors.redBg : AdminColors.greenBg,
                        t.isActive ? AdminColors.red : AdminColors.green,
                        () {
                          setState(() => t.isActive = !t.isActive);
                          _toast(
                              '${t.name} ${t.isActive ? "enabled" : "disabled"}');
                        },
                      ),
                      const SizedBox(width: 8),
                      _actionBtn('Delete', AdminColors.redBg, AdminColors.red,
                          () {
                        setState(() => _terminals.remove(t));
                        _toast('Terminal deleted');
                      }),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  2. USERS
  // ══════════════════════════════════════════════════════════════════
  Widget _usersPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'User Terminal Assignment (${_users.length})',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Assign each cashier a POS terminal. On login they will only see that terminal.',
            style: TextStyle(fontSize: 13, color: AdminColors.muted),
          ),
          const SizedBox(height: 14),
          _wide ? _usersTable() : _usersCards(),
        ],
      ),
    );
  }

  Widget _usersTable() {
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('User')),
            DataColumn(label: Text('Role')),
            DataColumn(label: Text('Locations')),
            DataColumn(label: Text('Assigned Terminal')),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final u in _users)
              DataRow(cells: [
                DataCell(Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.displayName,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(u.email,
                        style: const TextStyle(
                            fontSize: 11, color: AdminColors.muted)),
                  ],
                )),
                DataCell(Text(u.role)),
                DataCell(Text(u.locations.isEmpty ? '—' : u.locations,
                    style: const TextStyle(color: AdminColors.muted))),
                DataCell(_terminalDropdown(u)),
                DataCell(_actionBtn('Save', AdminColors.brand, Colors.white,
                    () => _toast('Terminal assignment saved'))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _usersCards() {
    return Column(
      children: [
        for (final u in _users) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(u.displayName,
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text('${u.email} · ${u.role}',
                      style: const TextStyle(
                          fontSize: 12, color: AdminColors.muted)),
                  if (u.locations.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Locations: ${u.locations}',
                        style: const TextStyle(
                            fontSize: 12, color: AdminColors.muted)),
                  ],
                  const SizedBox(height: 10),
                  _terminalDropdown(u),
                  const SizedBox(height: 8),
                  _actionBtn('Save', AdminColors.brand, Colors.white,
                      () => _toast('Terminal assignment saved')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _terminalDropdown(_PosUser u) {
    final items = [
      const DropdownMenuItem(value: '', child: Text('— No terminal —')),
      for (final t in _terminals)
        DropdownMenuItem(value: t.id, child: Text('${t.name} · ${t.code}')),
    ];
    return SizedBox(
      width: 220,
      child: DropdownButtonFormField<String>(
        initialValue: u.assignedTerminalId,
        items: items,
        onChanged: (v) => setState(() => u.assignedTerminalId = v ?? ''),
        decoration: InputDecoration(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
        ),
        style: const TextStyle(fontSize: 13, color: AdminColors.ink),
        isExpanded: true,
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  3. SHIFTS
  // ══════════════════════════════════════════════════════════════════
  Widget _shiftsPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Shift History',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 14),
          _wide ? _shiftsTable() : _shiftsCards(),
        ],
      ),
    );
  }

  Widget _shiftsTable() {
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('Cashier')),
            DataColumn(label: Text('Terminal')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Opening'), numeric: true),
            DataColumn(label: Text('Actual'), numeric: true),
            DataColumn(label: Text('Opened')),
            DataColumn(label: Text('Closed')),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final s in _shifts)
              DataRow(cells: [
                DataCell(Text(s.cashier)),
                DataCell(Text(s.terminal)),
                DataCell(_statusBadge(s.status)),
                DataCell(Text(_money(s.openingCash))),
                DataCell(Text(
                    s.actualCash != null ? _money(s.actualCash!) : '—')),
                DataCell(Text(_when(s.openedAt),
                    style: const TextStyle(fontSize: 12))),
                DataCell(Text(
                    s.closedAt != null ? _when(s.closedAt!) : '—',
                    style: const TextStyle(fontSize: 12))),
                DataCell(s.status == 'Closed'
                    ? _actionBtn('Reopen', AdminColors.brand, Colors.white,
                        () => _toast('Shift reopened'))
                    : const SizedBox.shrink()),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _shiftsCards() {
    return Column(
      children: [
        for (final s in _shifts) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(s.cashier,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      _statusBadge(s.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Terminal: ${s.terminal}',
                      style: const TextStyle(
                          fontSize: 12, color: AdminColors.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _kpiMini('Opening', _money(s.openingCash)),
                      const SizedBox(width: 16),
                      _kpiMini('Actual',
                          s.actualCash != null ? _money(s.actualCash!) : '—'),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Opened: ${_when(s.openedAt)}${s.closedAt != null ? ' · Closed: ${_when(s.closedAt!)}' : ''}',
                    style: const TextStyle(
                        fontSize: 11, color: AdminColors.muted),
                  ),
                  if (s.status == 'Closed') ...[
                    const SizedBox(height: 8),
                    _actionBtn('Reopen', AdminColors.brand, Colors.white,
                        () => _toast('Shift reopened')),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  4. SALES
  // ══════════════════════════════════════════════════════════════════
  Widget _salesPanel() {
    final filtered = _salesFilter.isEmpty
        ? _sales
        : _sales.where((s) => s.status == _salesFilter).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Sales',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              SizedBox(
                width: 150,
                child: DropdownButtonFormField<String>(
                  initialValue: _salesFilter,
                  items: const [
                    DropdownMenuItem(value: '', child: Text('All')),
                    DropdownMenuItem(
                        value: 'Completed', child: Text('Completed')),
                    DropdownMenuItem(value: 'Held', child: Text('Held')),
                    DropdownMenuItem(value: 'Voided', child: Text('Voided')),
                    DropdownMenuItem(
                        value: 'Returned', child: Text('Returned')),
                  ],
                  onChanged: (v) => setState(() => _salesFilter = v ?? ''),
                  decoration: InputDecoration(
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(9),
                      borderSide: const BorderSide(color: AdminColors.line),
                    ),
                  ),
                  style: const TextStyle(fontSize: 13, color: AdminColors.ink),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _wide ? _salesTable(filtered) : _salesCards(filtered),
        ],
      ),
    );
  }

  Widget _salesTable(List<_Sale> rows) {
    if (rows.isEmpty) return _emptyState('No sales');
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('Invoice')),
            DataColumn(label: Text('Customer')),
            DataColumn(label: Text('Total'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('Actions')),
          ],
          rows: [
            for (final s in rows)
              DataRow(cells: [
                DataCell(Text(s.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text(s.customer)),
                DataCell(Text(_money(s.total))),
                DataCell(_statusBadge(s.status)),
                DataCell(Text(_when(s.date),
                    style: const TextStyle(fontSize: 12))),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _actionBtn(
                        'View',
                        AdminColors.bg,
                        AdminColors.muted,
                        () => _toast('View sale details')),
                    if (s.status == 'Completed') ...[
                      const SizedBox(width: 6),
                      _actionBtn('Void', AdminColors.redBg, AdminColors.red,
                          () => _toast('Void sale flow')),
                    ],
                  ],
                )),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _salesCards(List<_Sale> rows) {
    if (rows.isEmpty) return _emptyState('No sales');
    return Column(
      children: [
        for (final s in rows) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(s.invoiceNumber,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      _statusBadge(s.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${s.customer} · ${_money(s.total)}',
                      style: const TextStyle(
                          fontSize: 13, color: AdminColors.ink)),
                  const SizedBox(height: 2),
                  Text(_when(s.date),
                      style: const TextStyle(
                          fontSize: 11, color: AdminColors.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _actionBtn('View', AdminColors.bg, AdminColors.muted,
                          () => _toast('View sale details')),
                      if (s.status == 'Completed') ...[
                        const SizedBox(width: 8),
                        _actionBtn('Void', AdminColors.redBg, AdminColors.red,
                            () => _toast('Void sale flow')),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  5. RETURNS
  // ══════════════════════════════════════════════════════════════════
  Widget _returnsPanel() {
    final completed =
        _sales.where((s) => s.status == 'Completed').toList();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Returns',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Select a completed sale to process a full or partial return.',
            style: TextStyle(fontSize: 13, color: AdminColors.muted),
          ),
          const SizedBox(height: 14),
          if (completed.isEmpty)
            _emptyState('No completed sales')
          else
            _wide ? _returnsTable(completed) : _returnsCards(completed),
        ],
      ),
    );
  }

  Widget _returnsTable(List<_Sale> rows) {
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('Invoice')),
            DataColumn(label: Text('Customer')),
            DataColumn(label: Text('Total'), numeric: true),
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('')),
          ],
          rows: [
            for (final s in rows)
              DataRow(cells: [
                DataCell(Text(s.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text(s.customer)),
                DataCell(Text(_money(s.total))),
                DataCell(Text(_when(s.date),
                    style: const TextStyle(fontSize: 12))),
                DataCell(_actionBtn('Return', AdminColors.redBg,
                    AdminColors.red, () => _toast('Process return flow'))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _returnsCards(List<_Sale> rows) {
    return Column(
      children: [
        for (final s in rows) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.invoiceNumber,
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text('${s.customer} · ${_money(s.total)}',
                            style: const TextStyle(
                                fontSize: 12, color: AdminColors.muted)),
                      ],
                    ),
                  ),
                  _actionBtn('Return', AdminColors.redBg, AdminColors.red,
                      () => _toast('Process return flow')),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  6. RECEIPT
  // ══════════════════════════════════════════════════════════════════
  Widget _receiptPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Receipt Template',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Configure receipt layout, logo, header, and footer for printed receipts.',
            style: TextStyle(fontSize: 13, color: AdminColors.muted),
          ),
          const SizedBox(height: 16),
          _wide ? _receiptWide() : _receiptMobile(),
        ],
      ),
    );
  }

  Widget _receiptWide() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _receiptForm()),
        const SizedBox(width: 20),
        SizedBox(width: 320, child: _receiptPreview()),
      ],
    );
  }

  Widget _receiptMobile() {
    return Column(
      children: [
        _receiptForm(),
        const SizedBox(height: 16),
        _receiptPreview(),
      ],
    );
  }

  Widget _receiptForm() {
    return _cardWrap(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Store Details',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            _formField('Store Name', 'Bisonstechs Store'),
            _formField('Store Address', '123 Main St, Lahore'),
            _formField('Phone', '+92 300 1234567'),
            _formField('Email', 'store@bisonstechs.com'),
            const SizedBox(height: 14),
            const Text('Receipt Content',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            _formField('Header Text', 'Thank you for shopping!'),
            _formField('Footer Text', 'No exchange without receipt.'),
            _formField('Return Policy', 'Returns within 7 days.'),
            const SizedBox(height: 14),
            const Text('Display Options',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _toggleChip('Show Logo', true),
                _toggleChip('Show Address', true),
                _toggleChip('Show Phone', true),
                _toggleChip('Show Barcode', true),
                _toggleChip('Show SKU', false),
                _toggleChip('Show Cashier', true),
                _toggleChip('Show Terminal', true),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: _actionBtn('Save Receipt Template', AdminColors.brand,
                  Colors.white, () => _toast('Receipt template saved')),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('LIVE PREVIEW',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AdminColors.muted,
              letterSpacing: 0.6,
            )),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE5E7EB),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                const Icon(Icons.store_rounded,
                    size: 32, color: AdminColors.brand),
                const SizedBox(height: 6),
                const Text('Bisonstechs Store',
                    style: TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800)),
                const Text('123 Main St, Lahore',
                    style:
                        TextStyle(fontSize: 11, color: AdminColors.muted)),
                const Text('+92 300 1234567',
                    style:
                        TextStyle(fontSize: 11, color: AdminColors.muted)),
                const Divider(height: 20),
                const Text('Thank you for shopping!',
                    style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w600)),
                const Divider(height: 20),
                _receiptLine('Tapal Danedar 900g', '1,450.00'),
                _receiptLine('Coca-Cola 1.5L x2', '380.00'),
                _receiptLine('Lays Classic 60g', '100.00'),
                const Divider(height: 16),
                _receiptLine('Subtotal', '1,930.00'),
                _receiptLine('Tax (18%)', '347.40'),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('TOTAL',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                    const Text('PKR 2,277.40',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w800)),
                  ],
                ),
                const Divider(height: 20),
                const Text('Cashier: Arshad Nasir',
                    style:
                        TextStyle(fontSize: 10, color: AdminColors.muted)),
                const Text('Terminal: Main Counter',
                    style:
                        TextStyle(fontSize: 10, color: AdminColors.muted)),
                const SizedBox(height: 6),
                Container(
                  height: 24,
                  width: 120,
                  color: Colors.black,
                ),
                const SizedBox(height: 4),
                const Text('#INV-2041',
                    style: TextStyle(
                        fontSize: 10, fontFamily: 'monospace')),
                const Divider(height: 20),
                const Text('No exchange without receipt.',
                    style: TextStyle(
                        fontSize: 10, color: AdminColors.muted)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _receiptLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11)),
          Text(value, style: const TextStyle(fontSize: 11)),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  7. TAX
  // ══════════════════════════════════════════════════════════════════
  Widget _taxPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'POS Tax Compliance',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.ink,
                  ),
                ),
              ),
              _actionBtn('↻ Refresh', AdminColors.bg, AdminColors.muted,
                  () => _toast('Tax context refreshed')),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Rates, inclusive/exclusive pricing and exemptions are managed in Tax Compliance. If taxation is OFF, POS will not add tax on sales.',
            style: TextStyle(
                fontSize: 13, color: AdminColors.muted, height: 1.5),
          ),
          const SizedBox(height: 16),
          // Tax toggle card
          _cardWrap(
            highlight: _taxEnabled,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Use taxation in this company',
                            style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AdminColors.ink)),
                        const SizedBox(height: 4),
                        Text(
                          _taxEnabled
                              ? 'ON — VAT/GST/sales tax applies in POS, sales, purchases, inventory and accounting.'
                              : 'OFF — no tax is calculated or shown anywhere.',
                          style: const TextStyle(
                              fontSize: 13, color: AdminColors.muted),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _taxEnabled,
                    onChanged: (v) => setState(() => _taxEnabled = v),
                    activeThumbColor: AdminColors.brand,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // KPIs
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 600 ? 5 : 3;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _kpiCard(
                      'TAX IN FLOW', _taxEnabled ? 'ON' : 'OFF', cols),
                  _kpiCard('CONFIGURED', 'Yes', cols),
                  _kpiCard('REGIME', 'VAT/GST', cols),
                  _kpiCard('PRICING', 'Exclusive', cols),
                  _kpiCard('DEFAULT RATE', '18%', cols),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          // Tax rates table
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Tax Rates',
                      style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AdminColors.ink)),
                  const SizedBox(height: 10),
                  _wide ? _taxRatesTable() : _taxRatesCards(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _taxRatesTable() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingRowColor: WidgetStateProperty.all(AdminColors.bg),
        columns: const [
          DataColumn(label: Text('Type')),
          DataColumn(label: Text('Rate')),
          DataColumn(label: Text('Pricing')),
        ],
        rows: const [
          DataRow(cells: [
            DataCell(Text('GST')),
            DataCell(Text('18%')),
            DataCell(Text('Exclusive')),
          ]),
          DataRow(cells: [
            DataCell(Text('Service Tax')),
            DataCell(Text('5%')),
            DataCell(Text('Inclusive')),
          ]),
        ],
      ),
    );
  }

  Widget _taxRatesCards() {
    return Column(
      children: [
        _taxRateCardItem('GST', '18%', 'Exclusive'),
        const SizedBox(height: 8),
        _taxRateCardItem('Service Tax', '5%', 'Inclusive'),
      ],
    );
  }

  Widget _taxRateCardItem(String type, String rate, String pricing) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AdminColors.bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(type,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          Text(rate,
              style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: AdminColors.brand)),
          const SizedBox(width: 16),
          Text(pricing,
              style:
                  const TextStyle(fontSize: 12, color: AdminColors.muted)),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  8. AUDIT LOG
  // ══════════════════════════════════════════════════════════════════
  Widget _auditPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Audit Log',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AdminColors.ink,
            ),
          ),
          const SizedBox(height: 14),
          _wide ? _auditTable() : _auditCards(),
        ],
      ),
    );
  }

  Widget _auditTable() {
    if (_auditLog.isEmpty) return _emptyState('No audit records');
    return _cardWrap(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(AdminColors.bg),
          columns: const [
            DataColumn(label: Text('Action')),
            DataColumn(label: Text('User')),
            DataColumn(label: Text('Details')),
            DataColumn(label: Text('Date')),
          ],
          rows: [
            for (final a in _auditLog)
              DataRow(cells: [
                DataCell(Text(a.action,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontFamily: 'monospace',
                        fontSize: 12))),
                DataCell(Text(a.user)),
                DataCell(SizedBox(
                    width: 280,
                    child: Text(a.details,
                        maxLines: 2, overflow: TextOverflow.ellipsis))),
                DataCell(Text(_when(a.date),
                    style: const TextStyle(fontSize: 12))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _auditCards() {
    if (_auditLog.isEmpty) return _emptyState('No audit records');
    return Column(
      children: [
        for (final a in _auditLog) ...[
          _cardWrap(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AdminColors.brand.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(a.action,
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFamily: 'monospace',
                                color: AdminColors.brand)),
                      ),
                      const Spacer(),
                      Text(_when(a.date),
                          style: const TextStyle(
                              fontSize: 11, color: AdminColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(a.details,
                      style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(a.user,
                      style: const TextStyle(
                          fontSize: 11, color: AdminColors.muted)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  SHARED WIDGETS
  // ══════════════════════════════════════════════════════════════════
  Widget _cardWrap({required Widget child, bool highlight = false}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: AdminColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: highlight
              ? AdminColors.greenBg
              : AdminColors.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color text;
    final s = status.toLowerCase();
    if (s.contains('open') || s.contains('active') || s.contains('completed')) {
      bg = AdminColors.greenBg;
      text = AdminColors.green;
    } else if (s.contains('suspend') || s.contains('held')) {
      bg = AdminColors.amberBg;
      text = AdminColors.amber;
    } else {
      bg = AdminColors.redBg;
      text = AdminColors.red;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style:
            TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: text),
      ),
    );
  }

  Widget _actionBtn(
      String label, Color bg, Color fg, VoidCallback onPressed) {
    return SizedBox(
      height: 34,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: Text(label),
      ),
    );
  }

  Widget _formField(String label, String initial) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        initialValue: initial,
        decoration: InputDecoration(
          labelText: label,
          labelStyle:
              const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          filled: true,
          fillColor: AdminColors.bg,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(9),
            borderSide: const BorderSide(color: AdminColors.line),
          ),
        ),
        style: const TextStyle(fontSize: 13),
      ),
    );
  }

  Widget _toggleChip(String label, bool on) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: AdminColors.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Icon(
            on ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 18,
            color: on ? AdminColors.green : AdminColors.muted,
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String label, String value, int totalCols) {
    final w = (MediaQuery.sizeOf(context).width - 32 - (totalCols - 1) * 10) /
        totalCols;
    return SizedBox(
      width: w.clamp(100, 220),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AdminColors.bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: const TextStyle(
                    fontSize: 11,
                    color: AdminColors.muted,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Text(value,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _kpiMini(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 10,
                color: AdminColors.muted,
                fontWeight: FontWeight.w600)),
        Text(value,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _emptyState(String msg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 48, color: AdminColors.line),
            const SizedBox(height: 10),
            Text(msg,
                style:
                    const TextStyle(fontSize: 13, color: AdminColors.muted)),
          ],
        ),
      ),
    );
  }
}
