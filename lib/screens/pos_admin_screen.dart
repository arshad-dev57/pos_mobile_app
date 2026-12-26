import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/permissions/pos_page_permissions.dart';
import 'package:bisonstechs_pos_mobile/core/utils/business_day.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/receipt_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with Accounts module (same shell language) ────────
class AdminColors {
  static const brand = Color(0xFF111111);
  static const navy = Color(0xFF111111);
  static const navyDeep = Color(0xFF111111);
  static const accent = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const greenBg = Color(0xFFDCFCE7);
  static const red = Color(0xFFEF4444);
  static const redBg = Color(0xFFFEE2E2);
  static const amber = Color(0xFFF59E0B);
  static const amberBg = Color(0xFFFEF3C7);
  static const gold = Color(0xFFFDF196);
}

// ── Models ───────────────────────────────────────────────────────────
class _Terminal {
  String id;
  String name;
  String code;
  bool isActive;
  String status;
  String locationId;
  String locationName;
  String locationCode;
  String deviceInfo;
  int shiftCount;
  DateTime? lastSyncAt;
  DateTime? createdAt;
  String createdByName;
  String assignedUserId;
  String assignedUser;
  String assignedEmail;

  _Terminal({
    required this.id,
    required this.name,
    required this.code,
    this.isActive = true,
    this.status = 'Active',
    this.locationId = '',
    this.locationName = '',
    this.locationCode = '',
    this.deviceInfo = '',
    this.shiftCount = 0,
    this.lastSyncAt,
    this.createdAt,
    this.createdByName = '',
    this.assignedUserId = '',
    this.assignedUser = '',
    this.assignedEmail = '',
  });

  String get locationLabel {
    if (locationName.isEmpty) return 'Company-wide';
    if (locationCode.isEmpty) return locationName;
    return '$locationName ($locationCode)';
  }
}

class _PosUser {
  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String role;
  final String locations;
  final bool isActive;
  List<String> pagePermissions;
  String assignedTerminalId;
  String _savedTerminalId;

  _PosUser({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.role = 'cashier',
    this.locations = '',
    this.isActive = true,
    this.pagePermissions = const [],
    this.assignedTerminalId = '',
  }) : _savedTerminalId = assignedTerminalId;

  String get displayName {
    final n = [firstName, lastName].where((s) => s.isNotEmpty).join(' ');
    return n.isEmpty ? email : n;
  }

  bool get assignmentDirty => assignedTerminalId != _savedTerminalId;

  void markAssignmentSaved() => _savedTerminalId = assignedTerminalId;

  bool get hasAccounts => pagePermissions.contains(PosPagePermissions.accounts);
  bool get hasAdmin => pagePermissions.contains(PosPagePermissions.admin);
}

class _Shift {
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

