import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/screens/company_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sign_out_flow.dart';
import 'package:bisonstechs_pos_mobile/screens/shift_actions.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _ink = Color(0xff393c50);
  static const _hint = Color(0xff797f95);
  static const _blue = Color(0xff146bb5);
  static const _blueSoft = Color(0xffedf6ff);

  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  Map<String, dynamic> _profile = const {};
  Map<String, dynamic>? _activeShift;

  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _country = TextEditingController();
  final _address = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _phone.dispose();
    _country.dispose();
    _address.dispose();
    super.dispose();
  }

  String get _token => AuthController.instance.session?.accessToken ?? '';

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  void _fillForm(Map<String, dynamic> profile) {
    final user = AuthController.instance.currentUser ?? const {};
    _firstName.text =
        (profile['firstName'] ?? user['firstName'] ?? '').toString();
    _lastName.text = (profile['lastName'] ?? user['lastName'] ?? '').toString();
    _email.text = (profile['email'] ?? user['email'] ?? '').toString();
    _phone.text =
        (profile['phone'] ?? profile['contactNo'] ?? user['phone'] ?? '')
            .toString();
    _country.text = (profile['country'] ?? user['country'] ?? '').toString();
    _address.text = (profile['address'] ?? user['address'] ?? '').toString();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final shift = await LocalDb.instance.getActiveShift();
      Map<String, dynamic> profile = {};
      if (_token.isNotEmpty) {
        final res = await PosApiService.instance.getProfile(_token);
        if (res.success) profile = _asMap(res.data);
      }
      if (profile.isEmpty) {
        profile = Map<String, dynamic>.from(
          AuthController.instance.currentUser ?? const {},
        );
      }
      if (!mounted) return;
      _fillForm(profile);
      setState(() {
        _profile = profile;
        _activeShift = shift;
        _editing = false;
      });
    } catch (_) {
      if (!mounted) return;
      _fillForm(AuthController.instance.currentUser ?? const {});
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    final first = _firstName.text.trim();
    final last = _lastName.text.trim();
    final email = _email.text.trim();
    if (first.isEmpty || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('First name and email are required')),
      );
      return;
    }
    if (_token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in again to update your profile')),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await PosApiService.instance.updateProfile(_token, {
      'firstName': first,
      'lastName': last,
      'email': email,
      'phone': _phone.text.trim(),
      'contactNo': _phone.text.trim(),
      'country': _country.text.trim(),
      'address': _address.text.trim(),
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message.isNotEmpty ? res.message : 'Could not save profile',
          ),
        ),
      );
      return;
    }
    final saved = _asMap(res.data);
    await AuthController.instance.applyLocalUser({
      'firstName': saved['firstName'] ?? first,
      'lastName': saved['lastName'] ?? last,
      'email': saved['email'] ?? email,
      'phone': saved['phone'] ?? _phone.text.trim(),
      'country': saved['country'] ?? _country.text.trim(),
      'address': saved['address'] ?? _address.text.trim(),
      'name': '${saved['firstName'] ?? first} ${saved['lastName'] ?? last}'
          .trim(),
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated')),
    );
    await _loadData();
  }

  String get _displayName {
    final full = [_firstName.text, _lastName.text]
        .where((e) => e.trim().isNotEmpty)
        .join(' ')
        .trim();
    if (full.isNotEmpty) return full;
    final user = AuthController.instance.currentUser ?? const {};
    return (user['name'] ?? user['email'] ?? 'User').toString();
  }

  String get _initials {
    final parts = _displayName.split(' ').where((p) => p.isNotEmpty).take(2);
    final value = parts.map((p) => p[0].toUpperCase()).join();
    return value.isEmpty ? 'U' : value;
  }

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

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: const Color(0xfff7fbff),
        labelStyle: const TextStyle(color: _hint, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: BorderSide.none,
        ),
      );

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                color: _hint,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.trim().isEmpty ? '—' : value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _blueSoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: _blue,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    final user = auth.currentUser ?? const <String, dynamic>{};
    final role = (user['role'] ?? 'Cashier').toString();
    final warehouse =
        (user['warehouseName'] ?? user['warehouse']?['name'] ?? 'All Warehouses')
            .toString();
    final company = _asMap(_profile['company']);
    final companyName = (company['name'] ??
            _profile['organizationName'] ??
            user['organizationName'] ??
            user['companyName'] ??
            'Company')
        .toString();
    final terminalMap = _activeShift?['terminal'] is Map
        ? _activeShift!['terminal'] as Map
        : null;
    final terminalName =
        (terminalMap?['name'] ?? 'No active terminal').toString();

    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        title: Text(
          context.t(_editing ? 'Edit profile' : 'Profile'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (!_editing)
            IconButton(
              tooltip: 'Refresh',
              onPressed: _loading ? null : _loadData,
              icon: const Icon(Icons.refresh_rounded, color: _blue),
            ),
          if (!_editing)
            IconButton(
              tooltip: context.t('Edit profile'),
              onPressed: _loading
                  ? null
                  : () => setState(() => _editing = true),
              icon: const Icon(Icons.edit_outlined, color: _blue),
            )
          else
            TextButton(
              onPressed: _saving
                  ? null
                  : () {
                      _fillForm(_profile);
                      setState(() => _editing = false);
                    },
              child: Text(context.t('Cancel')),
            ),
        ],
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
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: _blue))
            : RefreshIndicator(
                color: _blue,
                onRefresh: _loadData,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 28),
                  children: [
                    _panel(
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: _blue,
                              child: Text(
                                _initials,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _displayName,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _email.text.trim().isEmpty
                                        ? '—'
                                        : _email.text.trim(),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: _hint,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      _pill(role.toUpperCase()),
                                      _pill('${auth.posModeLabel} POS'),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _panel(
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t('Account details'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_editing) ...[
                              TextField(
                                controller: _firstName,
                                textCapitalization: TextCapitalization.words,
                                decoration: _dec(context.t('First name')),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _lastName,
                                textCapitalization: TextCapitalization.words,
                                decoration: _dec(context.t('Last name')),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                decoration: _dec('Email'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                decoration: _dec('Phone'),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _country,
                                textCapitalization: TextCapitalization.words,
                                decoration: _dec(context.t('Country')),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _address,
                                maxLines: 2,
                                decoration: _dec(context.t('Address')),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                height: 46,
                                child: FilledButton(
                                  onPressed: _saving ? null : _save,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: _blue,
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(9),
                                    ),
                                  ),
                                  child: _saving
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(context.t('Save changes')),
                                ),
                              ),
                              const SizedBox(height: 8),
                            ] else ...[
                              _infoRow('Full name', _displayName),
                              const Divider(height: 1),
                              _infoRow('Email', _email.text),
                              const Divider(height: 1),
                              _infoRow('Phone', _phone.text),
                              const Divider(height: 1),
                              _infoRow(context.t('Country'), _country.text),
                              const Divider(height: 1),
                              _infoRow(context.t('Address'), _address.text),
                              const Divider(height: 1),
                              _infoRow('Role', role),
                              const Divider(height: 1),
                              _infoRow('Warehouse', warehouse),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _panel(
                      InkWell(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const CompanyScreen(),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _blueSoft,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: const Icon(
                                  Icons.apartment_rounded,
                                  color: _blue,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.t('Company'),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _hint,
                                      ),
                                    ),
                                    Text(
                                      companyName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: _ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                context.t('View company'),
                                style: const TextStyle(
                                  color: _blue,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                color: _hint,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _panel(
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Current shift',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            _infoRow(
                              'Status',
                              _activeShift != null ? 'Open' : 'Closed',
                            ),
                            const Divider(height: 1),
                            _infoRow('Terminal', terminalName),
                            if (_activeShift != null) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () async {
                                        await ShiftActions.promptSuspendShift(
                                          context,
                                        );
                                        if (mounted) await _loadData();
                                      },
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: _ink,
                                        side: const BorderSide(
                                          color: Color(0xffd7e8f7),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(9),
                                        ),
                                      ),
                                      child: const Text('Suspend shift'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: FilledButton(
                                      onPressed: () async {
                                        await ShiftActions.promptCloseShift(
                                          context,
                                        );
                                        if (mounted) await _loadData();
                                      },
                                      style: FilledButton.styleFrom(
                                        backgroundColor: _ink,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(9),
                                        ),
                                      ),
                                      child: const Text('Close shift'),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: () => confirmAndSignOut(context),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('Sign Out'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xffed1539),
                          side: const BorderSide(color: Color(0xfff3c3cb)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
