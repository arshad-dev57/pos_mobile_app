import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/controllers/shift_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/core/permissions/pos_page_permissions.dart';
import 'package:bisonstechs_pos_mobile/screens/accounts_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/login_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_admin_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_homepage_screen.dart';
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class C {
  static const accent = Color(0xFF2563EB);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const line = Color(0xFFE2E8F0);
  static const field = Color(0xFFF8FAFC);
  static const danger = Color(0xFFDC2626);
  static const green = Color(0xFF10B981);
  static const heroDark = Color(0xFF0B1B4D);
  static const heroLight = Color(0xFF1D4ED8);
}

// ---------------- Responsive helpers ----------------
/// compact  = phone            (< 600)
/// medium   = tablet portrait  (600 – 999)
/// expanded = tablet landscape / desktop, split layout (>= 1000)
enum Screen { compact, medium, expanded }

/// Scale helper: s(16) => 16 * factor
class Rx {
  final double k;
  const Rx(this.k);
  double call(double v) => v * k;
}

class OpenShiftPage extends StatefulWidget {
  const OpenShiftPage({super.key});

  @override
  State<OpenShiftPage> createState() => _OpenShiftPageState();
}

class _OpenShiftPageState extends State<OpenShiftPage> {
  final _ctrl = ShiftController();
  final _cashCtrl = TextEditingController();