  const _Shift({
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

class _Sale {
  final String id;
  final String invoiceNumber;
  final String customer;
  final double total;
  final String status;
  final String method;
  final DateTime date;

  const _Sale({
    required this.id,
    required this.invoiceNumber,
    required this.customer,
    required this.total,
    required this.status,
    this.method = 'Cash',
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
final _terminals = <_Terminal>[];

final _users = <_PosUser>[];

final _shifts = <_Shift>[];

final _sales = <_Sale>[];

final _auditLog = <_AuditEntry>[];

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
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  String? _busyId;
  bool _showCreateTerminal = false;
  bool _creatingTerminal = false;
  final _newTermNameCtrl = TextEditingController();
  final _newTermCodeCtrl = TextEditingController();
  String _newTermUserId = '';
  String _savingUserId = '';

  // Receipt template state (mirrors accounting-desktop management-receipt-editor.js)
  ReceiptTemplate _rcp = ReceiptTemplate.defaults();
  bool _rcpSaving = false;
  final _rcpStoreNameCtrl = TextEditingController();
  final _rcpAddressCtrl = TextEditingController();
  final _rcpPhoneCtrl = TextEditingController();
  final _rcpEmailCtrl = TextEditingController();
  final _rcpWebsiteCtrl = TextEditingController();
  final _rcpTaxIdCtrl = TextEditingController();
  final _rcpLogoUrlCtrl = TextEditingController();
  final _rcpHeaderCtrl = TextEditingController();
  final _rcpCopyCtrl = TextEditingController();
  final _rcpFooterCtrl = TextEditingController();
  final _rcpReturnCtrl = TextEditingController();
  final _rcpNotesCtrl = TextEditingController();
  final _rcpServedCtrl = TextEditingController();
  final _rcpPoweredCtrl = TextEditingController();

  bool get _wideSidebar => MediaQuery.sizeOf(context).width >= 900;
  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _syncReceiptControllersFromTemplate();
    _loadAdminData();
  }

  @override
  void dispose() {
    for (final c in [
      _rcpStoreNameCtrl,
      _rcpAddressCtrl,
      _rcpPhoneCtrl,
      _rcpEmailCtrl,
      _rcpWebsiteCtrl,
      _rcpTaxIdCtrl,
      _rcpLogoUrlCtrl,
      _rcpHeaderCtrl,
      _rcpCopyCtrl,
      _rcpFooterCtrl,
      _rcpReturnCtrl,
      _rcpNotesCtrl,
      _rcpServedCtrl,
      _rcpPoweredCtrl,
      _newTermNameCtrl,
      _newTermCodeCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _token => AuthController.instance.session?.accessToken ?? '';

  bool get _isAdmin {
    final user = AuthController.instance.session?.user;
    if (user == null) return false;
    return AuthController.instance.isAdminUser(user);
  }

  _PosUser? _userForTerminal(String terminalId) {
    if (terminalId.isEmpty) return null;
    for (final u in _users) {
      if (u.assignedTerminalId == terminalId) return u;
    }
    return null;
  }

  void _applyAssignedUsersToTerminals() {
    for (final t in _terminals) {
      final u = _userForTerminal(t.id);
      t.assignedUserId = u?.id ?? '';
      t.assignedUser = u?.displayName ?? '';
      t.assignedEmail = u?.email ?? '';
    }
  }

  _Terminal _mapTerminal(Map t) {
    final loc = t['location'] is Map ? t['location'] as Map : null;
    final creator = t['creator'] is Map ? t['creator'] as Map : null;
    final count = t['_count'] is Map ? t['_count'] as Map : null;
    final createdBy = creator == null
        ? ''
        : '${creator['firstName'] ?? ''} ${creator['lastName'] ?? ''}'.trim();
    return _Terminal(
      id: (t['id'] ?? '').toString(),
      name: (t['name'] ?? 'Terminal').toString(),
      code: (t['code'] ?? '').toString(),
      isActive: t['isActive'] != false,
      status: (t['status'] ?? (t['isActive'] != false ? 'Active' : 'Inactive'))
          .toString(),
      locationId: (t['locationId'] ?? loc?['id'] ?? '').toString(),
      locationName: (loc?['name'] ?? '').toString(),
      locationCode: (loc?['code'] ?? '').toString(),
      deviceInfo: (t['deviceInfo'] ?? '').toString(),
      shiftCount: int.tryParse('${count?['shifts'] ?? 0}') ?? 0,
      lastSyncAt: t['lastSyncAt'] != null
          ? DateTime.tryParse(t['lastSyncAt'].toString())
          : null,
      createdAt: t['createdAt'] != null
          ? DateTime.tryParse(t['createdAt'].toString())
          : null,
      createdByName: createdBy,
    );
  }

  void _syncReceiptControllersFromTemplate() {
    _rcpStoreNameCtrl.text = _rcp.storeName;
    _rcpAddressCtrl.text = _rcp.storeAddress;
    _rcpPhoneCtrl.text = _rcp.phone;
    _rcpEmailCtrl.text = _rcp.email;
    _rcpWebsiteCtrl.text = _rcp.website;
    _rcpTaxIdCtrl.text = _rcp.taxId;
    _rcpLogoUrlCtrl.text = _rcp.storeLogo;
    _rcpHeaderCtrl.text = _rcp.receiptHeader;
    _rcpCopyCtrl.text = _rcp.copyLabel;
    _rcpFooterCtrl.text = _rcp.receiptFooter;
    _rcpReturnCtrl.text = _rcp.receiptReturnPolicy;
    _rcpNotesCtrl.text = _rcp.receiptNotes;
    _rcpServedCtrl.text = _rcp.servedByPrefix;
    _rcpPoweredCtrl.text = _rcp.poweredBy;
  }

  String _cashierLabel(Map? cashier, Map s) {
    if (cashier != null) {
      final named =
          '${cashier['firstName'] ?? ''} ${cashier['lastName'] ?? ''}'.trim();
      if (named.isNotEmpty) return named;
      final name = (cashier['name'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    return (s['cashierName'] ?? 'Cashier').toString();
  }

  Future<void> _loadAdminData({bool soft = false}) async {
    if (!mounted) return;
    setState(() {
      if (soft) {
        _refreshing = true;
      } else {
        _loading = true;
      }
      _error = null;
    });

    try {
      // Prefer local saved template; pull cloud only when local is empty.
      final savedReceipt = await PosDataService.instance.getReceiptSettings(
        forceRefresh: false,
      );
      if (mounted) {
        setState(() {
          _rcp = savedReceipt != null && savedReceipt.isNotEmpty
              ? ReceiptTemplate.fromMap(savedReceipt)
              : ReceiptTemplate.defaults();
          _syncReceiptControllersFromTemplate();
        });
      }
      if (savedReceipt == null || savedReceipt.isEmpty) {
        final cloud = await PosDataService.instance.getReceiptSettings(
          forceRefresh: true,
        );
        if (mounted && cloud != null && cloud.isNotEmpty) {
          setState(() {
            _rcp = ReceiptTemplate.fromMap(cloud);
            _syncReceiptControllersFromTemplate();
          });
        }
      }

      final token = _token;
      if (token.isEmpty) {
        if (mounted) {
          setState(() => _error = 'Sign in again to load admin data.');
        }
        return;
      }

      final api = PosApiService.instance;
      final termFuture = api.listTerminals(token);
      final userFuture = api.listCompanyUsers(token);
      final shiftFuture =
          PosDataService.instance.loadShiftHistory(limit: 100);
      final salesFuture =
          PosDataService.instance.loadSales(syncRemote: true);
      final taxFuture = api.fetchTaxContext(token);
      final auditFuture =
          api.listAuditLogs(token, query: {'limit': '80', 'page': '1'});

      final termRes = await termFuture;
      final userRes = await userFuture;
      final shiftRows = await shiftFuture;
      final salesRows = await salesFuture;
      final taxRes = await taxFuture;
      final auditRes = await auditFuture;

      if (!mounted) return;

      final errors = <String>[];
      if (!termRes.success) {
        errors.add(termRes.message.isNotEmpty
            ? termRes.message
            : 'Terminals failed');
      }
      if (!userRes.success) {
        errors.add(userRes.message.isNotEmpty
            ? userRes.message
            : 'Users failed');
      }

      setState(() {
        // Terminals — always replace so empty cloud clears stale UI.
        _terminals.clear();
        if (termRes.success && termRes.data is List) {
          final rows = (termRes.data as List).whereType<Map>().toList();
          _terminals.addAll(rows.map(_mapTerminal));
        }

        _users.clear();
        List userRows = const [];
        if (userRes.success) {
          if (userRes.data is List) {
            userRows = userRes.data as List;
          } else if (userRes.data is Map) {
            final nested = (userRes.data as Map)['users'] ??
                (userRes.data as Map)['data'] ??
                (userRes.data as Map)['items'];
            if (nested is List) userRows = nested;
          }
        }
        if (userRows.isNotEmpty) {
          _users.addAll(userRows.whereType<Map>().map((u) {
            final locs = u['locations'];
            String locLabel = '';
            if (locs is List && locs.isNotEmpty) {
              locLabel = locs
                  .map((e) {
                    if (e is Map) {
                      return (e['name'] ?? e['code'] ?? '').toString();
                    }
                    return e.toString();
                  })
                  .where((s) => s.trim().isNotEmpty)
                  .join(', ');
            } else {
              locLabel = (u['locationNames'] ?? u['locationsLabel'] ?? '')
                  .toString();
            }
            final granted = PosPagePermissions.grantedPagesFromUser(
              Map<String, dynamic>.from(u),
            );
            return _PosUser(
              id: (u['id'] ?? '').toString(),
              firstName: (u['firstName'] ?? '').toString(),
              lastName: (u['lastName'] ?? '').toString(),
              email: (u['email'] ?? '').toString(),
              role: (u['role'] ?? 'cashier').toString(),
              locations: locLabel,
              isActive: u['isActive'] != false && u['active'] != false,
              pagePermissions: granted.toList()..sort(),
              assignedTerminalId:
                  (u['assignedTerminalId'] ?? '').toString(),
            );
          }));
        }

        _applyAssignedUsersToTerminals();

        _shifts
          ..clear()
          ..addAll(shiftRows.map((s) {
            final cashier = s['cashier'] is Map ? s['cashier'] as Map : null;
            final term = s['terminal'] is Map ? s['terminal'] as Map : null;
            final countMap = s['_count'] is Map ? s['_count'] as Map : null;
            final actual = s['actualCash'] ?? s['closingCash'];
            return _Shift(
              id: (s['id'] ?? '').toString(),
              cashier: _cashierLabel(cashier, s),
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

        _sales
          ..clear()
          ..addAll(salesRows.map((r) {
            final cust = r['customer'] is Map ? r['customer'] as Map : null;
            return _Sale(
              id: (r['id'] ?? r['_id'] ?? '').toString(),
              invoiceNumber: (r['invoiceNumber'] ??
                      r['orderNumber'] ??
                      r['id'] ??
                      '#')
                  .toString(),
              customer: (cust?['name'] ??
                      r['customerName'] ??
                      'Walk-in')
                  .toString(),
              total: double.tryParse(
                      '${r['grandTotal'] ?? r['totalAmount'] ?? r['total'] ?? 0}') ??
                  0,
              status: (r['status'] ?? 'Completed').toString(),
              method: (r['paymentMethod'] ?? 'Cash').toString(),
              date: DateTime.tryParse(
                      (r['createdAt'] ?? r['date'] ?? '').toString()) ??
                  DateTime.now(),
            );
          }));

        if (taxRes.success && taxRes.data is Map) {
          _taxEnabled = (taxRes.data as Map)['enabled'] != false;
        }

        _auditLog.clear();
        if (auditRes.success) {
          List rows = const [];
          if (auditRes.data is List) {
            rows = auditRes.data as List;
          } else if (auditRes.data is Map) {
            final nested = (auditRes.data as Map)['logs'] ??
                (auditRes.data as Map)['items'];
            if (nested is List) rows = nested;
          }
          _auditLog.addAll(rows.whereType<Map>().map((a) {
            final creator =
                a['creator'] is Map ? a['creator'] as Map : null;
            final named = creator == null
                ? ''
                : '${creator['firstName'] ?? ''} ${creator['lastName'] ?? ''}'
                    .trim();
            return _AuditEntry(
              action: (a['action'] ?? 'Action').toString(),
              user: named.isNotEmpty
                  ? named
                  : (a['createdByName'] ?? a['user'] ?? 'System').toString(),
              details: (a['details'] ?? a['message'] ?? '').toString(),
              date: DateTime.tryParse(
                      (a['createdAt'] ?? a['date'] ?? '').toString()) ??
                  DateTime.now(),
            );
          }));
        }

        if (errors.isNotEmpty) {
          _error = errors.join(' · ');
        }
      });
    } catch (err) {
      if (mounted) {
        setState(() => _error = 'Failed to load admin data: $err');
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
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

  // ── POS Admin Sidebar (Accounts-style light shell) ─────────────────
  Widget _sidebar({required bool closeDrawer}) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: AdminColors.line)),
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
                      color: AdminColors.ink,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.admin_panel_settings_rounded,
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
                          'POS Admin',
                          style: TextStyle(
                            color: AdminColors.ink,
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Management & Config',
                          style: TextStyle(
                            color: AdminColors.muted,
                            fontSize: 11.5,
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
                  'ADMIN MENU',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.muted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _adminNavItems.length,
                itemBuilder: (_, i) {
                  final item = _adminNavItems[i];
                  final active = _section == item.key;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          _selectSection(item.key, closeDrawer: closeDrawer),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 11),
                        decoration: BoxDecoration(
                          color: active ? AdminColors.ink : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              item.icon,
                              size: 19,
                              color: active ? Colors.white : AdminColors.muted,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color:
                                      active ? Colors.white : AdminColors.ink,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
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
                    foregroundColor: AdminColors.ink,
                    side: const BorderSide(color: AdminColors.line),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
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
              icon: const Icon(Icons.menu_rounded, color: AdminColors.ink),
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
                Text(
                  _loading
                      ? 'Loading…'
                      : 'Terminals ${_terminals.length} · Users ${_users.length} · Shifts ${_shifts.length}',
                  style: const TextStyle(fontSize: 11.5, color: AdminColors.muted),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: (_loading || _refreshing)
                ? null
                : () => _loadAdminData(soft: true),
            icon: _refreshing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded, color: AdminColors.ink),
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
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AdminColors.ink),
            SizedBox(height: 12),
            Text('Loading admin data…',
                style: TextStyle(color: AdminColors.muted)),
          ],
        ),
      );
    }

    final body = switch (_section) {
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

    return RefreshIndicator(
      color: AdminColors.ink,
      onRefresh: () => _loadAdminData(soft: true),
      child: Column(
        children: [
          if (_error != null)
            Material(
              color: AdminColors.redBg,
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.error_outline, color: AdminColors.red),
                title: Text(
                  _error!,
                  style: const TextStyle(fontSize: 12.5, color: AdminColors.red),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(() => _error = null),
                ),
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  1. TERMINALS
  // ══════════════════════════════════════════════════════════════════
  Future<void> _createTerminal() async {
    if (!_isAdmin) {
      _toast('Only admin can create terminals', isError: true);
      return;
    }
    final name = _newTermNameCtrl.text.trim();
    final code = _newTermCodeCtrl.text.trim().toUpperCase();
    if (name.isEmpty || code.isEmpty) {
      _toast('Name and code are required', isError: true);
      return;
    }
    setState(() => _creatingTerminal = true);
    try {
      final res = await PosApiService.instance.createTerminal(_token, {
        'name': name,
        'code': code,
      });
      if (!res.success) {
        _toast(res.message.isNotEmpty ? res.message : 'Create failed',
            isError: true);
        return;
      }
      final createdId = res.data is Map
          ? (res.data as Map)['id']?.toString() ?? ''
          : '';
      if (_newTermUserId.isNotEmpty && createdId.isNotEmpty) {
        final assign = await PosApiService.instance.updateCompanyUser(
          _token,
          _newTermUserId,
          {'assignedTerminalId': createdId},
        );
        if (!assign.success) {
          _toast(
            'Terminal created but assignment failed: ${assign.message}',
            isError: true,
          );
        }
      }
      _newTermNameCtrl.clear();
      _newTermCodeCtrl.clear();
      _newTermUserId = '';
      _showCreateTerminal = false;
      _toast('Terminal created');
      await _loadAdminData(soft: true);
    } finally {
      if (mounted) setState(() => _creatingTerminal = false);
    }
  }

  Future<void> _toggleTerminal(_Terminal t) async {
    if (!_isAdmin) {
      _toast('Only admin can update terminals', isError: true);
      return;
    }
    setState(() => _busyId = t.id);
    try {
      final res = await PosApiService.instance.updateTerminal(
        _token,
        t.id,
        {'isActive': !t.isActive},
      );
      if (!res.success) {
        _toast(res.message.isNotEmpty ? res.message : 'Update failed',
            isError: true);
        return;
      }
      setState(() {
        t.isActive = !t.isActive;
        t.status = t.isActive ? 'Active' : 'Inactive';
      });
      _toast('${t.name} ${t.isActive ? "enabled" : "disabled"}');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _deleteTerminal(_Terminal t) async {
    if (!_isAdmin) {
      _toast('Only admin can delete terminals', isError: true);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete terminal?'),
        content: Text(
          'Disable and remove "${t.name}" (${t.code})? This cannot be undone from the app.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AdminColors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = t.id);
    try {
      final res = await PosApiService.instance.deleteTerminal(_token, t.id);
      if (!res.success) {
        _toast(res.message.isNotEmpty ? res.message : 'Delete failed',
            isError: true);
        return;
      }
      setState(() => _terminals.removeWhere((e) => e.id == t.id));
      _toast('Terminal deleted');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  void _showTerminalDetail(_Terminal t) {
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
            16,
            20,
            20 + MediaQuery.paddingOf(ctx).bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AdminColors.line,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    _statusBadge(t.isActive ? 'Active' : 'Inactive'),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  t.code,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    color: AdminColors.muted,
                  ),
                ),
                const SizedBox(height: 16),
                _detailRow('Location', t.locationLabel),
                _detailRow(
                  'Assigned user',
                  t.assignedUser.isEmpty
                      ? 'Unassigned'
                      : '${t.assignedUser}${t.assignedEmail.isEmpty ? '' : ' · ${t.assignedEmail}'}',
                ),
                if (t.assignedUserId.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Terminal pages (from user permissions)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AdminColors.muted,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  _permissionChipsForUserId(t.assignedUserId),
                ],
                _detailRow('Shifts opened', '${t.shiftCount}'),
                _detailRow(
                  'Last sync',
                  t.lastSyncAt != null ? _when(t.lastSyncAt!) : 'Never',
                ),
                _detailRow(
                  'Created',
                  t.createdAt != null ? _when(t.createdAt!) : '—',
                ),
                if (t.createdByName.isNotEmpty)
                  _detailRow('Created by', t.createdByName),
                if (t.deviceInfo.isNotEmpty)
                  _detailRow('Device', t.deviceInfo),
                _detailRow('Status', t.status),
                const SizedBox(height: 16),
                if (_isAdmin)
                  Row(
                    children: [
                      Expanded(
                        child: _actionBtn(
                          t.isActive ? 'Disable' : 'Enable',
                          t.isActive
                              ? AdminColors.redBg
                              : AdminColors.greenBg,
                          t.isActive ? AdminColors.red : AdminColors.green,
                          () {
                            Navigator.pop(ctx);
                            _toggleTerminal(t);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _actionBtn(
                          'Delete',
                          AdminColors.redBg,
                          AdminColors.red,
                          () {
                            Navigator.pop(ctx);
                            _deleteTerminal(t);
                          },
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                color: AdminColors.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: AdminColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _terminalsPanel() {
    final active = _terminals.where((t) => t.isActive).length;
    final assigned = _terminals.where((t) => t.assignedUser.isNotEmpty).length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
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
            if (_isAdmin)
              _actionBtn(
                _showCreateTerminal ? 'Close' : '+ New Terminal',
                _showCreateTerminal ? AdminColors.bg : AdminColors.brand,
                _showCreateTerminal ? AdminColors.ink : Colors.white,
                () => setState(() => _showCreateTerminal = !_showCreateTerminal),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: _statChip('Active', '$active', AdminColors.greenBg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip(
                    'Assigned', '$assigned', AdminColors.amberBg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip(
                    'Shifts',
                    '${_terminals.fold<int>(0, (n, t) => n + t.shiftCount)}',
                    AdminColors.bg)),
          ],
        ),
        if (_showCreateTerminal && _isAdmin) ...[
          const SizedBox(height: 12),
          _cardWrap(
            highlight: true,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Create Terminal',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Assign a user so they only see this terminal on POS login.',
                    style:
                        TextStyle(fontSize: 12.5, color: AdminColors.muted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newTermNameCtrl,
                    decoration: _adminFieldDeco('Terminal name'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _newTermCodeCtrl,
                    textCapitalization: TextCapitalization.characters,
                    decoration: _adminFieldDeco('Code (e.g. TERM-01)'),
                    onChanged: (v) {
                      final up = v.toUpperCase();
                      if (up != v) {
                        _newTermCodeCtrl.value = TextEditingValue(
                          text: up,
                          selection:
                              TextSelection.collapsed(offset: up.length),
                        );
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _newTermUserId.isEmpty ? null : _newTermUserId,
                    items: [
                      const DropdownMenuItem(
                          value: '', child: Text('Assign user (optional)')),
                      for (final u in _users)
                        DropdownMenuItem(
                          value: u.id,
                          child: Text(
                            '${u.displayName}${u.assignedTerminalId.isEmpty ? '' : ' · already assigned'}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) =>
                        setState(() => _newTermUserId = v ?? ''),
                    decoration: _adminFieldDeco('Assigned user'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _actionBtn(
                          _creatingTerminal ? 'Creating…' : 'Create',
                          AdminColors.brand,
                          Colors.white,
                          _creatingTerminal ? () {} : _createTerminal,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _actionBtn(
                        'Cancel',
                        AdminColors.bg,
                        AdminColors.muted,
                        () => setState(() {
                          _showCreateTerminal = false;
                          _newTermNameCtrl.clear();
                          _newTermCodeCtrl.clear();
                          _newTermUserId = '';
                        }),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (_terminals.isEmpty)
          _emptyState('No terminals yet. Create one to start POS shifts.')
        else
          _wide ? _terminalsTable() : _terminalsCards(),
      ],
    );
  }

  InputDecoration _adminFieldDeco(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AdminColors.bg,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AdminColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: AdminColors.line),
      ),
    );
  }

  Widget _statChip(String label, String value, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AdminColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  color: AdminColors.muted,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800)),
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
            DataColumn(label: Text('Location')),
            DataColumn(label: Text('Assigned User')),
            DataColumn(label: Text('Shifts')),
            DataColumn(label: Text('Last Sync')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: [
            for (final t in _terminals)
              DataRow(cells: [
                DataCell(
                  InkWell(
                    onTap: () => _showTerminalDetail(t),
                    child: Text(t.name,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            decoration: TextDecoration.underline)),
                  ),
                ),
                DataCell(Text(t.code,
                    style: const TextStyle(
                        fontFamily: 'monospace', fontSize: 12))),
                DataCell(Text(t.locationLabel,
                    style: const TextStyle(fontSize: 12))),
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
                DataCell(Text('${t.shiftCount}')),
                DataCell(Text(
                  t.lastSyncAt != null ? _when(t.lastSyncAt!) : '—',
                  style: const TextStyle(fontSize: 12),
                )),
                DataCell(_statusBadge(t.isActive ? 'Active' : 'Inactive')),
                DataCell(_busyId == t.id
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _actionBtn(
                            'Details',
                            AdminColors.bg,
                            AdminColors.ink,
                            () => _showTerminalDetail(t),
                          ),
                          if (_isAdmin) ...[
                            const SizedBox(width: 6),
                            _actionBtn(
                              t.isActive ? 'Disable' : 'Enable',
                              t.isActive
                                  ? AdminColors.redBg
                                  : AdminColors.greenBg,
                              t.isActive
                                  ? AdminColors.red
                                  : AdminColors.green,
                              () => _toggleTerminal(t),
                            ),
                            const SizedBox(width: 6),
                            _actionBtn(
                              'Delete',
                              AdminColors.redBg,
                              AdminColors.red,
                              () => _deleteTerminal(t),
                            ),
                          ],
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
            child: InkWell(
              onTap: () => _showTerminalDetail(t),
              borderRadius: BorderRadius.circular(14),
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
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700)),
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
                    const SizedBox(height: 10),
                    Text('Location: ${t.locationLabel}',
                        style: const TextStyle(
                            fontSize: 12.5, color: AdminColors.muted)),
                    const SizedBox(height: 4),
                    Text(
                      t.assignedUser.isEmpty
                          ? 'Assigned: Unassigned'
                          : 'Assigned: ${t.assignedUser}',
                      style: const TextStyle(
                          fontSize: 12.5, color: AdminColors.ink),
                    ),
                    if (t.assignedUserId.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      _permissionChipsForUserId(t.assignedUserId),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      'Shifts: ${t.shiftCount} · Last sync: ${t.lastSyncAt != null ? _when(t.lastSyncAt!) : 'Never'}',
                      style: const TextStyle(
                          fontSize: 11.5, color: AdminColors.muted),
                    ),
                    const SizedBox(height: 10),
                    if (_busyId == t.id)
                      const LinearProgressIndicator(minHeight: 2)
                    else
                      Row(
                        children: [
                          _actionBtn(
                            'Details',
                            AdminColors.bg,
                            AdminColors.ink,
                            () => _showTerminalDetail(t),
                          ),
                          if (_isAdmin) ...[
                            const SizedBox(width: 8),
                            _actionBtn(
                              t.isActive ? 'Disable' : 'Enable',
                              t.isActive
                                  ? AdminColors.redBg
                                  : AdminColors.greenBg,
                              t.isActive
                                  ? AdminColors.red
                                  : AdminColors.green,
                              () => _toggleTerminal(t),
                            ),
                            const SizedBox(width: 8),
                            _actionBtn(
                              'Delete',
                              AdminColors.redBg,
                              AdminColors.red,
                              () => _deleteTerminal(t),
                            ),
                          ],
                        ],
                      ),
                  ],
                ),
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
  Future<void> _saveUserAssignment(_PosUser u) async {
    if (!_isAdmin) {
      _toast('Only admin can assign terminals', isError: true);
      return;
    }
    setState(() => _savingUserId = u.id);
    try {
      final res = await PosApiService.instance.updateCompanyUser(
        _token,
        u.id,
        {
          'assignedTerminalId':
              u.assignedTerminalId.isEmpty ? null : u.assignedTerminalId,
        },
      );
      if (!res.success) {
        _toast(res.message.isNotEmpty ? res.message : 'Save failed',
            isError: true);
        return;
      }
      setState(() {
        u.markAssignmentSaved();
        _applyAssignedUsersToTerminals();
      });
      _toast('Assignment saved for ${u.displayName}');
    } finally {
      if (mounted) setState(() => _savingUserId = '');
    }
  }

  String _terminalNameFor(String id) {
    if (id.isEmpty) return 'No terminal';
    for (final t in _terminals) {
      if (t.id == id) return '${t.name} · ${t.code}';
    }
    return 'Unknown terminal';
  }

  Future<void> _openAddUserDialog() async {
    if (!_isAdmin) {
      _toast('Only admin/manager can add users', isError: true);
      return;
    }

    final created = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _AddUserDialog(
        token: _token,
        terminals: _terminals
            .map((t) => MapEntry(t.id, '${t.name} · ${t.code}'))
            .toList(),
        fieldDeco: _adminFieldDeco,
      ),
    );

    if (created == true && mounted) {
      _toast('User created');
      // Wait for dialog route animation so we don't rebuild during dispose.
      await Future<void>.delayed(const Duration(milliseconds: 320));
      if (!mounted) return;
      await _loadAdminData(soft: true);
    }
  }

  Widget _usersPanel() {
    final assigned = _users.where((u) => u.assignedTerminalId.isNotEmpty).length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Users (${_users.length})',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Add users and assign each cashier a POS terminal.',
                    style: TextStyle(fontSize: 13, color: AdminColors.muted),
                  ),
                ],
              ),
            ),
            if (_isAdmin)
              _actionBtn(
                '+ Add User',
                AdminColors.brand,
                Colors.white,
                _openAddUserDialog,
              ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child: _statChip(
                    'Assigned', '$assigned', AdminColors.greenBg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip('Unassigned',
                    '${_users.length - assigned}', AdminColors.amberBg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip(
                    'Terminals', '${_terminals.length}', AdminColors.bg)),
          ],
        ),
        const SizedBox(height: 14),
        if (_users.isEmpty)
          _emptyState('No company users yet. Tap + Add User to create one.')
        else
          _wide ? _usersTable() : _usersCards(),
      ],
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
            DataColumn(label: Text('Status')),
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
                DataCell(_statusBadge(u.isActive ? 'Active' : 'Inactive')),
                DataCell(Text(u.locations.isEmpty ? '—' : u.locations,
                    style: const TextStyle(color: AdminColors.muted))),
                DataCell(_terminalDropdown(u)),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_isAdmin)
                      _actionBtn(
                        'Pages',
                        AdminColors.bg,
                        AdminColors.ink,
                        () => _openEditPermissions(u),
                      ),
                    const SizedBox(width: 8),
                    _savingUserId == u.id
                        ? const SizedBox(
                            width: 24,
                            height: 24,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : _actionBtn(
                            u.assignmentDirty ? 'Save' : 'Saved',
                            u.assignmentDirty
                                ? AdminColors.brand
                                : AdminColors.bg,
                            u.assignmentDirty
                                ? Colors.white
                                : AdminColors.muted,
                            u.assignmentDirty
                                ? () => _saveUserAssignment(u)
                                : () {},
                          ),
                  ],
                )),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(u.displayName,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      _statusBadge(u.isActive ? 'Active' : 'Inactive'),
                    ],
                  ),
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
                  const SizedBox(height: 4),
                  Text(
                    'Current: ${_terminalNameFor(u.assignedTerminalId)}',
                    style: const TextStyle(
                        fontSize: 12, color: AdminColors.ink),
                  ),
                  if (u.pagePermissions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _permissionChipWrap(u.pagePermissions),
                  ],
                  const SizedBox(height: 10),
                  _terminalDropdown(u),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (_isAdmin)
                        _actionBtn(
                          'Pages',
                          AdminColors.bg,
                          AdminColors.ink,
                          () => _openEditPermissions(u),
                        ),
                      if (_isAdmin) const SizedBox(width: 8),
                      _actionBtn(
                        _savingUserId == u.id
                            ? 'Saving…'
                            : (u.assignmentDirty
                                ? 'Save assignment'
                                : 'Saved'),
                        u.assignmentDirty
                            ? AdminColors.brand
                            : AdminColors.bg,
                        u.assignmentDirty ? Colors.white : AdminColors.muted,
                        (_savingUserId == u.id || !u.assignmentDirty)
                            ? () {}
                            : () => _saveUserAssignment(u),
                      ),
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

  Widget _permissionChipsForUserId(String userId) {
    _PosUser? match;
    for (final u in _users) {
      if (u.id == userId) {
        match = u;
        break;
      }
    }
    if (match == null) {
      return const Text(
        'No permission data',
        style: TextStyle(fontSize: 12, color: AdminColors.muted),
      );
    }
    if (match.role.toLowerCase() == 'manager' &&
        !match.pagePermissions.contains(PosPagePermissions.profile)) {
      return _permissionChipWrap(const ['All pages except Profile & Company']);
    }
    if (match.role.toLowerCase() == 'admin' ||
        match.role.toLowerCase() == 'manager') {
      return _permissionChipWrap(const ['All pages']);
    }
    if (match.pagePermissions.isEmpty) {
      return _permissionChipWrap(
        PosPagePermissions.defaultCashierPages().toList()..sort(),
      );
    }
    return _permissionChipWrap(match.pagePermissions);
  }

  Widget _permissionChipWrap(List<String> pages) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final page in pages)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AdminColors.bg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AdminColors.line),
            ),
            child: Text(
              page == 'All pages'
                  ? page
                  : PosPagePermissions.labelForPage(page),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AdminColors.ink,
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openEditPermissions(_PosUser u) async {
    if (!_isAdmin) return;
    final selected = await showDialog<Set<String>>(
      context: context,
      builder: (ctx) => _PagePermissionsDialog(
        title: 'Pages for ${u.displayName}',
        initiallySelected: u.pagePermissions.toSet(),
      ),
    );
    if (selected == null || !mounted) return;
    setState(() => _savingUserId = u.id);
    try {
      final res = await PosApiService.instance.updateCompanyUser(
        _token,
        u.id,
        {'permissions': PosPagePermissions.toApiPayload(selected)},
      );
      if (!res.success) {
        _toast(
          res.message.isNotEmpty ? res.message : 'Could not update pages',
          isError: true,
        );
        return;
      }
      setState(() {
        u.pagePermissions = selected.toList()..sort();
      });
      _toast('Pages updated for ${u.displayName}');
    } finally {
      if (mounted) setState(() => _savingUserId = '');
    }
  }

  Widget _terminalDropdown(_PosUser u) {
    final items = [
      const DropdownMenuItem(value: '', child: Text('— No terminal —')),
      for (final t in _terminals)
        DropdownMenuItem(value: t.id, child: Text('${t.name} · ${t.code}')),
    ];
    final current = u.assignedTerminalId;
    final hasValue =
        current.isEmpty || _terminals.any((t) => t.id == current);
    return SizedBox(
      width: 240,
      child: DropdownButtonFormField<String>(
        key: ValueKey('term-dd-${u.id}-$current'),
        initialValue: hasValue ? current : '',
        items: items,
        onChanged: _isAdmin
            ? (v) => setState(() => u.assignedTerminalId = v ?? '')
            : null,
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

  DateTime? _adminDayFrom = BusinessDay.periodStart();
  DateTime? _adminDayTo =
      BusinessDay.periodEnd().subtract(const Duration(milliseconds: 1));

  bool _inAdminDay(DateTime dt) {
    if (_adminDayFrom != null && dt.isBefore(_adminDayFrom!)) return false;
    if (_adminDayTo != null && dt.isAfter(_adminDayTo!)) return false;
    return true;
  }

  List<_Shift> get _filteredShifts => _shifts
      .where((s) =>
          _inAdminDay(s.openedAt) ||
          (s.closedAt != null && _inAdminDay(s.closedAt!)))
      .toList();

  List<_Sale> get _filteredSales =>
      _sales.where((s) => _inAdminDay(s.date)).toList();

  Widget _adminDayFilterBar() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _chipBtn('Today 10→10', () {
            final now = DateTime.now();
            setState(() {
              _adminDayFrom = BusinessDay.periodStart(now);
              _adminDayTo = BusinessDay.periodEnd(now)
                  .subtract(const Duration(milliseconds: 1));
            });
          }),
          _chipBtn('All', () {
            setState(() {
              _adminDayFrom = null;
              _adminDayTo = null;
            });
          }),
          _chipBtn(
            _adminDayFrom == null
                ? 'Pick day'
                : '${_when(_adminDayFrom!).split(',').first} → ${_adminDayTo != null ? _when(_adminDayTo!).split(',').first : '…'}',
            () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _adminDayFrom ?? DateTime.now(),
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked == null) return;
              final start = DateTime(
                picked.year,
                picked.month,
                picked.day,
                BusinessDay.startHour,
              );
              setState(() {
                _adminDayFrom = start;
                _adminDayTo =
                    start.add(const Duration(days: 1, milliseconds: -1));
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _chipBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AdminColors.bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AdminColors.line),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AdminColors.ink,
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  3. SHIFTS
  // ══════════════════════════════════════════════════════════════════
  Widget _shiftsPanel() {
    final rows = _filteredShifts;
    final openCount =
        rows.where((s) => s.status.toLowerCase() == 'open').length;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Shift History (${rows.length})',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AdminColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Business day runs 10:00 → 10:00 · open/close amounts & times',
          style: TextStyle(fontSize: 12, color: AdminColors.muted),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
                child:
                    _statChip('In period', '${rows.length}', AdminColors.bg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip(
                    'Open now', '$openCount', AdminColors.greenBg)),
            const SizedBox(width: 8),
            Expanded(
                child: _statChip(
                    'Sales',
                    '${rows.fold<int>(0, (n, s) => n + s.salesCount)}',
                    AdminColors.amberBg)),
          ],
        ),
        const SizedBox(height: 10),
        _adminDayFilterBar(),
        if (rows.isEmpty)
          _emptyState('No shifts in this period')
        else
          _wide ? _shiftsTable(rows) : _shiftsCards(rows),
      ],
    );
  }

  Widget _shiftsTable(List<_Shift> rows) {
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
            DataColumn(label: Text('Expected'), numeric: true),
            DataColumn(label: Text('Closed amt'), numeric: true),
            DataColumn(label: Text('Diff'), numeric: true),
            DataColumn(label: Text('Sales')),
            DataColumn(label: Text('Opened')),
            DataColumn(label: Text('Closed')),
          ],
          rows: [
            for (final s in rows)
              DataRow(cells: [
                DataCell(Text(s.cashier)),
                DataCell(Text(s.terminal)),
                DataCell(_statusBadge(s.status)),
                DataCell(Text(_money(s.openingCash))),
                DataCell(Text(s.expectedCash != null
                    ? _money(s.expectedCash!)
                    : '—')),
                DataCell(Text(
                    s.actualCash != null ? _money(s.actualCash!) : '—')),
                DataCell(Text(
                    s.difference != null ? _money(s.difference!) : '—')),
                DataCell(Text('${s.salesCount}')),
                DataCell(Text(_when(s.openedAt),
                    style: const TextStyle(fontSize: 12))),
                DataCell(Text(
                    s.closedAt != null ? _when(s.closedAt!) : '—',
                    style: const TextStyle(fontSize: 12))),
              ]),
          ],
        ),
      ),
    );
  }

  Widget _shiftsCards(List<_Shift> rows) {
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
                        child: Text(s.cashier,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700)),
                      ),
                      _statusBadge(s.status),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Terminal: ${s.terminal} · Sales: ${s.salesCount}',
                      style: const TextStyle(
                          fontSize: 12, color: AdminColors.muted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      _kpiMini('Opening', _money(s.openingCash)),
                      _kpiMini(
                          'Expected',
                          s.expectedCash != null
                              ? _money(s.expectedCash!)
                              : '—'),
                      _kpiMini(
                          'Closed',
                          s.actualCash != null
                              ? _money(s.actualCash!)
                              : '—'),
                      if (s.difference != null)
                        _kpiMini('Diff', _money(s.difference!)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Opened: ${_when(s.openedAt)}${s.closedAt != null ? ' · Closed: ${_when(s.closedAt!)}' : ''}',
                    style: const TextStyle(
                        fontSize: 11, color: AdminColors.muted),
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
  //  4. SALES
  // ══════════════════════════════════════════════════════════════════
  Widget _salesPanel() {
    final daySales = _filteredSales;
    final filtered = _salesFilter.isEmpty
        ? daySales
        : daySales.where((s) => s.status == _salesFilter).toList();
    final dayTotal = filtered.fold(0.0, (n, s) => n + s.total);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 6),
          Text(
            '${filtered.length} sales · ${_money(dayTotal)} · day 10:00→10:00',
            style: const TextStyle(fontSize: 12, color: AdminColors.muted),
          ),
          const SizedBox(height: 10),
          _adminDayFilterBar(),
          _wide ? _salesTable(filtered) : _salesCards(filtered),
      ],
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
            DataColumn(label: Text('Method')),
            DataColumn(label: Text('Total'), numeric: true),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Time')),
            DataColumn(label: Text('Actions')),
          ],
          rows: [
            for (final s in rows)
              DataRow(cells: [
                DataCell(Text(s.invoiceNumber,
                    style: const TextStyle(fontWeight: FontWeight.w700))),
                DataCell(Text(s.customer)),
                DataCell(Text(s.method)),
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
                  Text('${s.customer} · ${s.method} · ${_money(s.total)}',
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
  //  6. RECEIPT (mirrors accounting-desktop management-receipt-editor.js)
  // ══════════════════════════════════════════════════════════════════
  Widget _receiptPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Receipt Template',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AdminColors.ink,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Company-wide logo, store details, and receipt text synced for thermal printing.',
                      style: TextStyle(fontSize: 13, color: AdminColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _syncReceiptFromCloud,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AdminColors.ink,
                  side: const BorderSide(color: AdminColors.line),
                ),
                child: const Text('Sync'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: _resetReceiptDefaults,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AdminColors.ink,
                  side: const BorderSide(color: AdminColors.line),
                ),
                child: const Text('Reset'),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _rcpSaving ? null : _saveReceiptTemplate,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AdminColors.brand,
                  foregroundColor: Colors.white,
                ),
                child: Text(_rcpSaving ? 'Saving...' : 'Save Receipt'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _wide ? _receiptWide() : _receiptMobile(),
        ],
      ),
    );
  }

  void _resetReceiptDefaults() {
    setState(() {
      _rcp = ReceiptTemplate.defaults();
      _syncReceiptControllersFromTemplate();
    });
    _toast('Defaults restored. Tap Save Receipt to apply.');
  }

  Future<void> _syncReceiptFromCloud() async {
    setState(() => _rcpSaving = true);
    try {
      final cloud = await PosDataService.instance.getReceiptSettings(
        forceRefresh: true,
      );
      if (!mounted) return;
      if (cloud == null || cloud.isEmpty) {
        _toast('Could not sync receipt from cloud', isError: true);
        return;
      }
      setState(() {
        _rcp = ReceiptTemplate.fromMap(cloud);
        _syncReceiptControllersFromTemplate();
      });
      _toast('Receipt template synced from cloud');
    } finally {
      if (mounted) setState(() => _rcpSaving = false);
    }
  }

  void _applyControllersToTemplate() {
    _rcp.storeName = _rcpStoreNameCtrl.text.trim();
    _rcp.storeAddress = _rcpAddressCtrl.text.trim();
    _rcp.phone = _rcpPhoneCtrl.text.trim();
    _rcp.email = _rcpEmailCtrl.text.trim();
    _rcp.website = _rcpWebsiteCtrl.text.trim();
    _rcp.taxId = _rcpTaxIdCtrl.text.trim();
    _rcp.storeLogo = _rcpLogoUrlCtrl.text.trim().isNotEmpty
        ? _rcpLogoUrlCtrl.text.trim()
        : _rcp.storeLogo;
    _rcp.receiptHeader = _rcpHeaderCtrl.text;
    _rcp.copyLabel = _rcpCopyCtrl.text;
    _rcp.receiptFooter = _rcpFooterCtrl.text;
    _rcp.receiptReturnPolicy = _rcpReturnCtrl.text;
    _rcp.receiptNotes = _rcpNotesCtrl.text;
    _rcp.servedByPrefix = _rcpServedCtrl.text;
    _rcp.poweredBy = _rcpPoweredCtrl.text;
  }

  Future<void> _saveReceiptTemplate() async {
    setState(() => _rcpSaving = true);
    try {
      _applyControllersToTemplate();
      final res =
          await PosDataService.instance.saveReceiptSettings(_rcp.toMap());
      if (!mounted) return;
      if (res.success && res.data is Map) {
        setState(() {
          _rcp = ReceiptTemplate.fromMap(
            Map<String, dynamic>.from(res.data as Map),
          );
          _syncReceiptControllersFromTemplate();
        });
      }
      _toast(
        res.message.isNotEmpty ? res.message : 'Receipt template saved.',
        isError: !res.success,
      );
    } finally {
      if (mounted) setState(() => _rcpSaving = false);
    }
  }

  Widget _receiptWide() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _receiptForm()),
        const SizedBox(width: 20),
        SizedBox(width: 340, child: _receiptPreview()),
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

  Widget _rcpInput(
    String label,
    TextEditingController ctrl,
    void Function(String) onChanged, {
    String? hint,
    int lines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AdminColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: ctrl,
            maxLines: lines,
            onChanged: (v) => setState(() => onChanged(v)),
            style: const TextStyle(fontSize: 13.5),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AdminColors.line),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AdminColors.line),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rcpSwitch(String label, bool val, void Function(bool) onChanged) {
    return FilterChip(
      label: Text(label),
      selected: val,
      onSelected: (v) => setState(() => onChanged(v)),
      selectedColor: AdminColors.brand.withValues(alpha: 0.14),
      checkmarkColor: AdminColors.brand,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: val ? AdminColors.brand : AdminColors.ink,
      ),
    );
  }

  Widget _receiptForm() {
    return _cardWrap(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Store Details (blank = company profile)',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            _rcpInput('Store Name', _rcpStoreNameCtrl,
                (v) => _rcp.storeName = v,
                hint: 'Uses company name if empty'),
            _rcpInput('Store Address', _rcpAddressCtrl,
                (v) => _rcp.storeAddress = v),
            _rcpInput('Phone', _rcpPhoneCtrl, (v) => _rcp.phone = v),
            _rcpInput('Email', _rcpEmailCtrl, (v) => _rcp.email = v),
            _rcpInput('Website', _rcpWebsiteCtrl, (v) => _rcp.website = v),
            _rcpInput('NTN / Tax ID', _rcpTaxIdCtrl, (v) => _rcp.taxId = v),
            const SizedBox(height: 4),
            const Text('Receipt Logo',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AdminColors.muted)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AdminColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AdminColors.line),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 52,
                    height: 52,
                    child: PosImageView(
                      source: _rcp.storeLogo,
                      fit: BoxFit.contain,
                      borderRadius: BorderRadius.circular(8),
                      fallback: const Icon(Icons.store_rounded,
                          color: AdminColors.muted),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () async {
                            final path =
                                await PosImageHelper.pickImageWithSheet(
                              context,
                              hasExisting: _rcp.storeLogo.isNotEmpty,
                            );
                            if (path != null && mounted) {
                              setState(() {
                                _rcp.storeLogo = path;
                                _rcpLogoUrlCtrl.text = path;
                                if (path.isNotEmpty) _rcp.showLogo = true;
                              });
                            }
                          },
                          icon: const Icon(Icons.add_a_photo_outlined, size: 16),
                          label: Text(_rcp.storeLogo.isEmpty
                              ? 'Camera / Gallery'
                              : 'Change Logo'),
                        ),
                        if (_rcp.storeLogo.isNotEmpty)
                          TextButton(
                            onPressed: () => setState(() {
                              _rcp.storeLogo = '';
                              _rcpLogoUrlCtrl.clear();
                              _rcp.showLogo = false;
                            }),
                            child: const Text('Remove',
                                style: TextStyle(color: AdminColors.red)),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            _rcpInput('Or Logo URL', _rcpLogoUrlCtrl, (v) {
              _rcp.storeLogo = v.trim();
              if (_rcp.storeLogo.isNotEmpty) _rcp.showLogo = true;
            }, hint: 'https://...'),
            const SizedBox(height: 10),
            const Text('Receipt Content',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            _rcpInput('Header Text', _rcpHeaderCtrl,
                (v) => _rcp.receiptHeader = v),
            _rcpInput('Copy Label', _rcpCopyCtrl,
                (v) => _rcp.copyLabel = v,
                hint: 'e.g. CUSTOMER COPY'),
            _rcpInput('Footer Text', _rcpFooterCtrl,
                (v) => _rcp.receiptFooter = v),
            _rcpInput('Return / Exchange Policy', _rcpReturnCtrl,
                (v) => _rcp.receiptReturnPolicy = v,
                lines: 2),
            _rcpInput('Extra Notes', _rcpNotesCtrl,
                (v) => _rcp.receiptNotes = v,
                lines: 2),
            _rcpInput('Served By Prefix', _rcpServedCtrl,
                (v) => _rcp.servedByPrefix = v),
            _rcpInput('Bottom Line', _rcpPoweredCtrl,
                (v) => _rcp.poweredBy = v),
            const SizedBox(height: 6),
            const Text('Thermal Paper Width',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AdminColors.muted)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [58, 80].map((w) {
                final sel = _rcp.thermalPaperWidthMm == w;
                return ChoiceChip(
                  label: Text('${w}mm'),
                  selected: sel,
                  onSelected: (_) =>
                      setState(() => _rcp.thermalPaperWidthMm = w),
                  selectedColor: AdminColors.brand,
                  labelStyle: TextStyle(
                    color: sel ? Colors.white : AdminColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text('Show / Hide Sections',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.ink)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _rcpSwitch('Logo', _rcp.showLogo, (v) => _rcp.showLogo = v),
                _rcpSwitch(
                    'Address', _rcp.showAddress, (v) => _rcp.showAddress = v),
                _rcpSwitch('Phone', _rcp.showPhone, (v) => _rcp.showPhone = v),
                _rcpSwitch('Email', _rcp.showEmail, (v) => _rcp.showEmail = v),
                _rcpSwitch(
                    'Website', _rcp.showWebsite, (v) => _rcp.showWebsite = v),
                _rcpSwitch('Tax ID', _rcp.showTaxId, (v) => _rcp.showTaxId = v),
                _rcpSwitch(
                    'Barcode', _rcp.showBarcode, (v) => _rcp.showBarcode = v),
                _rcpSwitch('SKU', _rcp.showSku, (v) => _rcp.showSku = v),
                _rcpSwitch(
                    'Cashier', _rcp.showCashier, (v) => _rcp.showCashier = v),
                _rcpSwitch(
                    'Terminal', _rcp.showTerminal, (v) => _rcp.showTerminal = v),
                _rcpSwitch('Loyalty Points', _rcp.showLoyalty,
                    (v) => _rcp.showLoyalty = v),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: _actionBtn(
                _rcpSaving ? 'Saving...' : 'Save Receipt Template',
                AdminColors.brand,
                Colors.white,
                _rcpSaving ? () {} : _saveReceiptTemplate,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _receiptPreview() {
    final sample = ReceiptSaleData.sample();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'LIVE PREVIEW',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AdminColors.muted,
                  letterSpacing: 0.6,
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () => ReceiptService.instance.printThermalReceipt(
                sale: sample,
                template: _rcp,
              ),
              icon: const Icon(Icons.print_rounded, size: 16),
              label: const Text('Test Print'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFE5E7EB),
            borderRadius: BorderRadius.circular(14),
          ),
          child: PosReceiptPaper(template: _rcp, sale: sample),
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  7. TAX
  // ══════════════════════════════════════════════════════════════════
  Future<void> _setTaxEnabled(bool enabled) async {
    final prev = _taxEnabled;
    setState(() => _taxEnabled = enabled);
    final res =
        await PosApiService.instance.setTaxEnabled(_token, enabled);
    if (!mounted) return;
    if (!res.success) {
      setState(() => _taxEnabled = prev);
      _toast(res.message.isNotEmpty ? res.message : 'Tax update failed',
          isError: true);
      return;
    }
    _toast(enabled ? 'Taxation enabled' : 'Taxation disabled');
  }

  Widget _taxPanel() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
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
              _actionBtn(
                '↻ Refresh',
                AdminColors.bg,
                AdminColors.muted,
                () => _loadAdminData(soft: true),
              ),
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
                    onChanged: _isAdmin ? _setTaxEnabled : null,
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
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Audit Log (${_auditLog.length})',
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AdminColors.ink,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Shift open/close, voids, and admin actions',
          style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
        ),
        const SizedBox(height: 14),
        _wide ? _auditTable() : _auditCards(),
      ],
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

/// Isolated stateful dialog so controllers dispose cleanly after the route
/// animation — avoids `_dependents.isEmpty` / wrong build-scope crashes.
class _AddUserDialog extends StatefulWidget {
  final String token;
  final List<MapEntry<String, String>> terminals;
  final InputDecoration Function(String label) fieldDeco;

  const _AddUserDialog({
    required this.token,
    required this.terminals,
    required this.fieldDeco,
  });

  @override
  State<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends State<_AddUserDialog> {
  final _firstCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  String _role = 'cashier';
  String _terminalId = '';
  bool _obscure = true;
  bool _saving = false;
  String? _formError;
  late Set<String> _pages;

  @override
  void initState() {
    super.initState();
    _pages = PosPagePermissions.defaultCashierPages();
  }

  @override
  void dispose() {
    _firstCtrl.dispose();
    _lastCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _onRoleChanged(String role) {
    _role = role;
    setState(() {
      if (role == 'admin' || role == 'manager') {
        _pages = {
          for (final p in PosPagePermissions.catalog)
            if (role == 'admin' || p.page != PosPagePermissions.profile) p.page,
        };
      } else if (_pages.isEmpty) {
        _pages = PosPagePermissions.defaultCashierPages();
      }
    });
  }

  Future<void> _submit() async {
    final first = _firstCtrl.text.trim();
    final last = _lastCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final pass = _passCtrl.text;
    if (first.isEmpty || last.isEmpty || email.isEmpty) {
      setState(() =>
          _formError = 'First name, last name and email are required');
      return;
    }
    if (pass.length < 6) {
      setState(() => _formError = 'Password must be at least 6 characters');
      return;
    }
    if (_pages.isEmpty) {
      setState(() => _formError = 'Select at least one page permission');
      return;
    }
    setState(() {
      _saving = true;
      _formError = null;
    });
    try {
      final body = <String, dynamic>{
        'firstName': first,
        'lastName': last,
        'email': email,
        'password': pass,
        'phone': _phoneCtrl.text.trim(),
        'role': _role,
        'locationIds': <String>[],
        'permissions': PosPagePermissions.toApiPayload(_pages),
      };
      if (_terminalId.isNotEmpty) {
        body['assignedTerminalId'] = _terminalId;
      }
      final res =
          await PosApiService.instance.createCompanyUser(widget.token, body);
      if (!mounted) return;
      if (!res.success) {
        setState(() {
          _saving = false;
          _formError =
              res.message.isNotEmpty ? res.message : 'Failed to create user';
        });
        return;
      }
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _formError = '$err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add user'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_formError != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AdminColors.redBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _formError!,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AdminColors.red,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _firstCtrl,
                      textCapitalization: TextCapitalization.words,
                      enabled: !_saving,
                      decoration: widget.fieldDeco('First name'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _lastCtrl,
                      textCapitalization: TextCapitalization.words,
                      enabled: !_saving,
                      decoration: widget.fieldDeco('Last name'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                enabled: !_saving,
                decoration: widget.fieldDeco('Email'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _passCtrl,
                obscureText: _obscure,
                enabled: !_saving,
                decoration: widget.fieldDeco('Password (min 6)').copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: _saving
                        ? null
                        : () => setState(() => _obscure = !_obscure),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                enabled: !_saving,
                decoration: widget.fieldDeco('Phone (optional)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: 'cashier',
                decoration: widget.fieldDeco('Role'),
                items: const [
                  DropdownMenuItem(value: 'cashier', child: Text('Cashier')),
                  DropdownMenuItem(value: 'manager', child: Text('Manager')),
                  DropdownMenuItem(value: 'user', child: Text('User')),
                  DropdownMenuItem(value: 'admin', child: Text('Admin')),
                ],
                onChanged: _saving
                    ? null
                    : (v) => _onRoleChanged(v ?? 'cashier'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: '',
                decoration:
                    widget.fieldDeco('Assigned terminal (optional)'),
                items: [
                  const DropdownMenuItem(
                      value: '', child: Text('— No terminal —')),
                  for (final t in widget.terminals)
                    DropdownMenuItem(value: t.key, child: Text(t.value)),
                ],
                onChanged: _saving
                    ? null
                    : (v) => _terminalId = v ?? '',
              ),
              const SizedBox(height: 14),
              const Text(
                'Page access',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AdminColors.ink,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Only selected pages will show on that user’s POS / terminal.',
                style: TextStyle(fontSize: 12, color: AdminColors.muted),
              ),
              const SizedBox(height: 8),
              _PagePermissionChecklist(
                selected: _pages,
                enabled: !_saving,
                onChanged: (next) => setState(() => _pages = next),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminColors.brand,
            foregroundColor: Colors.white,
          ),
          child: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Create user'),
        ),
      ],
    );
  }
}

class _PagePermissionsDialog extends StatefulWidget {
  final String title;
  final Set<String> initiallySelected;

  const _PagePermissionsDialog({
    required this.title,
    required this.initiallySelected,
  });

  @override
  State<_PagePermissionsDialog> createState() => _PagePermissionsDialogState();
}

class _PagePermissionsDialogState extends State<_PagePermissionsDialog> {
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = {
      ...(widget.initiallySelected.isEmpty
          ? PosPagePermissions.defaultCashierPages()
          : widget.initiallySelected),
    };
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: _PagePermissionChecklist(
            selected: _selected,
            enabled: true,
            onChanged: (next) => setState(() => _selected = next),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _selected.isEmpty
              ? null
              : () => Navigator.pop(context, _selected),
          style: ElevatedButton.styleFrom(
            backgroundColor: AdminColors.brand,
            foregroundColor: Colors.white,
          ),
          child: const Text('Save pages'),
        ),
      ],
    );
  }
}

class _PagePermissionChecklist extends StatelessWidget {
  final Set<String> selected;
  final bool enabled;
  final ValueChanged<Set<String>> onChanged;

  const _PagePermissionChecklist({
    required this.selected,
    required this.enabled,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: !enabled
                    ? null
                    : () => onChanged({
                          for (final p in PosPagePermissions.catalog) p.page,
                        }),
                child: const Text('Select all'),
              ),
              TextButton(
                onPressed: !enabled
                    ? null
                    : () =>
                        onChanged(PosPagePermissions.defaultCashierPages()),
                child: const Text('Cashier defaults'),
              ),
              TextButton(
                onPressed: !enabled ? null : () => onChanged({}),
                child: const Text('Clear'),
              ),
            ],
          ),
        ),
        for (final p in PosPagePermissions.catalog)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: selected.contains(p.page),
            title: Text(
              p.label,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              p.page,
              style: const TextStyle(fontSize: 11, color: AdminColors.muted),
            ),
            onChanged: !enabled
                ? null
                : (v) {
                    final next = {...selected};
                    if (v == true) {
                      next.add(p.page);
                    } else {
                      next.remove(p.page);
                    }
                    onChanged(next);
                  },
          ),
      ],
    );
  }
}
