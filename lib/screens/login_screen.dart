import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/screens/company_select_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/open_shif_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_homepage_screen.dart';
import 'package:bisonstechs_pos_mobile/widgets/brand_art.dart';
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:flutter/material.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  static const _bg = Color(0xFFF1F5F9);
  static const _accent = Color(0xFF2563EB);
  static const _ink = Color(0xFF0F172A);
  static const _muted = Color(0xFF64748B);
  static const _line = Color(0xFFE2E8F0);
  static const _field = Color(0xFFF8FAFC);
  static const _danger = Color(0xFFDC2626);
  static const _dangerBg = Color(0xFFFEF2F2);
  static const _dangerBorder = Color(0xFFFECACA);

  final _auth = AuthController.instance;
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _remember = false;

  @override
  void initState() {
    super.initState();
    _initRemembered();
  }

  Future<void> _initRemembered() async {
    await _auth.loadRememberedEmail();
    if (!mounted) return;
    if (_auth.rememberedEmail.isNotEmpty && _emailCtrl.text.isEmpty) {
      _emailCtrl.text = _auth.rememberedEmail;
      setState(() => _remember = true);
    }
  }

  Future<void> _handleSignIn() async {
    FocusScope.of(context).unfocus();
    final result = await _auth.login(
      email: _emailCtrl.text,
      password: _passCtrl.text,
      rememberMe: _remember,
    );
    if (!mounted || !result.success) return;

    switch (result.outcome) {
      case LoginOutcome.needsCompany:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const CompanySelectPage()),
        );
        break;
      case LoginOutcome.openPos:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => PosHomePage.resolveEntryScreen()),
        );
        break;
      case LoginOutcome.openShift:
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const OpenShiftPage()),
        );
        break;
      case LoginOutcome.failed:
        break;
    }
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(
    String hint,
    IconData icon, {
    Widget? suffix,
  }) {
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
    return InputDecoration(
      hintText: context.t(hint),
      hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14.5),
      prefixIcon: Icon(icon, color: _muted, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: _field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: border(_line, 1),
      focusedBorder: border(_accent, 1.6),
    );
  }

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      context.t(text),
      style: const TextStyle(
        color: _ink,
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _formCard(bool compact) => Container(
    padding: EdgeInsets.all(compact ? 20 : 28),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _line),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0A0F172A),
          blurRadius: 20,
          offset: Offset(0, 6),
        ),
      ],
    ),
    child: AutofillGroup(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Welcome back'),
            style: TextStyle(
              color: _ink,
              fontWeight: FontWeight.w700,
              fontSize: compact ? 21 : 24,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            context.t('Sign in to continue to POS'),
            style: const TextStyle(
              color: _muted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 22),
          _fieldLabel('Email address'),
          TextField(
            key: const Key('signin-email'),
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.username, AutofillHints.email],
            autocorrect: false,
            style: const TextStyle(color: _ink, fontSize: 14.5),
            onChanged: (_) => _auth.clearError(),
            decoration: _fieldDecoration(
              'Email address',
              Icons.mail_outline_rounded,
            ),
          ),
          const SizedBox(height: 16),
          _fieldLabel('Password'),
          TextField(
            key: const Key('signin-password'),
            controller: _passCtrl,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const [AutofillHints.password],
            textInputAction: TextInputAction.done,
            style: const TextStyle(color: _ink, fontSize: 14.5),
            onSubmitted: (_) {
              if (!_auth.isLoading) _handleSignIn();
            },
            onChanged: (_) => _auth.clearError(),
            decoration: _fieldDecoration(
              'Password',
              Icons.lock_outline_rounded,
              suffix: IconButton(
                tooltip: context.t(
                  _obscure ? 'Show password' : 'Hide password',
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: _muted,
                  size: 20,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => setState(() => _remember = !_remember),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Checkbox(
                      value: _remember,
                      activeColor: _accent,
                      side: const BorderSide(color: Color(0xFFCBD5E1), width: 1.4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      visualDensity: VisualDensity.compact,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                    ),
                    Flexible(
                      child: Text(
                        context.t('Remember me'),
                        style: const TextStyle(
                          color: _muted,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ListenableBuilder(
            listenable: _auth,
            builder: (context, _) {
              final error = _auth.errorMessage;
              final loading = _auth.isLoading;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (error != null && error.isNotEmpty)
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: _dangerBg,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: _dangerBorder),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              color: _danger,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                error,
                                style: const TextStyle(
                                  color: _danger,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  FilledButton(
                    key: const Key('signin-submit'),
                    onPressed: loading ? null : _handleSignIn,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      disabledBackgroundColor: _accent.withValues(alpha: 0.7),
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: loading
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.3,
                            ),
                          )
                        : Text(
                            context.t('Sign in'),
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    ),
  );

  Widget _mobileBrandHeader(bool compact) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    children: [
      BisonMark(compact ? 42 : 48),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          'Bisonstechs POS',
          textDirection: TextDirection.ltr,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: _ink,
            fontSize: compact ? 20 : 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
      ),
    ],
  );

  Widget _topBar(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        if (Navigator.canPop(context))
          const BackButton(color: _ink),
        const Spacer(),
        const LanguagePicker(
          compact: true,
          foreground: _ink,
          background: Colors.white,
        ),
      ],
    ),
  );

  Widget _formPane(BuildContext context, {required bool showBrandHeader}) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, bounds) {
          final compact = bounds.maxWidth < 380;
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.symmetric(horizontal: compact ? 16 : 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: bounds.maxHeight),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _topBar(context),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showBrandHeader) ...[
                            _mobileBrandHeader(compact),
                            SizedBox(height: compact ? 20 : 24),
                          ],
                          _formCard(compact),
                        ],
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 20, bottom: 14),
                    child: Text(
                      '© Bisonstechs. All rights reserved.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LocaleController.instance,
    builder: (context, _) {
      final mq = MediaQuery.of(context);
      final isExpanded = mq.size.width >= 960;
      return MediaQuery(
        data: mq.copyWith(textScaler: mq.textScaler.clamp(maxScaleFactor: 1.2)),
        child: Scaffold(
          backgroundColor: _bg,
          body: isExpanded
              ? Row(
                  children: [
                    const Expanded(flex: 5, child: _LoginHeroPanel()),
                    Expanded(
                      flex: 6,
                      child: _formPane(context, showBrandHeader: false),
                    ),
                  ],
                )
              : _formPane(context, showBrandHeader: true),
        ),
      );
    },
  );
}

class _LoginHeroPanel extends StatelessWidget {
  const _LoginHeroPanel();

  static const _points = [
    'Fast billing and receipt printing',
    'Offline-ready with cloud inventory sync',
    'Shift and cash drawer tracking',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B1B4D), Color(0xFF1D4ED8)],
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) => SingleChildScrollView(
            padding: const EdgeInsets.all(48),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight - 96),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const BisonMark(44),
                        const SizedBox(width: 12),
                        const Text(
                          'Bisonstechs POS',
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    const Text(
                      'Simple, reliable\npoint of sale.',
                      style: TextStyle(
                        fontSize: 38,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -1,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Sign in to your terminal to manage sales, inventory, and daily shifts in one place.',
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    const SizedBox(height: 28),
                    for (final p in _points)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.check_rounded,
                                size: 14,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                p,
                                style: const TextStyle(
                                  fontSize: 14.5,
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
                        fontSize: 12,
                        color: Colors.white.withValues(alpha: 0.6),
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
