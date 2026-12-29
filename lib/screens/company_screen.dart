import 'dart:convert';
import 'dart:io';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/models/auth_models.dart';
import 'package:bisonstechs_pos_mobile/services/backend_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/pos_image.dart';
import 'package:flutter/material.dart';

class CompanyScreen extends StatefulWidget {
  const CompanyScreen({super.key});

  @override
  State<CompanyScreen> createState() => _CompanyScreenState();
}

class _CompanyScreenState extends State<CompanyScreen> {
  static const _ink = Color(0xff393c50);
  static const _hint = Color(0xff797f95);
  static const _blue = Color(0xff146bb5);
  static const _blueSoft = Color(0xffedf6ff);

  bool _loading = true;
  bool _saving = false;
  bool _editing = false;
  bool _canEdit = false;
  String _logoDraft = '';
  Map<String, dynamic> _company = const {};
  List<CompanyOption> _companies = const [];

  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _website = TextEditingController();
  final _tax = TextEditingController();
  final _businessType = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _website.dispose();
    _tax.dispose();
    _businessType.dispose();
    super.dispose();
  }

  String get _token => AuthController.instance.session?.accessToken ?? '';

  Map<String, dynamic> _asMap(dynamic raw) {
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return <String, dynamic>{};
  }

  void _fillForm(Map<String, dynamic> company) {
    _name.text = (company['name'] ?? '').toString();
    _email.text = (company['email'] ?? '').toString();
    _phone.text = (company['phone'] ?? '').toString();
    _address.text = (company['address'] ?? '').toString();
    _website.text = (company['website'] ?? company['websiteLink'] ?? '')
        .toString();
    _tax.text = (company['taxRegistrationNumber'] ?? '').toString();
    _businessType.text = (company['businessType'] ?? '').toString();
    _logoDraft = (company['logo'] ?? '').toString();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      Map<String, dynamic> company = {};
      var canEdit = AuthController.instance.isManagerUser();
      if (_token.isNotEmpty) {
        final res = await PosApiService.instance.getCurrentCompany(_token);
        if (res.success) {
          company = _asMap(res.data);
          if (company['canEdit'] is bool) canEdit = company['canEdit'] == true;
        }
        final listed = await BackendApiService.instance.listMyCompanies(_token);
        if (listed.success) {
          _companies = listed.companies;
          if (_token.isNotEmpty && listed.companies.isNotEmpty) {
            await AuthController.instance.applyLocalUser({
              'companies': [for (final option in listed.companies) option.raw],
            });
          }
          if (company.isEmpty) {
            final activeId = AuthController.instance.activeCompanyId;
            for (final c in listed.companies) {
              if (c.id == activeId) {
                company = Map<String, dynamic>.from(c.raw);
                break;
              }
            }
            if (company.isEmpty && listed.companies.isNotEmpty) {
              company = Map<String, dynamic>.from(listed.companies.first.raw);
            }
          }
        }
      }
      if (company.isEmpty) {
        final user = AuthController.instance.currentUser ?? const {};
        final cachedCompanies = user['companies'];
        if (cachedCompanies is List && cachedCompanies.isNotEmpty) {
          _companies = cachedCompanies
              .whereType<Map>()
              .map(
                (raw) => CompanyOption.fromJson(Map<String, dynamic>.from(raw)),
              )
              .where((option) => option.id.isNotEmpty)
              .toList();
        }
        company = _asMap(user['company']);
        if (company.isEmpty) {
          company = {
            'name': user['organizationName'] ?? user['companyName'] ?? '',
            'email': user['email'] ?? '',
            'phone': user['phone'] ?? '',
            'address': user['address'] ?? '',
          };
        }
      }
      if (!mounted) return;
      _fillForm(company);
      // Cache the selected company profile, including its logo, in the
      // session so the normal profile view works offline.
      if (_token.isNotEmpty && company.isNotEmpty) {
        await AuthController.instance.applyLocalUser({
          'organizationName': company['name'] ?? '',
          'companyName': company['name'] ?? '',
          'company': company,
        });
      }
      setState(() {
        _company = company;
        _canEdit = canEdit;
        _editing = false;
      });
    } catch (_) {
      if (!mounted) return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refreshFromCloud() async {
    if (_loading) return;
    await _loadData();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Company profile refreshed successfully')),
    );
  }

  Future<void> _pickLogo() async {
    final path = await PosImageHelper.pickImageWithSheet(
      context,
      hasExisting: _logoDraft.isNotEmpty,
    );
    if (path == null || !mounted) return;
    if (path.isEmpty) {
      setState(() => _logoDraft = '');
      return;
    }
    try {
      final bytes = await File(path).readAsBytes();
      final b64 = base64Encode(bytes);
      final lower = path.toLowerCase();
      final mime = lower.endsWith('.png')
          ? 'image/png'
          : (lower.endsWith('.webp') ? 'image/webp' : 'image/jpeg');
      if (!mounted) return;
      setState(() => _logoDraft = 'data:$mime;base64,$b64');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read selected image')),
      );
    }
  }

  Widget _buildLogo(String logo, String initials) {
    final v = logo.trim();
    if (v.startsWith('data:image/') && v.contains(',')) {
      try {
        final bytes = base64Decode(v.split(',').last);
        return Image.memory(
          bytes,
          width: 64,
          height: 64,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _logoFallback(initials),
        );
      } catch (_) {
        return _logoFallback(initials);
      }
    }
    if (v.startsWith('http://') || v.startsWith('https://')) {
      return Image.network(
        v,
        width: 64,
        height: 64,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _logoFallback(initials),
      );
    }
    return _logoFallback(initials);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Company name is required')));
      return;
    }
    if (_token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in again to update company details'),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final res = await PosApiService.instance.updateCurrentCompany(_token, {
      'name': name,
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'address': _address.text.trim(),
      'website': _website.text.trim(),
      'taxRegistrationNumber': _tax.text.trim(),
      'businessType': _businessType.text.trim(),
      'logo': _logoDraft,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message.isNotEmpty ? res.message : 'Could not save company',
          ),
        ),
      );
      return;
    }
    final saved = _asMap(res.data);
    final user = AuthController.instance.currentUser ?? const {};
    final existingCompany = _asMap(user['company']);
    await AuthController.instance.applyLocalUser({
      'organizationName': saved['name'] ?? name,
      'companyName': saved['name'] ?? name,
      'company': {...existingCompany, ...saved, 'name': saved['name'] ?? name},
    });
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Company details updated')));
    await _loadData();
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
    final posMode = (_company['posMode'] ?? auth.posModeLabel).toString();
    final plan = (_company['subscriptionPlan'] ?? '—').toString();
    final status = (_company['subscriptionStatus'] ?? '—').toString();
    final companyId = (_company['id'] ?? auth.activeCompanyId).toString();
    final logo = _editing ? _logoDraft : (_company['logo'] ?? '').toString();
    final initials = _name.text.trim().isEmpty
        ? 'C'
        : _name.text.trim()[0].toUpperCase();

    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        title: Text(
          context.t(_editing ? 'Edit company' : 'Company'),
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        actions: [
          if (!_editing)
            IconButton(
              tooltip: 'Refresh',
              onPressed: _loading ? null : _refreshFromCloud,
              icon: const Icon(Icons.refresh_rounded, color: _blue),
            ),
          if (_canEdit && !_editing)
            IconButton(
              tooltip: context.t('Edit company'),
              onPressed: _loading
                  ? null
                  : () => setState(() => _editing = true),
              icon: const Icon(Icons.edit_outlined, color: _blue),
            )
          else if (_editing)
            TextButton(
              onPressed: _saving
                  ? null
                  : () {
                      _fillForm(_company);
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
                            GestureDetector(
                              onTap: _editing ? _pickLogo : null,
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: _buildLogo(logo, initials),
                                  ),
                                  if (_editing)
                                    Positioned(
                                      right: 0,
                                      bottom: 0,
                                      child: Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: _blue,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          border: Border.all(
                                            color: Colors.white,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.camera_alt_rounded,
                                          size: 13,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _name.text.trim().isEmpty
                                        ? 'Company'
                                        : _name.text.trim(),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    _email.text.trim().isEmpty
                                        ? 'No company email'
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
                                      _pill(posMode.toUpperCase()),
                                      if (_businessType.text.trim().isNotEmpty)
                                        _pill(_businessType.text.trim()),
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
                              context.t('Company details'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (_editing) ...[
                              TextField(
                                controller: _name,
                                textCapitalization: TextCapitalization.words,
                                decoration: _dec('Company name'),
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
                                controller: _website,
                                keyboardType: TextInputType.url,
                                decoration: _dec(context.t('Website')),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _businessType,
                                decoration: _dec(context.t('Business type')),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _tax,
                                decoration: _dec(context.t('Tax number')),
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
                              _infoRow('Company name', _name.text),
                              const Divider(height: 1),
                              _infoRow('Email', _email.text),
                              const Divider(height: 1),
                              _infoRow('Phone', _phone.text),
                              const Divider(height: 1),
                              _infoRow(context.t('Website'), _website.text),
                              const Divider(height: 1),
                              _infoRow(
                                context.t('Business type'),
                                _businessType.text,
                              ),
                              const Divider(height: 1),
                              _infoRow(context.t('Tax number'), _tax.text),
                              const Divider(height: 1),
                              _infoRow(context.t('Address'), _address.text),
                              const Divider(height: 1),
                              _infoRow('POS mode', posMode),
                            ],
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
                            const Text(
                              'Subscription',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _ink,
                              ),
                            ),
                            _infoRow('Plan', plan),
                            const Divider(height: 1),
                            _infoRow('Status', status),
                            if (companyId.isNotEmpty) ...[
                              const Divider(height: 1),
                              _infoRow('Company ID', companyId),
                            ],
                          ],
                        ),
                      ),
                    ),
                    if (_companies.length > 1) ...[
                      const SizedBox(height: 12),
                      _panel(
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Your companies (${_companies.length})',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: _ink,
                                ),
                              ),
                              for (int i = 0; i < _companies.length; i++) ...[
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              _companies[i].name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                color: _ink,
                                              ),
                                            ),
                                            if (_companies[i].email.isNotEmpty)
                                              Text(
                                                _companies[i].email,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: _hint,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      _pill(
                                        _companies[i].id == auth.activeCompanyId
                                            ? 'Active'
                                            : _companies[i].posMode,
                                      ),
                                    ],
                                  ),
                                ),
                                if (i != _companies.length - 1)
                                  const Divider(height: 1),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _logoFallback(String initials) {
    return Container(
      width: 64,
      height: 64,
      alignment: Alignment.center,
      color: _blueSoft,
      child: Text(
        initials,
        style: const TextStyle(
          color: _blue,
          fontWeight: FontWeight.w800,
          fontSize: 22,
        ),
      ),
    );
  }
}
