import '../widgets/party_list_tile.dart';
import 'party_ledger_screen.dart';
import '../widgets/party_selection.dart';
import 'dart:async';
import '../widgets/load_more_list.dart';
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
  final int? closing;

  PosSupplier({
    this.closing,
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


// ── Suppliers Screen ──────────────────────────────────────────────────
class SuppliersScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;
  const SuppliersScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> with PartySelection<SuppliersScreen> {
  final _suppliers=<PosSupplier>[];
  int _revision=0,_page=0;
  bool _loading=false,_more=false;
  String? _error;
  Map _kpi={};
  Timer? _debounce;
  void _changeSearch(String value) {
    _debounce?.cancel();
    setState((){_revision++;_search=value.trim();_loading=true;_more=false;_suppliers.clear();});
    _debounce=Timer(const Duration(milliseconds:220),_loadSuppliers);
  }
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all'; // all | active | inactive
  bool _searching = false, _openingLedger = false;
  String? _detailId;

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

  Future<void> _loadSuppliers({bool append=false}) async {
    if(append && (_loading || !_more)) return;
    _debounce?.cancel();
    final requested=append?_page+1:1,rev=++_revision;
    setState((){_loading=true;_error=null;if(!append){_suppliers.clear();_more=false;_kpi={};}});
    try {
    final body=await PosDataService.instance.liveSupplierPage(requested,_search,_filter);
    if (!mounted || rev!=_revision) return;
    final rows=List<Map<String,dynamic>>.from(body['data']);
    setState(() {
      _page=requested;_more=body['pagination']['hasNext']==true;_kpi=body['kpi'] ?? {};_loading=false;
      _suppliers.addAll(
          rows.map(
            (s) => PosSupplier(
              closing:s['ledgerClosingCents'] as int?,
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
    } catch(e){if(mounted && rev==_revision) setState((){_error=e.toString();_loading=false;});}
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  List<PosSupplier> get _visible {
    return _suppliers;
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
      _kpi['active'] ?? 0;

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
    final inactive = _kpi['inactive'] ?? 0;
    final counts = {
      'all': _kpi['total'] ?? 0,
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
    await _loadSuppliers();
  }

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffe5f3ff),
      appBar: pickedParties.isNotEmpty ? selectionBar(supplier:true,reload:_loadSuppliers) : AppBar(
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
                onChanged: _changeSearch,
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
                _changeSearch('');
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
                  child: Row(children: [
                    const Icon(Icons.search, color: _blue),
                    const SizedBox(width: 12),
                    Expanded(child: TextField(controller: _searchCtrl, onChanged: _changeSearch,
                      decoration: const InputDecoration(hintText: 'Search Suppliers', border: InputBorder.none))),
                    IconButton(tooltip: 'Filter suppliers', onPressed: _chooseFilter,
                      icon: const Icon(Icons.filter_alt_outlined, color: _blue)),
                  ]),
                ),
              ),
            ),
            Expanded(child: MediaQuery.sizeOf(context).width < 800 ? _list() :
              Row(children: [
                Expanded(child: _list()),
                SizedBox(width:MediaQuery.sizeOf(context).width >= 1100 ? 420 : 370,
                  child:ColoredBox(color:Colors.white,child:_tabletDetails())),
              ])),
          ],
        ),
      ),
    );
  }

  // ── List ────────────────────────────────────────────────────────────
  Widget _list() {
    final rows = _visible;
    if(rows.isEmpty && _loading) return const Center(child:CircularProgressIndicator());
    if(rows.isEmpty && _error!=null) return Center(child:TextButton(onPressed:_loadSuppliers,child:const Text('Could not load suppliers. Retry')));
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
                    ? 'No matching suppliers.'
                    : 'No suppliers match this filter.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: SuppColors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }
    return LoadMoreList(onLoadMore:_more && !_loading && _error==null?()=>_loadSuppliers(append:true):null,child:RefreshIndicator(
      onRefresh: _loadSuppliers,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
        itemCount: rows.length+(_more?1:0),
        separatorBuilder: (_, _) => const SizedBox(height: 1),
        itemBuilder: (_, i) => i<rows.length?_supplierTile(rows[i]):TextButton(onPressed:_loading?null:()=>_loadSuppliers(append:true),child:Text(_loading?'Loading…':_error==null?'Load more suppliers':'Retry loading suppliers')),
      ),
    ));
  }

  Widget _supplierTile(PosSupplier s) {
    return PartyListTile(
      name: s.name,
      subtitle: [s.phone, s.contactPerson, s.companyName, s.code].firstWhere((v) => v.isNotEmpty, orElse: () => ''),
      receivable: s.closing == null ? null : -s.closing! / 100,
      selecting: pickedParties.isNotEmpty,
      selected: pickedParties.containsKey(s.id),
      detailsLabel: 'Supplier details',
      onDetails: () => _openSupplierDetail(s),
      onLongPress: () => toggleParty(s.id, s.name),
      onTap: () async {
        if (pickedParties.isNotEmpty) { toggleParty(s.id, s.name); return; }
        if (_openingLedger) return;
        _openingLedger = true;
        try {
          await PartyLedgerScreen.open(context, 'supplier', s.id);
          if (mounted) await _loadSuppliers();
        } finally { _openingLedger = false; }
      },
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
  Widget _tabletDetails() {
    final s = _suppliers.where((v) => v.id == _detailId).firstOrNull;
    if (s == null) return const Center(child: Text('Select a supplier to see their account'));
    return _detailsBody(s, () => setState(() => _detailId = null));
  }

  void _openSupplierDetail(PosSupplier s) {
    if (MediaQuery.sizeOf(context).width >= 800) {
      setState(() => _detailId = s.id);
      return;
    }
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.85,
        child: _detailsBody(s, () => Navigator.pop(ctx)),
      ),
    );
  }

  Widget _detailsBody(PosSupplier s, VoidCallback close) => Container(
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
                      onPressed: close,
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
                          close();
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
        );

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
    bool saving=false;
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
                            onPressed: saving?null:() async {
                              final name = ctrls['name']!.text.trim();
                              if (name.isEmpty) {
                                setSheet(
                                  () => error = 'Supplier name is required',
                                );
                                return;
                              }
                              setSheet(()=>saving=true);
                              try {
                                final result=await PosDataService.instance.saveSupplier({
                                  if(isEdit)'id':s.id,
                                  for(final e in ctrls.entries)e.key:e.value.text.trim(),
                                  'status':status,'businessType':businessType,
                                },isEdit:isEdit);
                                if(!ctx.mounted) return;
                                if(!result.success) throw StateError(result.message);
                                Navigator.pop(ctx);
                                if(mounted){_toast(result.message.isEmpty?'Supplier saved':result.message);await _loadSuppliers();}
                              } catch(e){if(ctx.mounted)setSheet((){saving=false;error='$e';});}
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
