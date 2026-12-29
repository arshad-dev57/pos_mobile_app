import 'party_ledger_screen.dart';
import '../core/utils/party_search.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class SuppColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const green = Color(0xFF22C55E);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
  static const pillBg = Color(0xFFF1F1F4);
  static const pastelPalette = [
    Color(0xFFBCE3F7),
    Color(0xFFFDF196),
    Color(0xFFC9F2A8),
    Color(0xFFC5B9F5),
    Color(0xFFF9B994),
  ];
}

// ── Model ─────────────────────────────────────────────────────────────
class PosSupplier {
  final List<Object?> extraSearchFields;
  final List<Object?> extraPhones;
  String id;
  String name;
  String companyName;
  String code;
  String status; // active | inactive
  String contactPerson;
  String department;
  String phone;
  String email;
  String address;
  String city;
  String country;
  String industry;
  String businessType;
  String paymentTerms;
  String syncStatus; // SYNCED | PENDING | LOCAL

  PosSupplier({
    this.extraSearchFields = const [],
    this.extraPhones = const [],
    required this.id,
    required this.name,
    this.companyName = '',
    this.code = '',
    this.status = 'active',
    this.contactPerson = '',
    this.department = '',
    this.phone = '',
    this.email = '',
    this.address = '',
    this.city = '',
    this.country = 'Pakistan',
    this.industry = '',
    this.businessType = '',
    this.paymentTerms = 'Net 30',
    this.syncStatus = 'SYNCED',
  });
}

final _suppliers = <PosSupplier>[];

