import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop POS Settings + Flutter POS shell ─────
class SetColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF047857);
  static const greenBg = Color(0xFFECFDF5);
  static const blue = Color(0xFF1D4ED8);
  static const blueBg = Color(0xFFEFF6FF);
  static const orange = Color(0xFFC2410C);
  static const orangeBg = Color(0xFFFFF7ED);
  static const teal = Color(0xFF0F766E);
  static const amber = Color(0xFFB45309);
  static const red = Color(0xFFDC2626);
  static const redBg = Color(0xFFFEE2E2);
}

class _SettingsSectionMeta {
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  const _SettingsSectionMeta(this.key, this.title, this.subtitle, this.icon);
}

const _sections = [
  _SettingsSectionMeta(
    'printing',
    'Printing & slips',
    'Receipt · Token · Template',
    Icons.print_rounded,
  ),
  _SettingsSectionMeta(
    'numbers',
    'Invoice numbers',
    'Receipt serial sequence',
    Icons.tag_rounded,
  ),
  _SettingsSectionMeta(
    'sync',
    'Cloud sync',
    'Push / Get offline data',
    Icons.cloud_sync_rounded,
  ),
  _SettingsSectionMeta(
    'backup',
    'Backup',
    'Local file · Google Drive',
    Icons.backup_rounded,
  ),
];

// ── Settings Screen ──────────────────────────────────────────────────
class SettingsScreen extends StatefulWidget {
  final bool embedded;
  const SettingsScreen({super.key, this.embedded = true});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _section = 'printing';

  // Printing & slips
  bool _autoPrintThermal = true;
  bool _askCashReceived = true;
  String _receiptSyncStatus = 'Synced from web admin';

