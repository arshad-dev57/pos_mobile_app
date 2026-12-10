import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/screens/login_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/shift_actions.dart';
import 'package:bisonstechs_pos_mobile/services/backend_api_service.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _bg = Color(0xFFF7F7F8);
  static const _ink = Color(0xFF111111);
  static const _muted = Color(0xFF8E8E93);
  static const _line = Color(0xFFEAEAEE);
  static const _pBlue = Color(0xFFBCE3F7);
  static const _pYellow = Color(0xFFFDF196);
  static const _pGreen = Color(0xFFC9F2A8);
  static const _pPurple = Color(0xFFC5B9F5);
  static const _pCoral = Color(0xFFF9B994);

  bool _loading = true;
  CompanyOption? _activeCompany;
  List<CompanyOption> _companies = const [];
  Map<String, dynamic>? _activeShift;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final auth = AuthController.instance;
      final shift = await LocalDb.instance.getActiveShift();
      final token = auth.session?.accessToken ?? '';
      final res = token.isNotEmpty
          ? await BackendApiService.instance.listMyCompanies(token)
          : const CompanyListResult(success: false);
      final activeId = auth.activeCompanyId;
      CompanyOption? matched;
      if (res.success && res.companies.isNotEmpty) {
        for (final c in res.companies) {
          if (c.id == activeId) {
            matched = c;
            break;
          }
        }
        matched ??= res.companies.first;
      }

      if (!mounted) return;
      setState(() {
        _activeShift = shift;
        _companies = res.companies;
        _activeCompany = matched;
      });
    } catch (_) {
      // Fallback to cached user['company'] map
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    final user = auth.currentUser ?? const <String, dynamic>{};
    final userCompanyMap = user['company'] is Map
        ? Map<String, dynamic>.from(user['company'] as Map)
        : const <String, dynamic>{};
    final compRaw = <String, dynamic>{
      ...userCompanyMap,
      ...?_activeCompany?.raw,
    };

    final fullName = [user['firstName'], user['lastName']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(' ')
        .trim();
    final displayName = fullName.isNotEmpty
        ? fullName
        : (user['name'] ?? user['email'] ?? 'Cashier').toString();
    final email = (user['email'] ?? '—').toString();
    final phone = (user['phone'] ?? user['mobile'] ?? '—').toString();
    final role = (user['role'] ?? 'Cashier').toString();
    final warehouse =
        (user['warehouseName'] ?? user['warehouse']?['name'] ?? 'All Warehouses')
            .toString();

    final initials = displayName
        .split(' ')
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();

    final compName = (_activeCompany?.name.isNotEmpty == true
            ? _activeCompany!.name
            : (compRaw['name'] ?? 'Active Company'))
        .toString();
    final compEmail = (_activeCompany?.email.isNotEmpty == true
            ? _activeCompany!.email
            : (compRaw['email'] ?? '—'))
        .toString();
    final compPhone =
        (compRaw['phone'] ?? compRaw['contactPhone'] ?? '—').toString();
    final compAddress =
        (compRaw['address'] ?? compRaw['city'] ?? '—').toString();
    final businessType = (_activeCompany?.businessType.isNotEmpty == true
            ? _activeCompany!.businessType
            : (compRaw['businessType'] ?? '—'))
        .toString();
    final posMode =
        auth.resolvePosMode() == 'restaurant' ? 'Restaurant' : 'Retail';
    final currency = (compRaw['currency'] ?? 'PKR').toString();
    final companyId = auth.activeCompanyId;

    final terminalMap = _activeShift?['terminal'] is Map
        ? _activeShift!['terminal'] as Map
        : null;
    final terminalName =
        (terminalMap?['name'] ?? 'No active terminal').toString();
    final openingCash = _activeShift?['openingCash'] ?? 0;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Profile & Company',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _loadData,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: _ink,
        onRefresh: _loadData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // User Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: _cardDeco(),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: _ink,
                          child: Text(
                            initials.isEmpty ? 'U' : initials,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 20,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                email,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _muted,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  _pill(role.toUpperCase(), _pBlue),
                                  _pill('$posMode POS', _pGreen),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Active Company Card
                  _sectionCard(
                    title: 'Company Details',
                    icon: Icons.business_rounded,
                    circleColor: _pYellow,
                    rows: [
                      _infoRow('Company Name', compName),
                      _infoRow('Business Type', businessType),
                      _infoRow('POS Mode', posMode),
                      _infoRow('Currency', currency),
                      _infoRow('Company Email', compEmail),
                      _infoRow('Phone', compPhone),
                      _infoRow('Address', compAddress),
                      if (companyId.isNotEmpty)
                        _infoRow('Company ID', companyId, mono: true),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // User Account & Access Card
                  _sectionCard(
                    title: 'Account & Access',
                    icon: Icons.person_outline_rounded,
                    circleColor: _pPurple,
                    rows: [
                      _infoRow('Full Name', displayName),
                      _infoRow('Email', email),
                      _infoRow('Phone', phone),
                      _infoRow('Role', role),
                      _infoRow('Warehouse', warehouse),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Shift & Terminal Card
                  _sectionCard(
                    title: 'Current Shift',
                    icon: Icons.point_of_sale_outlined,
                    circleColor: _activeShift != null ? _pGreen : _pCoral,
                    rows: [
                      _infoRow(
                        'Shift Status',
                        _activeShift != null ? 'Open' : 'Closed',
                      ),
                      _infoRow('Terminal', terminalName),
                      _infoRow('Opening Cash', '$currency $openingCash'),
                    ],
                  ),
                  if (_activeShift != null) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              await ShiftActions.promptSuspendShift(context);
                              if (mounted) await _loadData();
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _ink,
                              side: const BorderSide(color: _line),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Suspend shift'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () async {
                              await ShiftActions.promptCloseShift(context);
                              if (mounted) await _loadData();
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: _ink,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                              textStyle: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text('Close shift'),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),

                  // Accessible Companies Card (when returned from login)
                  if (_companies.isNotEmpty) ...[
                    _sectionCard(
                      title: 'Your Companies (${_companies.length})',
                      icon: Icons.apartment_rounded,
                      circleColor: _pBlue,
                      rows: [
                        for (final c in _companies)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: _ink,
                                        ),
                                      ),
                                      if (c.businessType.isNotEmpty ||
                                          c.email.isNotEmpty)
                                        Text(
                                          [
                                            if (c.businessType.isNotEmpty)
                                              c.businessType,
                                            if (c.email.isNotEmpty) c.email,
                                          ].join(' · '),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _muted,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                _pill(
                                  c.id == companyId
                                      ? 'Active'
                                      : (c.posMode == 'restaurant'
                                          ? 'Restaurant'
                                          : 'Retail'),
                                  c.id == companyId ? _pGreen : _pYellow,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                  SizedBox(
                    height: 48,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        await AuthController.instance.logout();
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(
                            builder: (_) => const SignInPage(),
                          ),
                          (_) => false,
                        );
                      },
                      icon: const Icon(Icons.logout_rounded, size: 19),
                      label: const Text('Sign Out'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _ink,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        textStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        shape: const StadiumBorder(),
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

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required Color circleColor,
    required List<Widget> rows,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: circleColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: _ink, size: 19),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i != rows.length - 1) const Divider(height: 1, color: _line),
          ],
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool mono = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: _muted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value.trim().isEmpty ? '—' : value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _ink,
                fontFamily: mono ? 'monospace' : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label, Color bg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _ink,
        ),
      ),
    );
  }

  BoxDecoration _cardDeco() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: _line),
  );
}