// ── Suppliers Screen ──────────────────────────────────────────────────
class SuppliersScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const SuppliersScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all'; // all | active | inactive
  bool _searching = false;

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);
  static const _filters = {
    'all': 'All',
    'active': 'Active',
    'inactive': 'Inactive',
  };

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    final rows = await PosDataService.instance.loadSuppliers();
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _suppliers
        ..clear()
        ..addAll(
          rows.map(
            (s) => PosSupplier(
              extraSearchFields: [s['taxId'], s['supplierNumber']],
              extraPhones: [s['mobile'], s['alternatePhone']],
              id: (s['id'] ?? s['_id'] ?? '').toString(),
              name: (s['name'] ?? 'Supplier').toString(),
              companyName: (s['companyName'] ?? '').toString(),
              code: (s['code'] ?? '').toString(),
              status: (s['status'] ?? 'active').toString(),
              contactPerson: (s['contactPerson'] ?? '').toString(),
              department: (s['department'] ?? '').toString(),
              phone: (s['phone'] ?? '').toString(),
              email: (s['email'] ?? '').toString(),
              address: (s['address'] ?? '').toString(),
              city: (s['city'] ?? '').toString(),
              country: (s['country'] ?? 'Pakistan').toString(),
              industry: (s['industry'] ?? '').toString(),
              businessType: (s['businessType'] ?? '').toString(),
              paymentTerms: (s['paymentTerms'] ?? 'Net 30').toString(),
            ),
          ),
        );
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PosSupplier> get _visible {
    final search = PartySearch(_search);
    return _suppliers.where((r) {
      final status = r.status == 'inactive' ? 'inactive' : 'active';
      if (_filter != 'all' && status != _filter) return false;
      if (_search.isEmpty) return true;
      return search.matches([
        r.name, r.companyName, r.email, r.city, r.code, r.contactPerson,
        r.address, r.country, r.department, r.industry, r.businessType,
        ...r.extraSearchFields,
      ], phones: [r.phone, ...r.extraPhones]);
    }).toList();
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

  int get _activeCount =>
      _suppliers.where((r) => r.status != 'inactive').length;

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

  Future<void> _chooseFilter() async {
    FocusScope.of(context).unfocus();
    final inactive = _suppliers.length - _activeCount;
    final counts = {
      'all': _suppliers.length,
      'active': _activeCount,
      'inactive': inactive,
    };
    final choice = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Status filter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              for (final e in _filters.entries)
                ListTile(
                  selected: e.key == _filter,
                  selectedColor: _blue,
                  leading: Icon(
                    e.key == _filter
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(e.value),
                  trailing: Text('${counts[e.key] ?? 0}'),
                  onTap: () => Navigator.pop(ctx, e.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _filter) return;
    setState(() => _filter = choice);
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    Widget total(String label, int value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _hint, fontSize: 12)),
        Text(
          '$value',
          style: const TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _ink,
        titleSpacing: 0,
        centerTitle: false,
        leading: BackButton(onPressed: widget.onBack),
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                onChanged: (v) =>
                    setState(() => _search = v.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Name, phone, code or city',
                  hintStyle: TextStyle(fontSize: 14),
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Suppliers',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close : Icons.search, color: _hint),
            onPressed: () {
              if (_searching) {
                _searchCtrl.clear();
                _search = '';
              }
              setState(() => _searching = !_searching);
            },
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: () => _openSupplierForm(null),
              icon: const Icon(Icons.add),
              label: const Text(
                'Add Supplier',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
              child: _panel(
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 7,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      total('Total Suppliers', _suppliers.length),
                      total('Active', _activeCount),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xffedf6ff),
                          foregroundColor: _blue,
                          minimumSize: const Size(0, 32),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: _chooseFilter,
                        icon: const Icon(Icons.tune, size: 16),
                        label: Text(
                          _filter == 'all' ? 'Status' : _filters[_filter]!,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(child: _list()),
          ],
        ),
      ),
    );
  }

  // ── List ────────────────────────────────────────────────────────────
  Widget _list() {
    final rows = _visible;
    if (rows.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.local_shipping_outlined,
                size: 48,
                color: SuppColors.line,
              ),
              const SizedBox(height: 10),
              Text(
                _suppliers.isEmpty
                    ? 'No suppliers yet. Add Supplier ya cloud Pull use karein.'
                    : 'No suppliers match this filter.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: SuppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadSuppliers,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 11),
        itemBuilder: (_, i) => _supplierTile(rows[i]),
      ),
    );
  }

  Widget _supplierTile(PosSupplier s) {
    final active = s.status != 'inactive';
    const detail = TextStyle(fontSize: 12, color: _hint);
    final subtitle = [
      if (s.companyName.isNotEmpty) s.companyName,
      if (s.phone.isNotEmpty) s.phone,
      if (s.city.isNotEmpty) s.city,
    ].join(' · ');
    return _panel(
      InkWell(
        onTap: () => _openSupplierDetail(s),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(11, 10, 0, 0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 11),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xffedf6ff),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _blue,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            s.contactPerson.isNotEmpty
                                ? s.contactPerson
                                : (s.companyName.isNotEmpty
                                      ? s.companyName
                                      : '—'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.sizeOf(context).width * .29,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: active
                                  ? const Color(0xffd2f3ea)
                                  : const Color(0xffffe6eb),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 4,
                              ),
                              child: Text(
                                active ? 'ACTIVE' : 'INACTIVE',
                                style: TextStyle(
                                  color: active
                                      ? const Color(0xff008c69)
                                      : const Color(0xffbf3650),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          if (s.code.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                s.code,
                                style: detail,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          subtitle.isEmpty ? 'No contact details' : subtitle,
                          style: detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (s.syncStatus != 'SYNCED')
                          Text(
                            s.syncStatus,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xffa86400),
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit Supplier',
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: _hint,
                    ),
                    onPressed: () => _openSupplierForm(s),
                  ),
                  IconButton(
                    tooltip: 'Delete Supplier',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 21,
                      color: _hint,
                    ),
                    onPressed: () => _delete(s),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(String label, bool active) {
    final color = active ? const Color(0xff008c69) : const Color(0xffbf3650);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: active ? const Color(0xffd2f3ea) : const Color(0xffffe6eb),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  // ── Detail ──────────────────────────────────────────────────────────
  void _openSupplierDetail(PosSupplier s) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.85,
        child: Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 0),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Supplier Details',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => PartyLedgerScreen.open(context, 'supplier', s.id),
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Ledger'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            s.name,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: SuppColors.ink,
                            ),
                          ),
                        ),
                        _statusBadge(
                          s.status == 'inactive' ? 'Inactive' : 'Active',
                          s.status != 'inactive',
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [
                        s.companyName,
                        s.code,
                      ].where((v) => v.isNotEmpty).join(' · '),
                      style: const TextStyle(
                        fontSize: 13,
                        color: SuppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, c) {
                        final cols = c.maxWidth >= 560 ? 2 : 1;
                        final w = (c.maxWidth - (cols - 1) * 12) / cols;
                        final rows = <(String, String)>[
                          ('Supplier Name', s.name),
                          ('Company Name', s.companyName),
                          ('Code', s.code),
                          (
                            'Status',
                            s.status == 'inactive' ? 'Inactive' : 'Active',
                          ),
                          ('Contact Person', s.contactPerson),
                          ('Department', s.department),
                          ('Phone', s.phone),
                          ('Email', s.email),
                          ('Address', s.address),
                          ('City', s.city),
                          ('Country', s.country),
                          ('Industry', s.industry),
                          ('Business Type', s.businessType),
                          ('Payment Terms', s.paymentTerms),
                          ('Sync', s.syncStatus),
                        ];
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final r in rows)
                              SizedBox(
                                width: w,
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: SuppColors.bg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: SuppColors.line),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        r.$1,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: SuppColors.muted,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        r.$2.isNotEmpty ? r.$2 : '—',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: SuppColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _openSupplierForm(s);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SuppColors.brand,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Edit Supplier',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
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

  // ── Form ───────────────────────────────────────────────────────────
  Future<void> _openSupplierForm(PosSupplier? existing) async {
    final s = existing;
    final isEdit = s != null;
    final ctrls = <String, TextEditingController>{
      'name': TextEditingController(text: s?.name ?? ''),
      'companyName': TextEditingController(text: s?.companyName ?? ''),
      'code': TextEditingController(text: s?.code ?? ''),
      'contactPerson': TextEditingController(text: s?.contactPerson ?? ''),
      'department': TextEditingController(text: s?.department ?? ''),
      'phone': TextEditingController(text: s?.phone ?? ''),
      'email': TextEditingController(text: s?.email ?? ''),
      'address': TextEditingController(text: s?.address ?? ''),
      'city': TextEditingController(text: s?.city ?? ''),
      'country': TextEditingController(text: s?.country ?? 'Pakistan'),
      'industry': TextEditingController(text: s?.industry ?? ''),
      'paymentTerms': TextEditingController(text: s?.paymentTerms ?? 'Net 30'),
    };
    var status = s?.status ?? 'active';
    var businessType = s?.businessType ?? '';
    String? error;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xffdce6f2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: const Color(0xffedf6ff),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xffdce6f2)),
                          ),
                          child: const Icon(
                            Icons.local_shipping_outlined,
                            size: 19,
                            color: Color(0xff146bb5),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isEdit ? 'Edit Supplier' : 'Add New Supplier',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xff393c50),
                                ),
                              ),
                              const Text(
                                'Company, contact details, and payment terms',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xff797f95),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: Color(0xffdce6f2)),
                    ),
                    _field('Supplier Name *', ctrls['name']!),
                    _twoFields(
                      'Company Name',
                      ctrls['companyName']!,
                      'Supplier Code',
                      ctrls['code']!,
                    ),
                    _dropdownField('Status', status, [
                      'active',
                      'inactive',
                    ], (v) => setSheet(() => status = v)),
                    _twoFields(
                      'Contact Person',
                      ctrls['contactPerson']!,
                      'Department',
                      ctrls['department']!,
                    ),
                    _twoFields(
                      'Phone',
                      ctrls['phone']!,
                      'Email',
                      ctrls['email']!,
                    ),
                    _field('Address', ctrls['address']!, lines: 2),
                    _twoFields(
                      'City',
                      ctrls['city']!,
                      'Country',
                      ctrls['country']!,
                    ),
                    _twoFields(
                      'Industry',
                      ctrls['industry']!,
                      'Payment Terms',
                      ctrls['paymentTerms']!,
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Business Type',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: businessType,
                          isDense: true,
                          decoration: _boxDeco(),
                          items: const [
                            DropdownMenuItem(value: '', child: Text('Select…')),
                            DropdownMenuItem(
                              value: 'Sole Proprietorship',
                              child: Text('Sole Proprietorship'),
                            ),
                            DropdownMenuItem(
                              value: 'Partnership',
                              child: Text('Partnership'),
                            ),
                            DropdownMenuItem(
                              value: 'Private Limited',
                              child: Text('Private Limited'),
                            ),
                            DropdownMenuItem(
                              value: 'Public Limited',
                              child: Text('Public Limited'),
                            ),
                            DropdownMenuItem(value: 'LLC', child: Text('LLC')),
                          ],
                          onChanged: (v) =>
                              setSheet(() => businessType = v ?? ''),
                        ),
                      ],
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xffffebee),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(
                              0xffed1539,
                            ).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          error!,
                          style: const TextStyle(
                            color: Color(0xffed1539),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xff393c50),
                              minimumSize: const Size.fromHeight(48),
                              side: const BorderSide(color: Color(0xffdce6f2)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              final name = ctrls['name']!.text.trim();
                              if (name.isEmpty) {
                                setSheet(
                                  () => error = 'Supplier name is required',
                                );
                                return;
                              }
                              PosSupplier target;
                              if (isEdit) {
                                target = s;
                              } else {
                                target = PosSupplier(
                                  id: 's${DateTime.now().millisecondsSinceEpoch}',
                                  name: '',
                                  syncStatus: 'LOCAL',
                                );
                              }
                              setState(() {
                                target.name = name;
                                target.companyName = ctrls['companyName']!.text
                                    .trim();
                                target.code = ctrls['code']!.text.trim();
                                target.status = status;
                                target.contactPerson = ctrls['contactPerson']!
                                    .text
                                    .trim();
                                target.department = ctrls['department']!.text
                                    .trim();
                                target.phone = ctrls['phone']!.text.trim();
                                target.email = ctrls['email']!.text.trim();
                                target.address = ctrls['address']!.text.trim();
                                target.city = ctrls['city']!.text.trim();
                                target.country = ctrls['country']!.text.trim();
                                target.industry = ctrls['industry']!.text
                                    .trim();
                                target.businessType = businessType;
                                target.paymentTerms = ctrls['paymentTerms']!
                                    .text
                                    .trim();
                                if (!isEdit) _suppliers.insert(0, target);
                                PosDataService.instance.saveSupplier({
                                  'id': target.id,
                                  'name': target.name,
                                  'companyName': target.companyName,
                                  'code': target.code,
                                  'status': target.status,
                                  'contactPerson': target.contactPerson,
                                  'department': target.department,
                                  'phone': target.phone,
                                  'email': target.email,
                                  'address': target.address,
                                  'city': target.city,
                                  'country': target.country,
                                  'industry': target.industry,
                                  'businessType': target.businessType,
                                  'paymentTerms': target.paymentTerms,
                                }, isEdit: isEdit);
                              });
                              Navigator.pop(ctx);
                              _toast(
                                isEdit
                                    ? 'Supplier updated — will upload on Sync'
                                    : 'Supplier saved — will upload on Sync',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xff146bb5),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              isEdit ? 'Update Supplier' : 'Save Supplier',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _twoFields(
    String l1,
    TextEditingController c1,
    String l2,
    TextEditingController c2,
  ) {
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth < 430
          ? Column(children: [_field(l1, c1), _field(l2, c2)])
          : Row(
              children: [
                Expanded(child: _field(l1, c1)),
                const SizedBox(width: 10),
                Expanded(child: _field(l2, c2)),
              ],
            ),
    );
  }

  Widget _field(String label, TextEditingController ctrl, {int lines = 1}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextField(controller: ctrl, maxLines: lines, decoration: _boxDeco()),
        ],
      ),
    );
  }

  Widget _dropdownField(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          DropdownButtonFormField<String>(
            initialValue: value,
            isDense: true,
            decoration: _boxDeco(),
            items: [
              for (final o in options)
                DropdownMenuItem(
                  value: o,
                  child: Text(o[0].toUpperCase() + o.substring(1)),
                ),
            ],
            onChanged: (v) => onChanged(v ?? options.first),
          ),
        ],
      ),
    );
  }

  // ── Delete ─────────────────────────────────────────────────────────
  void _delete(PosSupplier s) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Delete supplier?',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Delete supplier “${s.name}”? It will be removed on the next cloud sync.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _suppliers.remove(s));
              PosDataService.instance.deleteSupplier(s.id);
              _toast('Supplier deleted locally — will sync on Push');
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: SuppColors.red),
            ),
          ),
        ],
      ),
    );
  }

  // ── Helpers ─────────────────────────────────────────────────────────
  InputDecoration _boxDeco() {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xfff7faff),
      isDense: true,
      hintStyle: const TextStyle(color: Color(0xff797f95), fontSize: 13.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xffdce6f2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xffdce6f2)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xff146bb5), width: 1.5),
      ),
    );
  }
}