  // Restaurant token flow
  bool _tokenEnabled = false;
  bool _tokenPrintCustomer = true;
  bool _tokenPrintKitchen = true;
  final _tokenPrefixCtrl = TextEditingController(text: 'T');
  final _tokenNextCtrl = TextEditingController(text: '1');
  final _tokenPadCtrl = TextEditingController(text: '3');
  String _tokenResetMode = 'daily';
  final _tokenResetHourCtrl = TextEditingController(text: '0');
  String _tokenPaperWidth = '80';
  final _tokenHeaderCustCtrl = TextEditingController(text: 'CUSTOMER TOKEN');
  final _tokenHeaderKitchenCtrl =
      TextEditingController(text: 'KITCHEN TOKEN / KOT');
  final _tokenCopyLabelCtrl = TextEditingController(text: 'TOKEN COPY');
  final _tokenMsgCtrl =
      TextEditingController(text: 'Please wait for your order');
  final _tokenHintCtrl =
      TextEditingController(text: 'Show this token when collecting');
  final _tokenFooterCtrl = TextEditingController(text: 'Thank you!');
  final _tokenPoweredCtrl =
      TextEditingController(text: 'Powered by BisonTechs POS');
  bool _tokenShowLogo = true;
  bool _tokenShowAddress = true;
  bool _tokenShowPhone = true;
  bool _tokenShowDatetime = true;
  bool _tokenShowTable = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final s = await PosDataService.instance.getReceiptSettings();
    if (!mounted || s == null) return;
    setState(() {
      _autoPrintThermal = s['autoPrintThermal'] == true;
      _askCashReceived = s['askCashReceived'] != false;
      _tokenEnabled = s['tokenEnabled'] == true;
      if (s['tokenPrefix'] != null) {
        _tokenPrefixCtrl.text = s['tokenPrefix'].toString();
      }
      if (s['receiptFooter'] != null) {
        _tokenFooterCtrl.text = s['receiptFooter'].toString();
      }
      _receiptSyncStatus = 'Synced from server';
    });
  }
  bool _tokenShowTicket = true;
  bool _tokenShowItemsCust = false;
  bool _tokenShowCashier = false;
  bool _showTokenPreview = false;

  // Invoice serial
  final _invPrefixCtrl = TextEditingController(text: 'INV');
  final _invNextCtrl = TextEditingController(text: '1');
  final _invPadCtrl = TextEditingController(text: '6');

  // Cloud sync
  final String _connectionStatus = 'Online';
  int _pendingSync = 0;
  int _failedSync = 0;
  String _lastPush = 'Today, 11:30 AM';
  String _lastGet = 'Today, 10:15 AM';
  final List<String> _syncLogs = [
    'Synced 42 products from ERP cloud.',
    'Pushed 6 completed sales to cloud.',
  ];

  // Backup
  bool _scheduledBackup = false;
  final _backupTime1Ctrl = TextEditingController(text: '09:00');
  final _backupTime2Ctrl = TextEditingController(text: '14:00');
  final _backupTime3Ctrl = TextEditingController(text: '21:00');
  final _oauthIdCtrl = TextEditingController();
  final _oauthSecretCtrl = TextEditingController();
  String _selectedDriveBackup = '';
  final List<String> _driveBackups = [
    'bison_pos_backup_2026_11_29.zip',
    'bison_pos_backup_2026_11_28.zip',
  ];

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void dispose() {
    for (final c in [
      _tokenPrefixCtrl,
      _tokenNextCtrl,
      _tokenPadCtrl,
      _tokenResetHourCtrl,
      _tokenHeaderCustCtrl,
      _tokenHeaderKitchenCtrl,
      _tokenCopyLabelCtrl,
      _tokenMsgCtrl,
      _tokenHintCtrl,
      _tokenFooterCtrl,
      _tokenPoweredCtrl,
      _invPrefixCtrl,
      _invNextCtrl,
      _invPadCtrl,
      _backupTime1Ctrl,
      _backupTime2Ctrl,
      _backupTime3Ctrl,
      _oauthIdCtrl,
      _oauthSecretCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _nextTokenPreview {
    final prefix = _tokenPrefixCtrl.text.trim().isEmpty
        ? 'T'
        : _tokenPrefixCtrl.text.trim();
    final numVal = int.tryParse(_tokenNextCtrl.text.trim()) ?? 1;
    final pad = (int.tryParse(_tokenPadCtrl.text.trim()) ?? 3).clamp(1, 8);
    return '$prefix${numVal.toString().padLeft(pad, '0')}';
  }

  String get _nextInvoicePreview {
    final prefix = _invPrefixCtrl.text.trim().isEmpty
        ? 'INV'
        : _invPrefixCtrl.text.trim();
    final numVal = int.tryParse(_invNextCtrl.text.trim()) ?? 1;
    final pad = (int.tryParse(_invPadCtrl.text.trim()) ?? 6).clamp(1, 12);
    return '$prefix${numVal.toString().padLeft(pad, '0')}';
  }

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

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        Expanded(child: _wide ? _wideBody() : _mobileBody()),
      ],
    );

    if (widget.embedded) {
      return ColoredBox(color: SetColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: SetColors.bg,
      appBar: AppBar(
        backgroundColor: SetColors.brand,
        foregroundColor: Colors.white,
        title: const Text('POS Settings'),
      ),
      body: body,
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'POS Settings',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: SetColors.brand,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Choose a section — each setting card has its own Save button.',
            style: TextStyle(fontSize: 13, color: SetColors.muted),
          ),
        ],
      ),
    );
  }

  // ── Wide / Tablet Layout: Left nav + Right main content ────────────
  Widget _wideBody() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 240,
          margin: const EdgeInsets.all(14),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: SetColors.line),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(10, 6, 10, 8),
                child: Text(
                  'SECTIONS',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: SetColors.muted,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              for (final s in _sections) _navTile(s),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(0, 14, 14, 24),
            child: _sectionContent(),
          ),
        ),
      ],
    );
  }

  Widget _navTile(_SettingsSectionMeta s) {
    final active = _section == s.key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _section = s.key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: active
                ? SetColors.brand.withValues(alpha: 0.08)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active
                  ? SetColors.brand.withValues(alpha: 0.25)
                  : Colors.transparent,
            ),
          ),
          child: Row(
            children: [
              Icon(s.icon,
                  size: 19,
                  color: active ? SetColors.brand : SetColors.muted),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: active ? SetColors.brand : SetColors.ink,
                      ),
                    ),
                    Text(
                      s.subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: SetColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Mobile Layout: Horizontal section chips + content ──────────────
  Widget _mobileBody() {
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _sections.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = _sections[i];
                final active = _section == s.key;
                return ChoiceChip(
                  avatar: Icon(s.icon,
                      size: 16,
                      color: active ? Colors.white : SetColors.muted),
                  label: Text(s.title),
                  selected: active,
                  selectedColor: SetColors.brand,
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : SetColors.ink,
                  ),
                  onSelected: (_) => setState(() => _section = s.key),
                );
              },
            ),
          ),
        ),
        const Divider(height: 1, color: SetColors.line),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: _sectionContent(),
          ),
        ),
      ],
    );
  }

  Widget _sectionContent() {
    return switch (_section) {
      'printing' => _printingSection(),
      'numbers' => _numbersSection(),
      'sync' => _syncSection(),
      'backup' => _backupSection(),
      _ => _printingSection(),
    };
  }

  // ══════════════════════════════════════════════════════════════════
  //  1. PRINTING & SLIPS
  // ══════════════════════════════════════════════════════════════════
  Widget _printingSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Printing & slips',
          'Customer receipt = full bill. Token = queue number slip (restaurant only).',
        ),
        // Card 1: Customer receipt print
        _settingsCard(
          title: '1. Customer receipt print',
          tag: 'This device',
          tagColor: SetColors.green,
          tagBg: SetColors.greenBg,
          subtitle: 'Full bill / invoice printed after checkout.',
          children: [
            _switchTile(
              'Auto-print receipt on sale',
              'Full customer receipt prints automatically after checkout.',
              _autoPrintThermal,
              (v) => setState(() => _autoPrintThermal = v),
            ),
            const SizedBox(height: 12),
            _btn('Save receipt print', SetColors.brand,
                () => _toast('Receipt print setting saved')),
          ],
        ),
        // Card 2: Receipt template
        _settingsCard(
          title: '2. Receipt template',
          tag: 'From web admin',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Logo, store name, header/footer come from POS Admin → Receipt. Sync here; local options save separately.',
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _btn('↻ Sync receipt from web', SetColors.brand, () {
                  setState(() => _receiptSyncStatus =
                      'Synced just now from web admin');
                  _toast('Receipt template synced');
                }),
                Text(_receiptSyncStatus,
                    style: const TextStyle(
                        fontSize: 12, color: SetColors.muted)),
              ],
            ),
            const SizedBox(height: 12),
            _switchTile(
              'Ask cashier for cash received',
              'Local only — cashier enters cash amount and change is calculated.',
              _askCashReceived,
              (v) => setState(() => _askCashReceived = v),
            ),
            const SizedBox(height: 12),
            _btn('Save local option', SetColors.brand,
                () => _toast('Local receipt option saved')),
          ],
        ),
        // Card 3: Restaurant token flow
        _settingsCard(
          title: '3. Restaurant token flow',
          tag: 'Restaurant',
          tagColor: SetColors.orange,
          tagBg: SetColors.orangeBg,
          badgeText: _tokenEnabled ? 'ON' : 'OFF',
          badgeOn: _tokenEnabled,
          subtitle:
              'Queue number slips (separate from receipt). Enable → print options → Save token settings.',
          children: [
            _switchTile(
              'Enable token flow',
              'OFF = receipt only.',
              _tokenEnabled,
              (v) => setState(() => _tokenEnabled = v),
            ),
            if (_tokenEnabled) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: _wide ? 280 : double.infinity,
                    child: _switchTile(
                      'Print customer token',
                      '',
                      _tokenPrintCustomer,
                      (v) => setState(() => _tokenPrintCustomer = v),
                    ),
                  ),
                  SizedBox(
                    width: _wide ? 280 : double.infinity,
                    child: _switchTile(
                      'Print kitchen token / KOT',
                      '',
                      _tokenPrintKitchen,
                      (v) => setState(() => _tokenPrintKitchen = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _grid([
                _input('Token prefix', _tokenPrefixCtrl,
                    onChanged: (_) => setState(() {})),
                _input('Next token #', _tokenNextCtrl,
                    keyboard: TextInputType.number,
                    onChanged: (_) => setState(() {})),
                _input('Digits', _tokenPadCtrl,
                    keyboard: TextInputType.number,
                    onChanged: (_) => setState(() {})),
                _dropdownField(
                  'Reset tokens',
                  _tokenResetMode,
                  const {
                    'daily': 'Every day (24h)',
                    'never': 'Never (keep running)',
                    'shift': 'On new day after reset hour',
                  },
                  (v) => setState(() => _tokenResetMode = v ?? 'daily'),
                ),
                _input('Daily reset hour', _tokenResetHourCtrl,
                    keyboard: TextInputType.number),
                _previewBox('Next token will be', _nextTokenPreview),
              ]),
              const SizedBox(height: 14),
              const Text(
                'Token design / theme',
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: SetColors.ink),
              ),
              const SizedBox(height: 4),
              const Text(
                'Same printer as sales receipt. Logo/address come from receipt template.',
                style: TextStyle(fontSize: 12, color: SetColors.muted),
              ),
              const SizedBox(height: 10),
              _grid([
                _dropdownField(
                  'Paper width',
                  _tokenPaperWidth,
                  const {'80': '80 mm', '58': '58 mm'},
                  (v) => setState(() => _tokenPaperWidth = v ?? '80'),
                ),
                _input('Customer header', _tokenHeaderCustCtrl),
                _input('Kitchen header', _tokenHeaderKitchenCtrl),
                _input('Copy label', _tokenCopyLabelCtrl),
              ]),
              _input('Customer message', _tokenMsgCtrl),
              _input('Customer hint', _tokenHintCtrl),
              _input('Footer text', _tokenFooterCtrl),
              _input('Powered by', _tokenPoweredCtrl),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _miniToggle('Show logo', _tokenShowLogo,
                      (v) => setState(() => _tokenShowLogo = v)),
                  _miniToggle('Show address', _tokenShowAddress,
                      (v) => setState(() => _tokenShowAddress = v)),
                  _miniToggle('Show phone', _tokenShowPhone,
                      (v) => setState(() => _tokenShowPhone = v)),
                  _miniToggle('Show date / time', _tokenShowDatetime,
                      (v) => setState(() => _tokenShowDatetime = v)),
                  _miniToggle('Show table', _tokenShowTable,
                      (v) => setState(() => _tokenShowTable = v)),
                  _miniToggle('Show ticket #', _tokenShowTicket,
                      (v) => setState(() => _tokenShowTicket = v)),
                  _miniToggle('Show items on token', _tokenShowItemsCust,
                      (v) => setState(() => _tokenShowItemsCust = v)),
                  _miniToggle('Show cashier', _tokenShowCashier,
                      (v) => setState(() => _tokenShowCashier = v)),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _btn('Save token settings', SetColors.brand,
                      () => _toast('Token settings saved')),
                  _btn(
                    _showTokenPreview
                        ? 'Hide preview'
                        : 'Preview customer token',
                    const Color(0xFF334155),
                    () => setState(
                        () => _showTokenPreview = !_showTokenPreview),
                  ),
                  _btn('Reset counter now', SetColors.teal, () {
                    setState(() => _tokenNextCtrl.text = '1');
                    _toast('Token counter reset to 1');
                  }),
                ],
              ),
              if (_showTokenPreview) ...[
                const SizedBox(height: 12),
                _tokenPreviewBox(),
              ],
            ],
          ],
        ),
      ],
    );
  }

  Widget _tokenPreviewBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SetColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SetColors.line),
      ),
      child: Center(
        child: Container(
          width: 240,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: SetColors.line),
          ),
          child: Column(
            children: [
              Text(_tokenHeaderCustCtrl.text.trim(),
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w800)),
              const Divider(height: 16),
              Text(
                _nextTokenPreview,
                style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: SetColors.ink),
              ),
              const SizedBox(height: 6),
              Text(_tokenMsgCtrl.text.trim(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11)),
              Text(_tokenHintCtrl.text.trim(),
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 10, color: SetColors.muted)),
              const Divider(height: 16),
              Text(_tokenFooterCtrl.text.trim(),
                  style: const TextStyle(fontSize: 10)),
              Text(_tokenPoweredCtrl.text.trim(),
                  style: const TextStyle(
                      fontSize: 9.5, color: SetColors.muted)),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  2. INVOICE NUMBERS
  // ══════════════════════════════════════════════════════════════════
  Widget _numbersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Invoice numbers',
          'Receipt number assigned after each sale (e.g. INV000001).',
        ),
        _settingsCard(
          title: 'Invoice / receipt serial',
          tag: 'This device',
          tagColor: SetColors.green,
          tagBg: SetColors.greenBg,
          subtitle:
              'Set prefix and next number here. Every new sale uses the next number.',
          children: [
            _grid([
              _input('Prefix', _invPrefixCtrl,
                  onChanged: (_) => setState(() {})),
              _input('Next number', _invNextCtrl,
                  keyboard: TextInputType.number,
                  onChanged: (_) => setState(() {})),
              _input('Digits (padding)', _invPadCtrl,
                  keyboard: TextInputType.number,
                  onChanged: (_) => setState(() {})),
              _previewBox('Next receipt will be', _nextInvoicePreview),
            ]),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _btn('Save serial settings', SetColors.brand,
                    () => _toast('Invoice serial settings saved')),
                _btn('Fix empty / temp invoices', SetColors.teal,
                    () => _toast('Temp invoices renumbered')),
              ],
            ),
          ],
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  3. CLOUD SYNC
  // ══════════════════════════════════════════════════════════════════
  Widget _syncSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Cloud sync',
          'Offline first — Push uploads pending records, Get downloads latest catalog.',
        ),
        _settingsCard(
          title: 'Cloud Synchronization',
          tag: 'ERP cloud',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Push = upload local pending records. Get = download latest products & ERP data.',
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _kpiBox('Connection', _connectionStatus, SetColors.green),
                _kpiBox('Pending', '$_pendingSync', SetColors.ink),
                _kpiBox('Failed', '$_failedSync',
                    _failedSync > 0 ? SetColors.red : SetColors.ink),
                _kpiBox('Last push', _lastPush, SetColors.ink),
                _kpiBox('Last get', _lastGet, SetColors.ink),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _btn('↑ Push to Cloud', SetColors.teal, () {
                  setState(() {
                    _pendingSync = 0;
                    _lastPush = 'Just now';
                    _syncLogs.insert(
                        0, 'Pushed pending local records to ERP cloud.');
                  });
                  _toast('Pushed local records to cloud');
                }),
                _btn('↓ Get from Cloud', SetColors.brand, () {
                  setState(() {
                    _lastGet = 'Just now';
                    _syncLogs.insert(
                        0, 'Downloaded latest catalog from ERP cloud.');
                  });
                  _toast('Catalog synced from cloud');
                }),
                _btn('↻ Retry failed', SetColors.amber, () {
                  setState(() {
                    _failedSync = 0;
                    _syncLogs.insert(0, 'Retried failed sync items.');
                  });
                  _toast('Failed sync items retried');
                }),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 160),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: SetColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SetColors.line),
              ),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _syncLogs.length,
                itemBuilder: (_, i) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Text(
                    '• ${_syncLogs[i]}',
                    style: const TextStyle(
                        fontSize: 12, color: SetColors.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  4. BACKUP
  // ══════════════════════════════════════════════════════════════════
  Widget _backupSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Backup',
          'Complete POS backup is local-only — cloud server data is not altered.',
        ),
        // Card 1: Local file backup
        _settingsCard(
          title: '1. Local file backup',
          tag: 'Download / Restore',
          tagColor: SetColors.green,
          tagBg: SetColors.greenBg,
          subtitle:
              'Complete company backup (.zip) — save to storage/USB and restore anytime.',
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: SetColors.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: SetColors.line),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Includes all connected POS data:',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w700)),
                  SizedBox(height: 6),
                  Text(
                    '• Products · stock · categories · subcategories\n'
                    '• Customers · suppliers · customer ledger / loyalty\n'
                    '• Sales · returns · held sales · shifts\n'
                    '• Accounts ledger · day closing\n'
                    '• Receipt template · invoice serial · token settings',
                    style: TextStyle(
                        fontSize: 12, color: SetColors.muted, height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _btn('⬇ Download backup file', SetColors.teal,
                    () => _toast('Backup .zip exported')),
                _btn('⬆ Restore from backup file', SetColors.amber,
                    () => _toast('Select a .zip backup to restore')),
              ],
            ),
          ],
        ),
        // Card 2: Google Drive backup
        _settingsCard(
          title: '2. Google Drive backup',
          tag: 'Optional',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Keep the same POS .zip backup on Google Drive (optional). Cloud server is unchanged.',
          children: [
            _switchTile(
              'Enable scheduled backup (3 times / day)',
              '',
              _scheduledBackup,
              (v) => setState(() => _scheduledBackup = v),
            ),
            const SizedBox(height: 10),
            const Text('Backup times (local clock)',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: SetColors.muted)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(child: _input('Time 1', _backupTime1Ctrl)),
                const SizedBox(width: 8),
                Expanded(child: _input('Time 2', _backupTime2Ctrl)),
                const SizedBox(width: 8),
                Expanded(child: _input('Time 3', _backupTime3Ctrl)),
              ],
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Google OAuth credentials (admin)',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              children: [
                _input('Client ID', _oauthIdCtrl),
                _input('Client Secret', _oauthSecretCtrl, obscure: true),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _btn('Save backup settings', SetColors.brand,
                    () => _toast('Backup settings saved')),
                _btn('Connect Google Drive', SetColors.brand,
                    () => _toast('Google Drive OAuth flow')),
                _btn('Disconnect', const Color(0xFF6B7280),
                    () => _toast('Google Drive disconnected')),
                _btn('Backup now', SetColors.brand,
                    () => _toast('Backup uploaded to Google Drive')),
                _btn('Load Drive backups', SetColors.teal,
                    () => _toast('Loaded Drive backups')),
              ],
            ),
            const SizedBox(height: 14),
            const Text('Restore from Google Drive',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: SetColors.muted)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue:
                  _selectedDriveBackup.isEmpty ? null : _selectedDriveBackup,
              hint: const Text('— Select a Drive backup —'),
              decoration: _deco(),
              items: [
                for (final b in _driveBackups)
                  DropdownMenuItem(value: b, child: Text(b)),
              ],
              onChanged: (v) =>
                  setState(() => _selectedDriveBackup = v ?? ''),
            ),
            const SizedBox(height: 8),
            _btn(
              'Restore selected backup',
              SetColors.amber,
              () => _toast(_selectedDriveBackup.isEmpty
                  ? 'Please select a backup first'
                  : 'Restoring $_selectedDriveBackup...'),
            ),
          ],
        ),
      ],
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  SHARED WIDGETS
  // ══════════════════════════════════════════════════════════════════
  Widget _sectionHead(String title, String subtitle) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: SetColors.ink)),
          const SizedBox(height: 2),
          Text(subtitle,
              style: const TextStyle(fontSize: 12.5, color: SetColors.muted)),
        ],
      ),
    );
  }

  Widget _settingsCard({
    required String title,
    required String tag,
    required Color tagColor,
    required Color tagBg,
    required String subtitle,
    required List<Widget> children,
    String? badgeText,
    bool badgeOn = false,
  }) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SetColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SetColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: SetColors.ink)),
                    if (badgeText != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: badgeOn ? SetColors.greenBg : SetColors.redBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: badgeOn ? SetColors.green : SetColors.red,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: tagColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(subtitle,
              style: const TextStyle(fontSize: 12.5, color: SetColors.muted)),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _switchTile(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SetColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SetColors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                if (subtitle.isNotEmpty)
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 11.5, color: SetColors.muted)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: SetColors.brand,
          ),
        ],
      ),
    );
  }

  Widget _miniToggle(
      String label, bool value, ValueChanged<bool> onChanged) {
    return FilterChip(
      label: Text(label),
      selected: value,
      onSelected: onChanged,
      selectedColor: SetColors.brand.withValues(alpha: 0.14),
      checkmarkColor: SetColors.brand,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: value ? SetColors.brand : SetColors.ink,
      ),
    );
  }

  Widget _grid(List<Widget> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 560 ? 2 : 1;
        final w = cols == 1
            ? constraints.maxWidth
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 4,
          children: [
            for (final item in items) SizedBox(width: w, child: item),
          ],
        );
      },
    );
  }

  Widget _input(
    String label,
    TextEditingController ctrl, {
    TextInputType? keyboard,
    bool obscure = false,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          TextField(
            controller: ctrl,
            keyboardType: keyboard,
            obscureText: obscure,
            onChanged: onChanged,
            decoration: _deco(),
            style: const TextStyle(fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _dropdownField(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w600)),
          ),
          DropdownButtonFormField<String>(
            initialValue: value,
            isExpanded: true,
            decoration: _deco(),
            items: [
              for (final e in options.entries)
                DropdownMenuItem(value: e.key, child: Text(e.value)),
            ],
            onChanged: onChanged,
            style: const TextStyle(fontSize: 13, color: SetColors.ink),
          ),
        ],
      ),
    );
  }

  Widget _previewBox(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: SetColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SetColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: SetColors.muted)),
          const SizedBox(height: 2),
          Text(value,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: SetColors.brand,
              )),
        ],
      ),
    );
  }

  Widget _kpiBox(String label, String value, Color color) {
    return Container(
      constraints: const BoxConstraints(minWidth: 120),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SetColors.bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SetColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: SetColors.muted)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _btn(String label, Color bg, VoidCallback onPressed) {
    return SizedBox(
      height: 36,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle:
              const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: Text(label),
      ),
    );
  }

  InputDecoration _deco() {
    return InputDecoration(
      filled: true,
      fillColor: SetColors.bg,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: SetColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: SetColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: SetColors.brand),
      ),
    );
  }
}