  // build() me set hote hain
  late Rx s;
  late double _screenH;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    await _ctrl.boot();
    if (!mounted) return;
    if (_ctrl.hasOpenShift) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => PosHomePage.resolveEntryScreen(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _startSelling() async {
    FocusScope.of(context).unfocus();
    final ok = await _ctrl.openShift(_cashCtrl.text);
    if (!mounted || !ok) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PosHomePage.resolveEntryScreen(),
      ),
    );
  }

  Future<void> _resumeShift() async {
    final ok = await _ctrl.resumeSuspendedShift();
    if (!mounted || !ok) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => PosHomePage.resolveEntryScreen(),
      ),
    );
  }

  Future<void> _signOut() async {
    await AuthController.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SignInPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocaleController.instance,
      builder: (context, _) {
        final mq = MediaQuery.of(context);
        final w = mq.size.width;
        _screenH = mq.size.height;

        final screen = w >= 1000
            ? Screen.expanded
            : (w >= 600 ? Screen.medium : Screen.compact);

        // Phone: width ke hisaab se halka scale (small/large phones),
        // Tablet portrait: thora bara, Expanded: 1.0
        final k = screen == Screen.compact
            ? (w / 390).clamp(0.88, 1.1).toDouble()
            : (screen == Screen.medium ? 1.12 : 1.0);
        s = Rx(k);

        return MediaQuery(
          // System font size bohat bara ho to layout na tootay
          data:
              mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
          child: Scaffold(
            backgroundColor: const Color(0xFFF1F5F9),
            body: screen == Screen.expanded
                ? Row(
                    children: [
                      Expanded(flex: 5, child: _HeroPanel(s: s)),
                      Expanded(flex: 6, child: _formSide(screen)),
                    ],
                  )
                : _formSide(screen),
          ),
        );
      },
    );
  }

  // ---------- Right side / main column ----------
  Widget _formSide(Screen screen) {
    final maxW = screen == Screen.medium
        ? 560.0
        : (screen == Screen.expanded ? 480.0 : 460.0);

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: screen == Screen.compact ? 16 : 24,
            vertical: screen == Screen.compact ? 16 : 32,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxW),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tablet portrait par upar chhota brand banner
                if (screen == Screen.medium) ...[
                  _HeroBanner(s: s),
                  const SizedBox(height: 20),
                ],
                _card(screen),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(Screen screen) {
    return Container(
      padding: EdgeInsets.all(screen == Screen.compact ? s(20) : s(24)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(s(20)),
        border: Border.all(color: C.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ListenableBuilder(
        listenable: _ctrl,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _companyHeader(),
            _statusBar(),
            if (_ctrl.isLoading)
              Padding(
                padding: EdgeInsets.symmetric(vertical: s(32)),
                child: const Center(
                  child: CircularProgressIndicator(color: C.accent),
                ),
              )
            else if (_ctrl.hasSuspendedShift)
              _resumeBox()
            else
              _terminalSection(),
            _footActions(),
          ],
        ),
      ),
    );
  }

  // ---------- Company header ----------
  Widget _companyHeader() {
    return Row(
      children: [
        Container(
          width: s(52),
          height: s(52),
          decoration: BoxDecoration(
            color: C.field,
            borderRadius: BorderRadius.circular(s(12)),
            border: Border.all(color: C.line),
          ),
          child: Icon(Icons.storefront_rounded, color: C.accent, size: s(28)),
        ),
        SizedBox(width: s(14)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _ctrl.companyDisplayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: s(24),
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: C.ink,
                ),
              ),
              SizedBox(height: s(4)),
              Row(
                children: [
                  Icon(Icons.person_outline, size: s(14), color: C.accent),
                  SizedBox(width: s(6)),
                  Flexible(
                    child: Text(
                      _ctrl.userDisplayName.isNotEmpty
                          ? _ctrl.userDisplayName
                          : context.t('Cashier'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: s(13),
                        fontWeight: FontWeight.w500,
                        color: C.muted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const LanguagePicker(compact: true),
      ],
    );
  }

  // ---------- Status bar ----------
  Widget _statusBar() {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: s(14), bottom: s(20)),
      padding: EdgeInsets.symmetric(horizontal: s(12), vertical: s(8)),
      decoration: BoxDecoration(
        color: C.field,
        borderRadius: BorderRadius.circular(s(8)),
        border: Border.all(color: C.line),
      ),
      child: Row(
        children: [
          Container(
            width: s(8),
            height: s(8),
            decoration: BoxDecoration(
              color: _ctrl.catalogProductCount > 0
                  ? C.green
                  : const Color(0xFFF59E0B),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (_ctrl.catalogProductCount > 0
                          ? C.green
                          : const Color(0xFFF59E0B))
                      .withValues(alpha: 0.2),
                  spreadRadius: 3,
                ),
              ],
            ),
          ),
          SizedBox(width: s(10)),
          Expanded(
            child: Text(
              _ctrl.catalogStatusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: s(12), color: C.muted),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- Suspended shift ----------
  Widget _resumeBox() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(s(16)),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(s(12)),
        border: Border.all(color: const Color(0xFFBFDBFE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.schedule, size: s(22), color: const Color(0xFF1E40AF)),
              SizedBox(width: s(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Suspended Shift Found',
                      style: TextStyle(
                        fontSize: s(14),
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF1E3A8A),
                      ),
                    ),
                    SizedBox(height: s(2)),
                    Text(
                      'You have an ongoing suspended shift ready to resume.',
                      style: TextStyle(
                        fontSize: s(12),
                        color: const Color(0xFF3B82F6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: s(14)),
          if (_ctrl.errorMessage != null) ...[
            Container(
              width: double.infinity,
              margin: EdgeInsets.only(bottom: s(12)),
              padding: EdgeInsets.all(s(12)),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(s(10)),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Text(
                _ctrl.errorMessage!,
                style: TextStyle(fontSize: s(12.5), color: C.danger),
              ),
            ),
          ],
          _primaryButton(
            label: _ctrl.isSubmitting ? 'Resuming…' : 'Resume shift',
            onTap: _ctrl.isSubmitting ? null : _resumeShift,
          ),
        ],
      ),
    );
  }

  // ---------- Terminal + cash ----------
  Widget _terminalSection() {
    // Chhoti height (phone landscape) par list ko limit karo
    final listMax = math.max(120.0, math.min(s(220), _screenH * 0.32));
    final terminals = _ctrl.terminals;
    final hasTerminals = terminals.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select Terminal',
          style: TextStyle(
            fontSize: s(13),
            fontWeight: FontWeight.w600,
            color: const Color(0xFF334155),
          ),
        ),
        SizedBox(height: s(8)),
        if (!hasTerminals)
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(s(14)),
            decoration: BoxDecoration(
              color: C.field,
              borderRadius: BorderRadius.circular(s(12)),
              border: Border.all(color: C.line),
            ),
            child: Text(
              _ctrl.assignedTerminalId.isNotEmpty
                  ? 'Your assigned terminal is not available. Ask an admin to assign a terminal in POS → Management → Users, then sign in again.'
                  : 'No terminals yet. Ask an admin to create one in POS → Management → Terminals (warehouse is optional).',
              style: TextStyle(fontSize: s(12.5), color: C.muted, height: 1.45),
            ),
          )
        else ...[
          if (!_ctrl.isAdmin && _ctrl.isTerminalLocked)
            Padding(
              padding: EdgeInsets.only(bottom: s(8)),
              child: Text(
                _ctrl.assignedTerminalId.isNotEmpty
                    ? 'Your terminal · ${terminals.first.name} · ${terminals.first.locationName}'
                    : '${terminals.first.name} · ${terminals.first.locationName}',
                style: TextStyle(fontSize: s(12), color: C.muted),
              ),
            ),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: listMax),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: terminals.length,
              separatorBuilder: (_, _) => SizedBox(height: s(8)),
              itemBuilder: (_, i) => _terminalTile(terminals[i]),
            ),
          ),
        ],
        SizedBox(height: s(18)),
        RichText(
          text: TextSpan(
            text: 'Opening cash ',
            style: TextStyle(
              fontSize: s(13),
              fontWeight: FontWeight.w600,
              color: const Color(0xFF334155),
            ),
            children: const [
              TextSpan(text: '*', style: TextStyle(color: C.danger)),
            ],
          ),
        ),
        SizedBox(height: s(8)),
        TextField(
          controller: _cashCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.done,
          onChanged: (_) => _ctrl.clearError(),
          onSubmitted: (_) {
            if (hasTerminals && !_ctrl.isSubmitting) _startSelling();
          },
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
          ],
          style: TextStyle(fontSize: s(15), fontWeight: FontWeight.w600),
          decoration: InputDecoration(
            hintText: '0.00',
            hintStyle: TextStyle(color: C.muted, fontSize: s(15)),
            filled: true,
            fillColor: C.field,
            prefixIcon: Padding(
              padding: EdgeInsets.only(left: s(14), right: s(10)),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'PKR',
                  style: TextStyle(
                    fontSize: s(12.5),
                    fontWeight: FontWeight.w700,
                    color: C.muted,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ),
            contentPadding:
                EdgeInsets.symmetric(horizontal: s(14), vertical: s(16)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(s(12)),
              borderSide: const BorderSide(color: C.line, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(s(12)),
              borderSide: const BorderSide(color: C.accent, width: 1.5),
            ),
          ),
        ),
        if (_ctrl.errorMessage != null) ...[
          SizedBox(height: s(14)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(s(12)),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(s(10)),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Text(
              _ctrl.errorMessage!,
              style: TextStyle(fontSize: s(12.5), color: C.danger),
            ),
          ),
        ],
        SizedBox(height: s(18)),
        _primaryButton(
          label: _ctrl.isSubmitting ? 'Starting…' : 'Start selling',
          trailing: _ctrl.isSubmitting ? null : Icons.arrow_forward_rounded,
          onTap: (!hasTerminals || _ctrl.isSubmitting) ? null : _startSelling,
        ),
      ],
    );
  }

  Widget _terminalTile(TerminalItem t) {
    final active = t.id == _ctrl.selectedTerminalId;
    final locked = _ctrl.isTerminalLocked;
    return InkWell(
      borderRadius: BorderRadius.circular(s(12)),
      onTap: locked ? null : () => _ctrl.selectTerminal(t.id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: s(14), vertical: s(12)),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFEFF6FF) : C.field,
          borderRadius: BorderRadius.circular(s(12)),
          border: Border.all(color: active ? C.accent : C.line, width: 1.5),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: C.accent.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: s(14),
                      fontWeight: FontWeight.w600,
                      color: C.ink,
                    ),
                  ),
                ),
                if (active)
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: s(7), vertical: s(2)),
                    decoration: BoxDecoration(
                      color: C.accent,
                      borderRadius: BorderRadius.circular(s(6)),
                    ),
                    child: Text(
                      'SELECTED',
                      style: TextStyle(
                        fontSize: s(10),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.4,
                        color: Colors.white,
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: s(3)),
            Text(
              '${t.code.isNotEmpty ? '${t.code} · ' : ''}${t.locationName}',
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: s(12), color: C.muted),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Footer ----------
  Widget _footActions() {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: s(24)),
      padding: EdgeInsets.only(top: s(10)),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: C.line)),
      ),
      // Wrap: chhoti screen par buttons neeche wrap ho jate hain, overflow nahi
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: s(2),
        children: [
          if (AuthController.instance
              .canViewPosPage(PosPagePermissions.accounts))
            _linkButton(
              icon: Icons.account_balance_wallet_rounded,
              label: context.t('Accounts'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const AccountsModuleScreen(),
                  ),
                );
              },
            ),
          if (AuthController.instance
              .canViewPosPage(PosPagePermissions.admin))
            _linkButton(
              icon: Icons.grid_view_rounded,
              label: context.t('POS Management (Admin)'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const PosAdminScreen()),
                );
              },
            ),
          _linkButton(
            icon: Icons.logout_rounded,
            label: context.t('Sign out'),
            color: C.danger,
            onTap: _signOut,
          ),
        ],
      ),
    );
  }

  Widget _linkButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color color = C.muted,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(s(8)),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: s(8), vertical: s(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: s(15), color: color),
            SizedBox(width: s(6)),
            Text(
              label,
              style: TextStyle(
                fontSize: s(12.5),
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _primaryButton({
    required String label,
    required VoidCallback? onTap,
    IconData? trailing,
  }) {
    return SizedBox(
      width: double.infinity,
      height: math.max(48.0, s(48)), // touch target kam se kam 48
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: C.accent,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(s(12)),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: s(15), fontWeight: FontWeight.w600),
            ),
            if (trailing != null) ...[
              SizedBox(width: s(8)),
              Icon(trailing, size: s(18)),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------- Brand row (shared) ----------------
Widget _brandRow(Rx s) {
  return Row(
    children: [
      Container(
        width: s(40),
        height: s(40),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.15),
          borderRadius: BorderRadius.circular(s(10)),
        ),
        child: Icon(Icons.bolt_rounded, color: Colors.white, size: s(22)),
      ),
      SizedBox(width: s(12)),
      RichText(
        text: TextSpan(
          text: 'Bisonstechs ',
          style: TextStyle(
            fontSize: s(18),
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
          children: const [
            TextSpan(text: 'POS', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    ],
  );
}

// ---------------- Tablet portrait: top banner ----------------
class _HeroBanner extends StatelessWidget {
  final Rx s;
  const _HeroBanner({required this.s});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(s(24)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(s(20)),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [C.heroDark, C.heroLight],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _brandRow(s),
          SizedBox(height: s(22)),
          Text(
            'Ready to sell.\nStart your shift.',
            style: TextStyle(
              fontSize: s(28),
              height: 1.15,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: Colors.white,
            ),
          ),
          SizedBox(height: s(10)),
          Text(
            'Select your terminal, count your drawer cash, and begin checkout with full stock sync.',
            style: TextStyle(
              fontSize: s(14),
              height: 1.5,
              color: Colors.white.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- Left hero panel (landscape / desktop) ----------------
class _HeroPanel extends StatelessWidget {
  final Rx s;
  const _HeroPanel({required this.s});

  static const _points = [
    'Drawer opening cash tracking',
    'Offline and cloud inventory sync',
    'Fast shift and register settlement',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [C.heroDark, C.heroLight],
        ),
      ),
      child: SafeArea(
        // Height kam ho (landscape tablet) to scroll ho jaye, overflow na ho
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.all(48),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 96),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _brandRow(s),
                    const Spacer(),
                    Text(
                      'Ready to sell.\nStart your shift.',
                      style: TextStyle(
                        fontSize: s(40),
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: s(16)),
                    Text(
                      'Select your assigned terminal, count your drawer cash, and begin checkout with full stock sync.',
                      style: TextStyle(
                        fontSize: s(15),
                        height: 1.6,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                    SizedBox(height: s(28)),
                    for (final p in _points)
                      Padding(
                        padding: EdgeInsets.only(bottom: s(14)),
                        child: Row(
                          children: [
                            Container(
                              width: s(22),
                              height: s(22),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.18),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.check_rounded,
                                  size: s(14), color: Colors.white),
                            ),
                            SizedBox(width: s(12)),
                            Expanded(
                              child: Text(
                                p,
                                style: TextStyle(
                                  fontSize: s(14.5),
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Spacer(),
                    Text(
                      '© Bisonstechs. All rights reserved.',
                      style: TextStyle(
                        fontSize: s(12),
                        color: Colors.white.withOpacity(0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}