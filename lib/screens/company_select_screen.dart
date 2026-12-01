import 'package:flutter/material.dart';
import '../controllers/auth_controller.dart';
import '../models/auth_models.dart';
import 'login_screen.dart';
import 'open_shif_screen.dart';
import 'pos_homepage_screen.dart';

/// Company workspace selector shown when a user belongs to multiple companies.
/// Mirrors `accounting-desktop/src/renderer/company-select.html` & `company-select.js`.
class CompanySelectPage extends StatefulWidget {
  const CompanySelectPage({super.key});

  @override
  State<CompanySelectPage> createState() => _CompanySelectPageState();
}

class _CompanySelectPageState extends State<CompanySelectPage> {
  static const Color primary = Color(0xFF4048F5);

  final AuthController _auth = AuthController.instance;
  String _selectedId = '';
  String? _localError;

  @override
  void initState() {
    super.initState();
    final pending = _auth.pendingLogin;
    if (pending != null) {
      _selectedId = pending.activeCompanyId.isNotEmpty
          ? pending.activeCompanyId
          : (pending.companies.isNotEmpty ? pending.companies.first.id : '');
    }
  }

  Future<void> _continue() async {
    if (_selectedId.isEmpty) {
      setState(() => _localError = 'Select a company');
      return;
    }
    setState(() => _localError = null);

    final result = await _auth.selectCompany(_selectedId);
    if (!mounted) return;

    if (!result.success) {
      setState(() => _localError = result.message);
      return;
    }

    if (result.outcome == LoginOutcome.openPos) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const PosHomePage(initialIndex: 1)),
      );
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const OpenShiftPage()),
      );
    }
  }

  Future<void> _signOut() async {
    await _auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SignInPage()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final companies = _auth.pendingLogin?.companies ?? const <CompanyOption>[];
        final isLoading = _auth.isLoading;
        final error = _localError ?? _auth.errorMessage;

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
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.06),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Select Company',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: Colors.black,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Choose the company workspace for this POS session.',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF6B6B70),
                            ),
                          ),
                          const SizedBox(height: 20),
                          if (error != null && error.isNotEmpty) ...[
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                error,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (companies.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Text(
                                'No companies found for this account.',
                                style: TextStyle(color: Color(0xFF6B6B70)),
                              ),
                            )
                          else
                            Flexible(
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: companies.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final c = companies[index];
                                  final selected = c.id == _selectedId;
                                  return InkWell(
                                    onTap: isLoading
                                        ? null
                                        : () =>
                                            setState(() => _selectedId = c.id),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: selected
                                            ? primary.withValues(alpha: 0.08)
                                            : const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: selected
                                              ? primary
                                              : const Color(0xFFE2E8F0),
                                          width: selected ? 1.6 : 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          CircleAvatar(
                                            radius: 20,
                                            backgroundColor:
                                                primary.withValues(alpha: 0.12),
                                            child: Text(
                                              c.name.isNotEmpty
                                                  ? c.name[0].toUpperCase()
                                                  : 'C',
                                              style: const TextStyle(
                                                color: primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  c.name,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 15,
                                                    color: Colors.black,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${c.email.isNotEmpty ? c.email : (c.businessType.isNotEmpty ? c.businessType : 'Company workspace')}${c.isPrimary ? ' · Primary' : ''}',
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    color: Color(0xFF6B6B70),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (selected)
                                            const Icon(
                                              Icons.check_circle,
                                              color: primary,
                                            ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          const SizedBox(height: 22),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: isLoading || _selectedId.isEmpty
                                  ? null
                                  : _continue,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: primary,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Continue',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Center(
                            child: TextButton(
                              onPressed: isLoading ? null : _signOut,
                              child: const Text(
                                'Sign out',
                                style: TextStyle(
                                  color: Color(0xFF6B6B70),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

