import 'loyalty_settings_screen.dart';
import '../services/receipt_service.dart';
import '../services/payment_reminder.dart';
import 'dart:async';
import 'estimates_screen.dart';
import '../widgets/pos_section_page.dart';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/print_preference_service.dart';
import 'package:bisonstechs_pos_mobile/core/utils/pos_stock_policy.dart';
import 'dart:io';

import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/services/mj_menu_seed.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/sale_print_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

// ── Colors aligned with desktop POS Settings + Flutter POS shell ─────
class SetColors {
  static const brand = PosSectionPage.blue;
  static const bg = Color(0xfff5f9fe);
  static const line = PosSectionPage.line;
  static const ink = PosSectionPage.ink;
  static const muted = PosSectionPage.muted;
  static const green = Color(0xff08765d);
  static const greenBg = Color(0xffdcf6eb);
  static const blue = PosSectionPage.blue;
  static const blueBg = Color(0xffe3f2ff);
  static const orange = Color(0xff995308);
  static const orangeBg = Color(0xfffff2db);
  static const teal = Color(0xff007d82);
  static const amber = Color(0xFFB45309);
  static const red = Color(0xffc13346);
  static const redBg = Color(0xffffe9e9);
  static const pillBg = Color(0xffedf5fc);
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
    'stock',
    'Stock',
    'Barcode, QR and negative stock sales',
    Icons.inventory_2_outlined,
  ),
  _SettingsSectionMeta(
    'numbers',
    'Invoice numbers',
    'Receipt serial sequence',
    Icons.tag_rounded,
  ),
  _SettingsSectionMeta('loyalty', 'Loyalty points', 'Customer earning rule', Icons.stars_outlined),
  _SettingsSectionMeta(
    'reports',
    'Reports',
    'Sales invoice · 5 formats',
    Icons.picture_as_pdf_rounded,
  ),
  _SettingsSectionMeta(
    'sync',
    'Cloud sync',
    'Push / Get · Wipe sales',
    Icons.cloud_sync_rounded,
  ),
  _SettingsSectionMeta(
    'whatsapp',
    'WhatsApp',
    'Price list · Sales share',
    Icons.chat_rounded,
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
  final VoidCallback? onBack;
  const SettingsScreen({super.key, this.onBack, this.embedded = true});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _section = 'printing';

  // Printing & slips
  /// After checkout: `receipt` opens full bill, `token` prints queue slip.
  String _postSalePrintFlow = 'receipt';
  String _salePrintMode = 'receipt';
  bool _fullSale = false;
  bool _savingPrintMode = false;
  bool _printModeLoaded = false;
  String? _syncedPrintMode;
  String _salesLayout = 'classic_sale';
  String _paperSize = 'A4';
  Map _reportFields={};
  bool _enableWhatsApp = false;
  final _remMessageCtrl = TextEditingController(text: PaymentReminder.defaultTemplate);
  final _remBankCtrl = TextEditingController();
  final _remAccountCtrl = TextEditingController();
  final _remHolderCtrl = TextEditingController();
  final _remEasypaisaCtrl = TextEditingController();
  final _remNoteCtrl = TextEditingController();
  final _receiptMsgCtrl = TextEditingController();
  bool _savingReminder = false;
  bool _savingReceiptMsg = false;
  bool? _itemCodes;
  bool? _allowNegativeStock;
  bool _savingStock = false;

  // Token flow
  bool _tokenPrintCustomer = true;
  bool _tokenPrintKitchen = true;
  final _tokenPrefixCtrl = TextEditingController(text: '');
  final _tokenNextCtrl = TextEditingController(text: '1');
  final _tokenPadCtrl = TextEditingController(text: '4');
  String _tokenResetMode = 'daily';
  final _tokenResetHourCtrl = TextEditingController(text: '10');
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

  bool _refreshing = false;
  bool? _printLoyalty;
  bool _savingLoyaltyPrint = false;
  Future<void> _handleSetting(FutureOr<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      if (mounted) _toast('$e', isError: true);
    }
  }

  Future<void> _refreshSettings() async {
    setState(() => _refreshing = true);
    await _handleSetting(() async {
      await PrintPreferenceService.instance.refresh(
        AuthController.instance.session?.accessToken ?? '',
      );
      await _loadSettings();
      if (mounted) _toast('Company settings refreshed');
    });
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _loadSettings() async {
    final pos = await PosDataService.instance.getPosSettings();
    if (!mounted) return;
    setState(() {
      _itemCodes = pos['itemCodesEnabled'] == true;
      _fullSale = pos['saleEntryMode'] == 'full';
      _reportFields=pos['reportFields'] as Map? ?? {};
      _paperSize = pos['reportPaperSize'] == 'A5' ? 'A5' : 'A4';
      _allowNegativeStock = PosStockPolicy.fromSettings(pos).allowNegative;
      _remMessageCtrl.text = PaymentReminder.fromSettings(pos).template;
      final rem = pos['paymentReminder'];
      if (rem is Map) {
        _remBankCtrl.text = '${rem['bankName'] ?? ''}';
        _remAccountCtrl.text = '${rem['accountNo'] ?? ''}';
        _remHolderCtrl.text = '${rem['accountHolder'] ?? ''}';
        _remEasypaisaCtrl.text = '${rem['easypaisa'] ?? ''}';
        _remNoteCtrl.text = '${rem['extraNote'] ?? ''}';
      }
      _receiptMsgCtrl.text = '${pos['paymentReceiptMessage'] ?? ''}';
      _salePrintMode = pos['salePrintMode'] == 'report' ? 'report' : 'receipt';
      _syncedPrintMode = pos['syncedPrintMode']?.toString();
      _printModeLoaded = true;
    });
    final receipt = await PosDataService.instance.getReceiptSettings();
    final tokenCfg =
        await PosDataService.instance.getRestaurantTokenSettings();
    final pending = await PosDataService.instance.getPendingSyncCount();
    final online = await PosDataService.instance.checkOnline();
    final printFlow = await PosDataService.instance.getPostSalePrintFlow();
    if (!mounted) return;
    setState(() {
      _printLoyalty = ReceiptTemplate.fromMap(receipt).showLoyalty;
      _connectionStatus = online ? 'Online' : 'Offline';
      _pendingSync = pending;
      _postSalePrintFlow = printFlow;
      final rawLayout = (pos['salesPrintLayout'] ?? 'classic_sale').toString();
      _salesLayout = SalePrintService.layouts.any((l) => l.$1 == rawLayout)
          ? rawLayout
          : 'classic_sale';
      _hasOauthSecret = pos['hasOauthClientSecret'] == true;
      _enableWhatsApp = pos['enableWhatsApp'] == true;

      if (receipt != null) {
        if (receipt['footerText'] != null) {
          _tokenFooterCtrl.text = receipt['footerText'].toString();
        } else if (receipt['receiptFooter'] != null) {
          _tokenFooterCtrl.text = receipt['receiptFooter'].toString();
        }
      }

      if (pos.isNotEmpty) {
        if (pos['invoicePrefix'] != null) {
          _invPrefixCtrl.text = pos['invoicePrefix'].toString();
        }
        if (pos['invoiceNext'] != null) {
          _invNextCtrl.text = pos['invoiceNext'].toString();
        }
        if (pos['invoicePad'] != null) {
          _invPadCtrl.text = pos['invoicePad'].toString();
        }
        if (pos['backupScheduled'] != null) {
          _scheduledBackup = pos['backupScheduled'] == true;
        }
        if (pos['backupTime1'] != null) {
          _backupTime1Ctrl.text = pos['backupTime1'].toString();
        }
        if (pos['backupTime2'] != null) {
          _backupTime2Ctrl.text = pos['backupTime2'].toString();
        }
        if (pos['backupTime3'] != null) {
          _backupTime3Ctrl.text = pos['backupTime3'].toString();
        }
        if (pos['oauthClientId'] != null) {
          _oauthIdCtrl.text = pos['oauthClientId'].toString();
        }
      }

      if (tokenCfg.isNotEmpty) {
        _tokenPrintCustomer = tokenCfg['printCustomer'] != false;
        _tokenPrintKitchen = tokenCfg['printKitchen'] == true;
        if (tokenCfg['prefix'] != null) {
          _tokenPrefixCtrl.text = tokenCfg['prefix'].toString();
        }
        if (tokenCfg['nextNumber'] != null) {
          _tokenNextCtrl.text = tokenCfg['nextNumber'].toString();
        }
        if (tokenCfg['padLength'] != null) {
          _tokenPadCtrl.text = tokenCfg['padLength'].toString();
        } else {
          _tokenPadCtrl.text = '4';
        }
        if (tokenCfg['resetMode'] != null) {
          _tokenResetMode = tokenCfg['resetMode'].toString();
        }
        if (tokenCfg['resetHour'] != null) {
          _tokenResetHourCtrl.text = tokenCfg['resetHour'].toString();
        }
        if (tokenCfg['paperWidthMm'] != null) {
          _tokenPaperWidth = tokenCfg['paperWidthMm'].toString();
        }
        if (tokenCfg['headerCustomer'] != null) {
          _tokenHeaderCustCtrl.text = tokenCfg['headerCustomer'].toString();
        }
        if (tokenCfg['headerKitchen'] != null) {
          _tokenHeaderKitchenCtrl.text = tokenCfg['headerKitchen'].toString();
        }
        if (tokenCfg['copyLabel'] != null) {
          _tokenCopyLabelCtrl.text = tokenCfg['copyLabel'].toString();
        }
        if (tokenCfg['customerMessage'] != null) {
          _tokenMsgCtrl.text = tokenCfg['customerMessage'].toString();
        }
        if (tokenCfg['customerHint'] != null) {
          _tokenHintCtrl.text = tokenCfg['customerHint'].toString();
        }
        if (tokenCfg['footerText'] != null) {
          _tokenFooterCtrl.text = tokenCfg['footerText'].toString();
        }
        if (tokenCfg['poweredBy'] != null) {
          _tokenPoweredCtrl.text = tokenCfg['poweredBy'].toString();
        }
        _tokenShowLogo = tokenCfg['showLogo'] != false;
        _tokenShowAddress = tokenCfg['showAddress'] != false;
        _tokenShowPhone = tokenCfg['showPhone'] != false;
        _tokenShowDatetime = tokenCfg['showDateTime'] != false;
        _tokenShowTable = tokenCfg['showTable'] != false;
        _tokenShowTicket = tokenCfg['showTicket'] != false;
        _tokenShowItemsCust = tokenCfg['showItemsOnCustomer'] == true;
        _tokenShowCashier = tokenCfg['showCashier'] == true;
      }
    });
  }

  Future<void> _saveSalePrintMode(String mode) async {
    if (!_printModeLoaded || _savingPrintMode ||
        (_syncedPrintMode == mode && _salePrintMode == mode)) {
      return;
    }
    setState(() => _savingPrintMode = true);
    try {
      final token = AuthController.instance.session?.accessToken ?? '';
      await PrintPreferenceService.instance.sync(token, mode: mode);
      if (!mounted) return;
      setState(() {
        _salePrintMode = mode;
        _syncedPrintMode = mode;
      });
      _toast(mode == 'report'
          ? 'Invoice saved for this company'
          : 'Thermal receipt saved for this company');
    } catch (err) {
      if (mounted) {
        _toast(err is StateError ? err.message : 'Could not save print settings.',
            isError: true);
      }
    } finally {
      if (mounted) setState(() => _savingPrintMode = false);
    }
  }

  Future<void> _saveSalesLayout(String layout) async {
    try{
      await PrintPreferenceService.instance.documents(AuthController.instance.session?.accessToken ?? '',field:'salesPrintLayout',value:layout);
      if(mounted) setState(()=>_salesLayout=layout);
    } catch(e){if(mounted) _toast('$e',isError:true);}
  }

  Future<void> _saveWhatsApp(bool enabled) async {
    await _handleSetting(() async {
      await PosDataService.instance.saveCompanySettings({
        'enableWhatsApp': enabled,
      });
      if (!mounted) return;
      setState(() => _enableWhatsApp = enabled);
      _toast(enabled ? 'WhatsApp ON' : 'WhatsApp OFF');
    });
  }

  Future<void> _savePostSalePrintFlow(String flow) async {
    final next = flow == 'token' ? 'token' : 'receipt';
    await _handleSetting(() async {
      final existing = await PosDataService.instance
          .getRestaurantTokenSettings();
      await PosDataService.instance.saveCompanySettings({
        'postSalePrintFlow': next,
        'restaurantToken': {...existing, 'enabled': next == 'token'},
      });
      if (!mounted) return;
      setState(() => _postSalePrintFlow = next);
      _toast(
        next == 'token'
            ? 'New sale will print token'
            : 'New sale will open the bill',
      );
    });
  }

  Map<String, dynamic> _tokenSettingsPayload() => {
        'enabled': _postSalePrintFlow == 'token',
        'printCustomer': _tokenPrintCustomer,
        'printKitchen': _tokenPrintKitchen,
        'prefix': _tokenPrefixCtrl.text.trim(),
        'nextNumber': int.tryParse(_tokenNextCtrl.text.trim()) ?? 1,
        'padLength': int.tryParse(_tokenPadCtrl.text.trim()) ?? 4,
        'resetMode': _tokenResetMode,
        'resetHour': int.tryParse(_tokenResetHourCtrl.text.trim()) ?? 10,
        'paperWidthMm': int.tryParse(_tokenPaperWidth) ?? 80,
        'headerCustomer': _tokenHeaderCustCtrl.text.trim(),
        'headerKitchen': _tokenHeaderKitchenCtrl.text.trim(),
        'copyLabel': _tokenCopyLabelCtrl.text.trim(),
        'customerMessage': _tokenMsgCtrl.text.trim(),
        'customerHint': _tokenHintCtrl.text.trim(),
        'footerText': _tokenFooterCtrl.text.trim(),
        'poweredBy': _tokenPoweredCtrl.text.trim(),
        'showLogo': _tokenShowLogo,
        'showAddress': _tokenShowAddress,
        'showPhone': _tokenShowPhone,
        'showDateTime': _tokenShowDatetime,
        'showTable': _tokenShowTable,
        'showTicket': _tokenShowTicket,
        'showItemsOnCustomer': _tokenShowItemsCust,
        'showCashier': _tokenShowCashier,
      };

  Future<void> _resetTokenCounter() async {
    final existing = await PosDataService.instance.getRestaurantTokenSettings();
    await PosDataService.instance.saveCompanySettings({
      'restaurantToken': {
        ...existing,
        'nextNumber': 1,
        'padLength': 4,
        'lastResetAt': DateTime.now().toIso8601String(),
      },
    });
    if (!mounted) return;
    setState(() {
      _tokenNextCtrl.text = '1';
      _tokenPadCtrl.text = '4';
    });
    _toast('Token counter reset — next is $_nextTokenPreview');
  }

  Future<void> _wipeDailySales({required bool todayOnly}) async {
    final title = todayOnly ? 'Wipe today’s sales?' : 'Wipe all sales?';
    final body = todayOnly
        ? 'This deletes today’s local sales history only. Cloud invoices remain unchanged.'
        : 'This deletes all local sales history, including old unsent invoices. Cloud invoices remain unchanged.';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SetColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Wipe all'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result =
        await PosDataService.instance.wipeLocalSales(todayOnly: todayOnly);
    final h = result['history'] ?? 0;
    final q = result['queue'] ?? 0;
    _toast('Local sales cleared (removed $h + queue $q)');
  }

  Future<void> _clearLocalCatalog() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear local catalog?'),
        content: const Text(
          'Deletes categories, products, deals and sales on this device only. Nothing is auto-created after.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: SetColors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _clearingCatalog = true);
    try {
      await MjMenuSeed.clearLocalCatalogOnly(wipeSales: true);
      if (!mounted) return;
      _toast('Local catalog cleared');
    } catch (err) {
      if (!mounted) return;
      _toast('Clear failed — $err');
    } finally {
      if (mounted) setState(() => _clearingCatalog = false);
    }
  }

  bool _tokenShowTicket = true;
  bool _tokenShowItemsCust = false;
  bool _tokenShowCashier = false;

  // Invoice serial
  final _invPrefixCtrl = TextEditingController(text: 'INV');
  final _invNextCtrl = TextEditingController(text: '1');
  final _invPadCtrl = TextEditingController(text: '6');

  // Cloud sync
  String _connectionStatus = 'Checking…';
  int _pendingSync = 0;
  int _failedSync = 0;
  String _lastPush = 'Never';
  String _lastGet = 'Never';
  final List<String> _syncLogs = [];
  bool _pushing = false;
  bool _getting = false;
  bool _retrying = false;
  bool _backingUp = false;
  bool _restoring = false;
  bool _clearingCatalog = false;

  // Backup
  bool _scheduledBackup = false;
  final _backupTime1Ctrl = TextEditingController(text: '09:00');
  final _backupTime2Ctrl = TextEditingController(text: '14:00');
  final _backupTime3Ctrl = TextEditingController(text: '21:00');
  final _oauthIdCtrl = TextEditingController();
  final _oauthSecretCtrl = TextEditingController();
  bool _hasOauthSecret = false;
  String _selectedDriveBackup = '';
  final List<String> _driveBackups = [];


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
      _remMessageCtrl, _remBankCtrl, _remAccountCtrl, _remHolderCtrl, _remEasypaisaCtrl, _remNoteCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _nextTokenPreview {
    final prefix = _tokenPrefixCtrl.text.trim();
    final numVal = int.tryParse(_tokenNextCtrl.text.trim()) ?? 1;
    final pad = (int.tryParse(_tokenPadCtrl.text.trim()) ?? 4).clamp(1, 8);
    return '$prefix${numVal.toString().padLeft(pad, '0')}';
  }

  String get _nextInvoicePreview {
    final prefix = _invPrefixCtrl.text.trim();
    final numVal = int.tryParse(_invNextCtrl.text.trim()) ?? 1;
    final pad = (int.tryParse(_invPadCtrl.text.trim()) ?? 6).clamp(1, 12);
    return '$prefix${numVal.toString().padLeft(pad, '0')}';
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? SetColors.red : null,
        behavior: SnackBarBehavior.floating,
        duration: Duration(milliseconds: isError ? 2800 : 1800),
      ),
    );
  }

  Future<bool> _confirmCloudSync({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _pushToCloud() async {
    if (_pushing || _getting) return;
    final confirmed = await _confirmCloudSync(
      title: 'Push to Cloud?',
      body:
          'Upload pending items, categories, returns, accounts, shifts, '
          'stock movements and parties. The built-in MJ menu stays local.',
      confirmLabel: 'Push',
    );
    if (!confirmed || !mounted) return;
    setState(() => _pushing = true);
    try {
      final online = await PosDataService.instance.checkOnline();
      if (!online) {
        if (!mounted) return;
        setState(() {
          _connectionStatus = 'Offline';
          _syncLogs.insert(0, 'Push skipped — device is offline.');
        });
        _toast('Check your connection and try again.', isError: true);
        return;
      }
      final pushed = await PosDataService.instance.syncAllPending();
      final pending = await PosDataService.instance.getPendingSyncCount();
      final detail = PosDataService.instance.lastPushDetail.trim();
      if (!mounted) return;
      setState(() {
        _connectionStatus = 'Online';
        _pendingSync = pending;
        _lastPush = 'Just now';
        _syncLogs.insert(
          0,
          pushed && pending == 0
              ? 'Pushed all pending changes.'
              : 'Push incomplete — pending records: $pending${detail.isEmpty ? '' : ': $detail'}',
        );
      });
      _toast(
        pushed && pending == 0
            ? 'Data uploaded successfully.'
            : 'Upload incomplete. Please try again.',
        isError: !pushed || pending != 0,
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _syncLogs.insert(0, 'Push failed: $err'));
      _toast('Upload failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _pushing = false);
    }
  }

  Future<void> _getFromCloud() async {
    if (_pushing || _getting) return;
    final confirmed = await _confirmCloudSync(
      title: 'Get from Cloud?',
      body:
          'Download returns, accounts, customers, suppliers, categories and products with stock and units.',
      confirmLabel: 'Get',
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _getting = true;
      _syncLogs.insert(0, 'Getting from cloud…');
    });
    try {
      final result = await PosDataService.instance.pullAllFromCloud();
      if (!mounted) return;
      final ok = result['ok'] == true;
      final msg = (result['message'] ?? '').toString();
      final offline = msg.toLowerCase().contains('offline');
      final customers = result['customers'] ?? 0;
      final suppliers = result['suppliers'] ?? 0;
      final returns = result['returns'] ?? 0;
      final accounts = result['accounts'] ?? 0;
      final categories = result['categories'] ?? 0;
      final products = result['products'] ?? 0;
      final pending = result['pending'];
      setState(() {
        _connectionStatus = offline ? 'Offline' : 'Online';
        if (pending is int) _pendingSync = pending;
        _lastGet = 'Just now';
        _syncLogs.insert(
          0,
          ok
              ? 'Get complete — $returns returns, $accounts accounts, $customers customers, $suppliers suppliers, $categories categories, $products products.'
              : 'Get issue — ${msg.isNotEmpty ? msg : 'little/no cloud data'}',
        );
      });
      _toast(
        ok
            ? 'Data downloaded successfully.'
            : offline
            ? 'Check your connection and try again.'
            : 'Download incomplete. Please try again.',
        isError: !ok,
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _syncLogs.insert(0, 'Get failed: $err'));
      _toast('Download failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _getting = false);
    }
  }

  Future<void> _downloadBackup() async {
    if (_backingUp || _restoring) return;
    setState(() => _backingUp = true);
    try {
      final path = await PosDataService.instance.exportLocalBackup();
      if (!mounted) return;
      if (path == null || path.isEmpty) {
        _toast('Could not export backup', isError: true);
        return;
      }
      final file = File(path);
      if (!await file.exists()) {
        _toast('Backup file missing after export', isError: true);
        return;
      }
      final bytes = await file.readAsBytes();
      final fileName = file.uri.pathSegments.last;
      // Prefer native Save dialog; fall back to share sheet.
      Uri? savedUri;
      try {
        savedUri = await FilePicker.saveFile(
          dialogTitle: 'Save POS backup',
          fileName: fileName,
          bytes: bytes,
          mimeType: 'application/json',
        );
      } catch (_) {
        savedUri = null;
      }
      if (!mounted) return;
      if (savedUri != null) {
        _toast('Backup saved: $fileName');
        return;
      }
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'application/json')],
          subject: 'POS backup',
          text: 'BisonTechs POS backup $fileName',
          sharePositionOrigin: origin,
        ),
      );
      if (!mounted) return;
      _toast('Backup ready to share: $fileName');
    } catch (err) {
      _toast('Backup failed: $err', isError: true);
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  Future<void> _restoreBackup() async {
    if (_backingUp || _restoring) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text(
          'This replaces local POS data on this device with the selected backup file. Cloud server data is not changed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: SetColors.amber),
            child: const Text('Select file'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
      dialogTitle: 'Select POS backup (.json)',
    );
    if (picked.isEmpty) return;
    final path = picked.first.path;
    if (path == null || path.isEmpty) {
      _toast('Could not read selected file path', isError: true);
      return;
    }

    setState(() => _restoring = true);
    try {
      final result = await PosDataService.instance.importLocalBackup(path);
      if (!mounted) return;
      final ok = result['ok'] == true;
      if (ok) {
        final pending = await PosDataService.instance.getPendingSyncCount();
        setState(() {
          _pendingSync = pending;
          _syncLogs.insert(
            0,
            'Restored backup: ${result['message'] ?? 'OK'}',
          );
        });
      }
      _toast(
        (result['message'] ?? (ok ? 'Backup restored' : 'Restore failed'))
            .toString(),
        isError: !ok,
      );
    } catch (err) {
      _toast('Restore failed: $err', isError: true);
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PosSectionPage(
      title: 'Settings',
      actions: [
        TextButton.icon(
          onPressed: _refreshing ? null : _refreshSettings,
          icon: const Icon(Icons.refresh),
          label: Text(_refreshing ? 'Refreshing…' : 'Refresh'),
        ),
      ],
      onBack: widget.onBack,
      child: AbsorbPointer(
        absorbing: _refreshing,
        child: LayoutBuilder(
          builder: (_, size) =>
              size.maxWidth >= 760 ? _wideBody() : _mobileBody(),
        ),
      ),
    );
  }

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
          child: ListView(
            shrinkWrap: true,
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
            key: ValueKey(_section),
            padding: const EdgeInsets.fromLTRB(0, 14, 14, 24),
            child: _sectionContent(),
          ),
        ),
      ],
    );
  }

  void _selectSection(String key) {
    if (key == 'loyalty') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoyaltySettingsScreen()));
    } else {
      setState(() => _section = key);
    }
  }

  Future<void> _setLoyaltyPrint(bool enabled) async {
    setState(() => _savingLoyaltyPrint = true);
    await _handleSetting(() async {
      await PrintPreferenceService.instance.documents(
        AuthController.instance.session?.accessToken ?? '',
        field: 'showLoyalty', value: enabled,
      );
      if (mounted) setState(() => _printLoyalty = enabled);
    });
    if (mounted) setState(() => _savingLoyaltyPrint = false);
  }

  Widget _navTile(_SettingsSectionMeta s) {
    final active = _section == s.key;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _selectSection(s.key),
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
          padding: const EdgeInsets.only(bottom: 6),
          child: SizedBox(
            height: 48,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              itemCount: _sections.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = _sections[i];
                final active = _section == s.key;
                return PosFilterChip(
                  icon: s.icon, label: s.title, selected: active,
                  onTap: () => _selectSection(s.key),
                );
              },
            ),
          ),
        ),
        const Divider(height: 1, color: SetColors.line),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(_section),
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
      'stock' => _stockSection(),
      'numbers' => _numbersSection(),
      'reports' => _reportsSection(),
      'sync' => _syncSection(),
      'whatsapp' => _whatsappSection(),
      'backup' => _backupSection(),
      _ => _printingSection(),
    };
  }

  // ══════════════════════════════════════════════════════════════════
  //  1. PRINTING & SLIPS
  // ══════════════════════════════════════════════════════════════════
  Future<void> _setSaleEntryMode(bool full) => _handleSetting(() async {
    await PosDataService.instance.saveCompanySettings({
      'saleEntryMode': full ? 'full' : 'mobile',
    });
    if (mounted) setState(() => _fullSale = full);
  });

  Widget _printingSection() {
    final tokenFlow = _postSalePrintFlow == 'token';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Printing & slips',
          'Choose a bill or a numbered token after checkout.',
        ),
        _settingsCard(
          title: 'New Sale layout',
          tag: 'Company',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          badgeText: _fullSale ? 'FULL' : 'MOBILE',
          badgeOn: true,
          subtitle: _fullSale
              ? 'Start with an invoice, choose a customer, then add items.'
              : 'Browse items first, then continue to checkout.',
          children: [
            Row(children: [
              Expanded(child: _flowChoiceChip(label: 'Mobile POS',
                  selected: !_fullSale, onTap: () => _setSaleEntryMode(false))),
              const SizedBox(width: 10),
              Expanded(child: _flowChoiceChip(label: 'Full Sale',
                  selected: _fullSale, onTap: () => _setSaleEntryMode(true))),
            ]),
          ],
        ),
        _settingsCard(
          title: 'After-sale print',
          tag: 'Company',
          tagColor: SetColors.orange,
          tagBg: SetColors.orangeBg,
          badgeText: tokenFlow ? 'TOKEN' : 'BILL',
          badgeOn: true,
          subtitle: 'Print a full bill or a short token with items.',
          children: [
            Row(
              children: [
                Expanded(
                  child: _flowChoiceChip(
                    label: 'Bill',
                    selected: !tokenFlow,
                    onTap: () => _savePostSalePrintFlow('receipt'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _flowChoiceChip(
                    label: 'Token',
                    selected: tokenFlow,
                    onTap: () => _savePostSalePrintFlow('token'),
                  ),
                ),
              ],
            ),
          ],
        ),
        ListTile(
          leading: const Icon(Icons.request_quote_outlined),
          title: const Text('Quotation / estimate layout'),
          subtitle: const Text('Company design, logo and printed details'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => EstimatesScreen.open(context, settings: true),
        ),
        _settingsCard(
          title: 'Sale print format',
          tag: 'Company',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          badgeText: _salePrintMode == 'report' ? 'INVOICE' : 'RECEIPT',
          badgeOn: true,
          subtitle: tokenFlow
              ? 'Token is selected above. Choose Bill to use this format after checkout.'
              : 'Choose a thermal receipt or an invoice. The format syncs at sign-in.',
          children: [
            if (_savingPrintMode || !_printModeLoaded)
              const LinearProgressIndicator(),
            Row(
              children: [
                Expanded(
                  child: _flowChoiceChip(
                    key: const Key('sale-print-receipt'),
                    label: 'Receipt',
                    selected: _salePrintMode != 'report',
                    onTap: () => _saveSalePrintMode('receipt'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _flowChoiceChip(
                    key: const Key('sale-print-report'),
                    label: 'Invoice',
                    selected: _salePrintMode == 'report',
                    onTap: () => _saveSalePrintMode('report'),
                  ),
                ),
              ],
            ),
          ],
        ),
        if (tokenFlow)
          _settingsCard(
            title: 'Token number',
            tag: 'Active',
            tagColor: SetColors.orange,
            tagBg: SetColors.orangeBg,
            badgeText: 'ON',
            badgeOn: true,
            subtitle: 'Next token after reset starts at 0001.',
            children: [
              _grid([
                _input('Token prefix (optional)', _tokenPrefixCtrl,
                    onChanged: (_) => setState(() {})),
                _input('Next token #', _tokenNextCtrl,
                    keyboard: TextInputType.number,
                    onChanged: (_) => setState(() {})),
                _input('Digits', _tokenPadCtrl,
                    keyboard: TextInputType.number,
                    onChanged: (_) => setState(() {})),
                _previewBox('Next token will be', _nextTokenPreview),
              ]),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _btn('Save token settings', SetColors.brand, () async {
                    await PosDataService.instance
                        .saveCompanySettings({'restaurantToken':_tokenSettingsPayload()});
                    _toast('Token settings saved');
                  }),
                  _btn('Reset to 0001', SetColors.teal, _resetTokenCounter),
                ],
              ),
            ],
          ),
      ],
    );
  }

  Widget _flowChoiceChip({
    Key? key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Material(
      key: key,
      color: selected ? SetColors.brand : SetColors.pillBg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? SetColors.brand : SetColors.line,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: selected ? Colors.white : SetColors.ink,
            ),
          ),
        ),
      ),
    );
  }

  Widget _reportsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'Reports',
          'Choose the layout for invoices.',
        ),
        _settingsCard(
          title: 'Sales report format',
          tag: 'Company',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle: 'Choose the layout and details for new invoices and reprints.',
          children: [
            SwitchListTile(
              title: const Text('Print loyalty points'),
              subtitle: const Text('Show points earned and the customer’s balance on invoices and receipts.'),
              value: _printLoyalty ?? false,
              onChanged: _printLoyalty == null || _savingLoyaltyPrint ? null : _setLoyaltyPrint,
            ),
            for(final e in {'contact':'Billing number','transport':'Transportation details','description':'Item descriptions','amountWords':'Amount in words'}.entries)
              SwitchListTile(title:Text(e.value),value:_reportFields[e.key]!=false,onChanged:(v)async{
                final next={..._reportFields,e.key:v};
                try{
                  await PrintPreferenceService.instance.documents(AuthController.instance.session?.accessToken ?? '',field:'reportFields',value:Map<String,dynamic>.from(next));
                  if(mounted)setState(()=>_reportFields=next);
                } catch(e){if(mounted)_toast('$e',isError:true);}
              }),
            Row(
              children: [
                const Expanded(
                  child: Text('Paper size',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                for (final size in ['A4', 'A5'])
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(size),
                      selected: _paperSize == size,
                      onSelected: (_) => _handleSetting(() async {
                        await PosDataService.instance.saveCompanySettings(
                            {'reportPaperSize': size});
                        if (mounted) setState(() => _paperSize = size);
                      }),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            for (final layout in SalePrintService.layouts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  onTap: () => _saveSalesLayout(layout.$1),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _salesLayout == layout.$1
                          ? SetColors.brand.withValues(alpha: 0.08)
                          : SetColors.pillBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _salesLayout == layout.$1
                            ? SetColors.brand
                            : SetColors.line,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(layout.$2,
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(layout.$3,
                            style: const TextStyle(
                                fontSize: 12, color: SetColors.muted)),
                      ],
                    ),
                  ),
                ),
              ),
            _btn('Preview sample', SetColors.teal, () async {
              await SalePrintService.instance.printA4Reports([
                {
                  'invoiceNumber': 'INV-PREVIEW',
                  'customerName': 'Walk-in Customer',
                  'cashierName': 'Cashier',
                  'paymentMethod': 'Cash',
                  'createdAt': DateTime.now().toIso8601String(),
                  'subtotal': 1000,
                  'total': 1000,
                  'items': [
                    {
                      'productName': 'Sample item',
                      'sku': 'SKU-1',
                      'quantity': 1,
                      'unitPrice': 1000,
                      'lineTotal': 1000,
                    }
                  ],
                }
              ]);
            }),
          ],
        ),
      ],
    );
  }

  Future<void> _saveStockPolicy(bool enabled) async {
    setState(() => _savingStock = true);
    try {
      final data = PosDataService.instance;
      await PrintPreferenceService.instance.documents(AuthController.instance.session?.accessToken ?? '',field:PosStockPolicy.key,value:enabled);
      final saved = PosStockPolicy.fromSettings(await data.getPosSettings());
      if (!mounted) return;
      setState(() => _allowNegativeStock = saved.allowNegative);
      if (saved.allowNegative != enabled) _toast('Could not save stock setting');
    } catch (e) {
      if (mounted) _toast('Could not save stock setting: $e',isError:true);
    } finally {
      if (mounted) setState(() => _savingStock = false);
    }
  }

  Future<void> _saveItemCodes(bool enabled) async {
    if (_savingStock || enabled == _itemCodes) return;
    setState(() => _savingStock = true);
    try {
      await PrintPreferenceService.instance.saveItemCodes(
          AuthController.instance.session?.accessToken ?? '', enabled);
      if (mounted) setState(() => _itemCodes = enabled);
    } catch (e) {
      if (mounted) _toast(e is StateError ? e.message : 'Could not save item scanning');
    } finally {
      if (mounted) setState(() => _savingStock = false);
    }
  }

  Widget _stockSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead('Stock', 'Item scanning syncs at sign-in. Negative stock applies on this device.'),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: SetColors.line),
          ),
          child: SwitchListTile(
            key: const Key('settings-item-codes'),
            activeThumbColor: const Color(0xFF0075CE),
            title: const Text('Barcode & QR code', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Scan or enter codes when adding or editing items.'),
            value: _itemCodes ?? false,
            onChanged: _savingStock || _itemCodes == null ? null : _saveItemCodes,
          ),
        ),
        const SizedBox(height: 12),
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: SetColors.line),
          ),
          child: SwitchListTile(
            key: const Key('settings-negative-stock'),
            activeThumbColor: const Color(0xFF0075CE),
            title: const Text('Allow negative stock',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text(
              'Sell more than you have on hand, including items with zero or negative stock.',
            ),
            value: _allowNegativeStock ?? false,
            onChanged: _savingStock || _allowNegativeStock == null
                ? null
                : _saveStockPolicy,
          ),
        ),
      ],
    );
  }

  Widget _whatsappSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHead(
          'WhatsApp',
          'When enabled, Price list and Sales can send directly on WhatsApp.',
        ),
        _settingsCard(
          title: 'WhatsApp sharing',
          tag: 'Company',
          tagColor: SetColors.green,
          tagBg: SetColors.greenBg,
          badgeText: _enableWhatsApp ? 'ON' : 'OFF',
          badgeOn: _enableWhatsApp,
          subtitle: 'Price list · Sales share',
          children: [
            SwitchListTile(
              key: const Key('settings-enable-whatsapp'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable WhatsApp',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              value: _enableWhatsApp,
              onChanged: _saveWhatsApp,
            ),
          ],
        ),
        _settingsCard(
          title: 'Payment reminder',
          tag: 'Company',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Edit the WhatsApp message sent with a payment reminder.',
          children: [
            if (_savingReminder) const LinearProgressIndicator(),
            TextField(
              controller: _remMessageCtrl,
              minLines: 4,
              maxLines: 8,
              maxLength: 2000,
              decoration: const InputDecoration(
                labelText: 'Reminder message',
                helperText: 'Available fields: {party}, {amount}, {business}, {paymentDetails}, {note}',
                helperMaxLines: 3,
                border: OutlineInputBorder(),
              ),
            ),
            _grid([
              _input('Bank name', _remBankCtrl,
                  onChanged: (_) => setState(() {})),
              _input('Bank account no', _remAccountCtrl,
                  keyboard: TextInputType.number,
                  onChanged: (_) => setState(() {})),
              _input("Account holder's name", _remHolderCtrl,
                  onChanged: (_) => setState(() {})),
              _input('EasyPaisa account', _remEasypaisaCtrl,
                  keyboard: TextInputType.phone,
                  onChanged: (_) => setState(() {})),
            ]),
            const SizedBox(height: 10),
            _input('Extra note (optional)', _remNoteCtrl,
                onChanged: (_) => setState(() {})),
            const SizedBox(height: 12),
            _btn(
              'Save reminder details',
              SetColors.brand,
              _savePaymentReminder,
              loading: _savingReminder,
            ),
          ],
        ),
        _settingsCard(
          title: 'Payment receipt message',
          tag: 'Company',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Text shared together with the receipt image after a payment. '
              'Placeholders: {amount} {party} {business}',
          children: [
            if (_savingReceiptMsg) const LinearProgressIndicator(),
            TextField(
              controller: _receiptMsgCtrl,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText:
                    'e.g. Payment received {amount} from {party} — {business}',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            _btn(
              'Save message',
              SetColors.brand,
              _saveReceiptMessage,
              loading: _savingReceiptMsg,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _saveReceiptMessage() async {
    setState(() => _savingReceiptMsg = true);
    await _handleSetting(() async {
      await PosDataService.instance.saveCompanySettings({
        'paymentReceiptMessage': _receiptMsgCtrl.text.trim(),
      });
      if (mounted) _toast('Receipt message saved');
    });
    if (mounted) setState(() => _savingReceiptMsg = false);
  }

  Future<void> _savePaymentReminder() async {
    if (_remMessageCtrl.text.trim().isEmpty) {
      _toast('Enter a reminder message.', isError: true);
      return;
    }
    setState(() => _savingReminder = true);
    await _handleSetting(() async {
      await PrintPreferenceService.instance.documents(
        AuthController.instance.session?.accessToken ?? '',
        field: 'paymentReminder',
        value: {
          'message': _remMessageCtrl.text.trim(),
          'bankName': _remBankCtrl.text.trim(),
          'accountNo': _remAccountCtrl.text.trim(),
          'accountHolder': _remHolderCtrl.text.trim(),
          'easypaisa': _remEasypaisaCtrl.text.trim(),
          'extraNote': _remNoteCtrl.text.trim(),
        },
      );
      if (mounted) _toast('Payment reminder details saved');
    });
    if (mounted) setState(() => _savingReminder = false);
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
          tag: 'Company',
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
                _btn('Save serial settings', SetColors.brand, () async {
                  await PosDataService.instance.saveCompanySettings({
                    'invoicePrefix': _invPrefixCtrl.text.trim(),
                    'invoiceNext': int.tryParse(_invNextCtrl.text.trim()) ?? 1,
                    'invoicePad': int.tryParse(_invPadCtrl.text.trim()) ?? 6,
                  });
                  _toast('Invoice serial settings saved');
                }),
                _btn('Fix empty / temp invoices', SetColors.teal, () async {
                  final queue = await LocalDb.instance.getSalesQueue();
                  final prefix = _invPrefixCtrl.text.trim();
                  var next = int.tryParse(_invNextCtrl.text.trim()) ?? 1;
                  final pad =
                      (int.tryParse(_invPadCtrl.text.trim()) ?? 6).clamp(1, 12);
                  var fixed = 0;
                  for (final s in queue) {
                    final inv = (s['invoiceNumber'] ?? '').toString();
                    if (inv.isEmpty || inv.startsWith('POS-L-')) {
                      s['invoiceNumber'] =
                          '$prefix${next.toString().padLeft(pad, '0')}';
                      next += 1;
                      fixed += 1;
                    }
                  }
                  if (fixed > 0) {
                    await LocalDb.instance.saveSalesQueue(queue);
                    _invNextCtrl.text = '$next';
                    await PosDataService.instance.saveCompanySettings({
                      'invoiceNext': next,
                    });
                  }
                  _toast(fixed > 0
                      ? 'Renumbered $fixed temp invoice(s)'
                      : 'No temp invoices to fix');
                }),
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
          'Sales use the company API directly and are excluded from sync.',
        ),
        _settingsCard(
          title: 'Wipe sales',
          tag: 'This device',
          tagColor: SetColors.orange,
          tagBg: SetColors.orangeBg,
          subtitle:
              'Clear legacy sales history on this device.',
          children: [
            _btn(
              'Wipe local sales',
              SetColors.red,
              () => _wipeDailySales(todayOnly: false),
            ),
            const SizedBox(height: 8),
            const Text(
              'The Sales page shows cloud invoices only. Clearing local data does not affect it.',
              style: TextStyle(fontSize: 12, color: SetColors.muted),
            ),
          ],
        ),
        _settingsCard(
          title: 'Local catalog',
          tag: 'This device',
          tagColor: SetColors.orange,
          tagBg: SetColors.orangeBg,
          subtitle:
              'MJ BBQ menu stays on this device. Push/Get never upload inventory or categories.',
          children: [
            _btn(
              _clearingCatalog ? 'Clearing…' : 'Clear local catalog',
              SetColors.red,
              _clearLocalCatalog,
              loading: _clearingCatalog,
            ),
          ],
        ),
        _settingsCard(
          title: 'Cloud Synchronization',
          tag: 'ERP cloud',
          tagColor: SetColors.blue,
          tagBg: SetColors.blueBg,
          subtitle:
              'Push uploads returns, accounts, shifts, stock movements and parties. Get refreshes returns, accounts, parties and the catalog.',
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
                _btn(
                  _pushing ? 'Pushing…' : '↑ Push to Cloud',
                  SetColors.teal,
                  _pushToCloud,
                  loading: _pushing,
                  enabled: !_getting && !_retrying,
                ),
                _btn(
                  _getting ? 'Getting…' : '↓ Get from Cloud',
                  SetColors.brand,
                  _getFromCloud,
                  loading: _getting,
                  enabled: !_pushing && !_retrying,
                ),
                _btn(
                  _retrying ? 'Retrying…' : '↻ Retry failed',
                  SetColors.amber,
                  () async {
                    if (_retrying || _pushing || _getting) return;
                    setState(() => _retrying = true);
                    try {
                      final pushed =
                          await PosDataService.instance.syncAllPending();
                      final pending =
                          await PosDataService.instance.getPendingSyncCount();
                      if (!mounted) return;
                      setState(() {
                        _pendingSync = pending;
                        _failedSync = pending;
                        _syncLogs.insert(0, 'Retried pending sync items.');
                      });
                      final ok = pushed && pending == 0;
                      _toast(
                        ok ? 'Sync retry completed' : 'Retry incomplete',
                        isError: !ok,
                      );
                    } finally {
                      if (mounted) setState(() => _retrying = false);
                    }
                  },
                  loading: _retrying,
                  enabled: !_pushing && !_getting,
                ),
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
              'Complete company backup (.json) — share/save the file, then restore anytime.',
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
                    '• Items · stock · categories · subcategories\n'
                    '• Customers · suppliers · customer ledger\n'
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
                _btn(
                  _backingUp ? 'Preparing backup…' : '⬇ Download backup file',
                  SetColors.teal,
                  _downloadBackup,
                  loading: _backingUp,
                  enabled: !_restoring,
                ),
                _btn(
                  _restoring
                      ? 'Restoring…'
                      : '⬆ Restore from backup file',
                  SetColors.amber,
                  _restoreBackup,
                  loading: _restoring,
                  enabled: !_backingUp,
                ),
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
                _input(_hasOauthSecret ? 'Replace saved client secret' : 'Client secret', _oauthSecretCtrl, obscure: true),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _btn('Save backup settings', SetColors.brand, () async {
                  await PosDataService.instance.saveCompanySettings({
                    'backupScheduled': _scheduledBackup,
                    'backupTime1': _backupTime1Ctrl.text.trim(),
                    'backupTime2': _backupTime2Ctrl.text.trim(),
                    'backupTime3': _backupTime3Ctrl.text.trim(),
                    'oauthClientId': _oauthIdCtrl.text.trim(),
                    if (_oauthSecretCtrl.text.trim().isNotEmpty) 'oauthClientSecret': _oauthSecretCtrl.text.trim(),
                  });
                  if (!mounted) return;
                  if (_oauthSecretCtrl.text.trim().isNotEmpty) {
                    _oauthSecretCtrl.clear();
                    setState(() => _hasOauthSecret = true);
                  }
                  _toast('Backup settings saved');
                }),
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
              isExpanded: true,
              initialValue:
                  _selectedDriveBackup.isEmpty ? null : _selectedDriveBackup,
              hint: const Text('Select a backup', maxLines: 1, overflow: TextOverflow.ellipsis),
              decoration: _deco(),
              items: [
                for (final b in _driveBackups)
                  DropdownMenuItem(value: b, child: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis)),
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
      child: Row(children: [
        Icon(_sections.firstWhere((s) => s.key == _section).icon, color: SetColors.brand, size: 22),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
          Text(title,style: const TextStyle(fontSize: 17,fontWeight:FontWeight.w700,color:SetColors.ink)),
          const SizedBox(height:3),
          Text(subtitle,style:const TextStyle(fontSize:13,color:SetColors.ink)),
        ])),
      ]),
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
      decoration: PosSectionPage.panel,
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
          Material(
            type: MaterialType.transparency,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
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

  Widget _btn(
    String label,
    Color bg,
    FutureOr<void> Function() onPressed, {
    bool loading = false,
    bool enabled = true,
  }) {
    final canTap = enabled && !loading;
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: canTap ? ()=>_handleSetting(onPressed) : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.white,
          disabledBackgroundColor: bg.withValues(alpha: 0.55),
          disabledForegroundColor: Colors.white70,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle:
              const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          minimumSize: const Size(0, 44),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        ),
        child: loading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(label)),
                ],
              )
            : Text(label,textAlign: TextAlign.center),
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
