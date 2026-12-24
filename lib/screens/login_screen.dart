import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/screens/company_select_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/open_shif_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_homepage_screen.dart';
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class SignInPage extends StatefulWidget {
  const SignInPage({super.key});

  @override
  State<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<SignInPage> {
  static const Color primary = Color(0xFF4048F5);
  static const Color fieldBg = Color(0xFFF3F3F5);
  static const Color hintColor = Color(0xFF8E8E93);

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

  InputDecoration _decoration(
    String hint, {
    Widget? suffix,
    required double radius,
    required double fontSize,
    required double vPad,
  }) {
    OutlineInputBorder border([Color? c]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide: c == null
              ? BorderSide.none
              : BorderSide(color: c, width: 1.2),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: hintColor, fontSize: fontSize),
      filled: true,
      fillColor: fieldBg,
      suffixIcon: suffix,
      contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: vPad),
      border: border(),
      enabledBorder: border(),
      focusedBorder: border(primary),
    );
  }

  Widget _label(String text, double fontSize) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: Colors.black,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LocaleController.instance,
      builder: (context, _) => _buildLogin(context),
    );
  }

  Widget _buildLogin(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE6E7FB), Color(0xFFFAFAFA), Color(0xFFFAFAFA)],
            stops: [0.0, 0.35, 1.0],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final height = constraints.maxHeight;
              final isTablet = width >= 600;
              final isLargeTablet = width >= 900;

              // Tablet: form screen ke zyada hisse pe failaao
              final maxContentWidth = isLargeTablet
                  ? (width * 0.72).clamp(640.0, 760.0)
                  : isTablet
                      ? (width * 0.78).clamp(520.0, 680.0)
                      : width;

              final horizontalPad = isTablet ? 28.0 : 20.0;
              final cardPadH = isTablet ? 48.0 : 0.0;
              final cardPadV = isTablet ? 40.0 : 0.0;
              final logoSize =
                  isLargeTablet ? 120.0 : isTablet ? 104.0 : 80.0;
              final titleSize = isLargeTablet
                  ? 38.0
                  : isTablet
                      ? 34.0
                      : 28.sp.clamp(26, 32).toDouble();
              final bodySize = isLargeTablet
                  ? 16.0
                  : isTablet
                      ? 15.0
                      : 14.sp.clamp(13, 15).toDouble();
              final labelSize = isLargeTablet
                  ? 17.0
                  : isTablet
                      ? 16.0
                      : 15.sp.clamp(14, 16).toDouble();
              final fieldFont = isLargeTablet
                  ? 17.0
                  : isTablet
                      ? 16.0
                      : 15.sp.clamp(14, 16).toDouble();
              final smallSize = isLargeTablet
                  ? 15.0
                  : isTablet
                      ? 14.0
                      : 13.sp.clamp(12, 14).toDouble();
              final buttonFont = isLargeTablet
                  ? 18.0
                  : isTablet
                      ? 17.0
                      : 16.sp.clamp(15, 17).toDouble();
              final fieldRadius = isTablet ? 16.0 : 14.0;
              final fieldVPad = isLargeTablet
                  ? 22.0
                  : isTablet
                      ? 20.0
                      : 18.0;
              final buttonHeight = isLargeTablet
                  ? 60.0
                  : isTablet
                      ? 56.0
                      : 52.h.clamp(50, 56).toDouble();
              final sectionGap =
                  isLargeTablet ? 26.0 : isTablet ? 22.0 : 18.0;

              final formBody = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Container(
                        width: isTablet ? 48 : 44,
                        height: isTablet ? 48 : 44,
                        decoration: BoxDecoration(
                          color: isTablet
                              ? const Color(0xFFF5F5F7)
                              : Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: () => Navigator.maybePop(context),
                          icon: Icon(
                            Icons.chevron_left,
                            size: isTablet ? 28 : 26,
                            color: const Color(0xFF555555),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const LanguagePicker(compact: true),
                    ],
                  ),

                  SizedBox(height: sectionGap),

                  Center(
                    child: Container(
                      width: logoSize,
                      height: logoSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius:
                            BorderRadius.circular(logoSize * 0.26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.95),
                          width: 3,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: primary.withValues(alpha: 0.2),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: EdgeInsets.all(logoSize * 0.06),
                        child: Image.asset(
                          'assets/images/bisonstechs_logo.png',
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: sectionGap),

                  Center(
                    child: Text(
                      context.t('Sign in'),
                      style: TextStyle(
                        fontSize: titleSize,
                        fontWeight: FontWeight.w700,
                        color: Colors.black,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      context.t(
                        'Sign in to manage sales, inventory\nand customers with Bisonstechs POS',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: bodySize,
                        height: 1.55,
                        color: const Color(0xFF6B6B70),
                      ),
                    ),
                  ),

                  SizedBox(height: sectionGap + 6),

                  _label(context.t('Email*'), labelSize),
                  TextField(
                    key: const Key('signin-email'),
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    onChanged: (_) => _auth.clearError(),
                    style: TextStyle(fontSize: fieldFont),
                    decoration: _decoration(
                      context.t('Email'),
                      radius: fieldRadius,
                      fontSize: fieldFont,
                      vPad: fieldVPad,
                    ),
                  ),

                  SizedBox(height: sectionGap - 2),

                  _label(context.t('Password*'), labelSize),
                  TextField(
                    key: const Key('signin-password'),
                    controller: _passCtrl,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => _auth.clearError(),
                    onSubmitted: (_) {
                      if (!_auth.isLoading) _handleSignIn();
                    },
                    style: TextStyle(fontSize: fieldFont),
                    decoration: _decoration(
                      '********',
                      radius: fieldRadius,
                      fontSize: fieldFont,
                      vPad: fieldVPad,
                      suffix: IconButton(
                        onPressed: () =>
                            setState(() => _obscure = !_obscure),
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: const Color(0xFF444444),
                          size: isTablet ? 24 : 22,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 10),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: () =>
                            setState(() => _remember = !_remember),
                        child: Row(
                          children: [
                            SizedBox(
                              width: isTablet ? 26 : 24,
                              height: isTablet ? 26 : 24,
                              child: Checkbox(
                                value: _remember,
                                activeColor: primary,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                side: const BorderSide(
                                  color: Color(0xFF777777),
                                  width: 1.2,
                                ),
                                onChanged: (v) => setState(
                                  () => _remember = v ?? false,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              context.t('Remember me'),
                              style: TextStyle(
                                fontSize: smallSize,
                                color: const Color(0xFF6B6B70),
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () {},
                        child: Text(
                          'Forgot Password?',
                          style: TextStyle(
                            fontSize: smallSize,
                            fontWeight: FontWeight.w600,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: sectionGap + 6),

                  ListenableBuilder(
                    listenable: _auth,
                    builder: (context, _) {
                      final err = _auth.errorMessage;
                      final loading = _auth.isLoading;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (err != null && err.isNotEmpty) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: Text(
                                err,
                                style: TextStyle(
                                  color: const Color(0xFFB91C1C),
                                  fontSize: smallSize,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            SizedBox(height: sectionGap),
                          ],
                          SizedBox(
                            width: double.infinity,
                            height: buttonHeight,
                            child: ElevatedButton(
                              key: const Key('signin-submit'),
                              onPressed: loading ? null : _handleSignIn,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor:
                                    primary.withValues(alpha: 0.65),
                                disabledForegroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: loading
                                  ? Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          'Signing in…',
                                          style: TextStyle(
                                            fontSize: buttonFont,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Text(
                                      context.t('Sign in'),
                                      style: TextStyle(
                                        fontSize: buttonFont,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),

                  SizedBox(height: sectionGap + 4),

                  // Footer form ke saath — neeche stuck nahi
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Don't have an account? ",
                        style: TextStyle(
                          fontSize: bodySize,
                          color: const Color(0xFF555555),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {},
                        child: Text(
                          'Sign up',
                          style: TextStyle(
                            fontSize: bodySize,
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );

              final panel = isTablet
                  ? Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                        horizontal: cardPadH,
                        vertical: cardPadV,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Colors.white),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 30,
                            offset: const Offset(0, 14),
                          ),
                        ],
                      ),
                      child: formBody,
                    )
                  : formBody;

              // Poora block center me — empty gap / stuck footer nahi
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPad,
                    vertical: isTablet ? 40 : 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxContentWidth,
                      minHeight: isTablet ? 0 : height - 32,
                    ),
                    child: isTablet
                        ? panel
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [panel],
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
