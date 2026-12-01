import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop sell + Flutter POS shell ──────────────
class SuppColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF10B981);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
}

// ── Model ─────────────────────────────────────────────────────────────
class PosSupplier {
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

final _suppliers = <PosSupplier>[
  PosSupplier(
    id: 's1',
    name: 'ABC Textiles',
    companyName: 'ABC Textiles (Pvt) Ltd',
    code: 'SUP-001',
    contactPerson: 'Usman Ali',
    department: 'Sales',
    phone: '0300 4455667',
    email: 'usman@abctextiles.pk',
    address: 'Plot 14, Ferozepur Road',
    city: 'Lahore',
    country: 'Pakistan',
    industry: 'Textile',
    businessType: 'Private Limited',
    paymentTerms: 'Net 30',
  ),
  PosSupplier(
    id: 's2',
    name: 'Metro Distribution',
    companyName: 'Metro Distribution Co.',
    code: 'SUP-002',
    contactPerson: 'Hina Shah',
    department: 'Procurement',
    phone: '0321 8899001',
    email: 'hina@metrodist.com',
    address: '45-B, Main Boulevard',
    city: 'Karachi',
    country: 'Pakistan',
    industry: 'FMCG Distribution',
    businessType: 'Sole Proprietorship',
    paymentTerms: 'Net 15',
  ),
  PosSupplier(
    id: 's3',
    name: 'TechSource',
    companyName: 'TechSource Solutions',
    code: 'SUP-003',
    contactPerson: 'Kamran Riaz',
    phone: '0345 2233445',
    email: 'kamran@techsource.pk',
    city: 'Islamabad',
    country: 'Pakistan',
    industry: 'Electronics',
    businessType: 'Partnership',
    paymentTerms: 'Advance',
    syncStatus: 'PENDING',
  ),
  PosSupplier(
    id: 's4',
    name: 'Fresh Foods Ltd',
    companyName: 'Fresh Foods Limited',
    code: 'SUP-004',
    contactPerson: 'Nadia Khan',
    department: 'Exports',
    phone: '0312 7778899',
    email: 'sales@freshfoods.pk',
    address: 'Street 8, Export Zone',
    city: 'Faisalabad',
    country: 'Pakistan',
    industry: 'Food & Beverage',
    businessType: 'Public Limited',
    paymentTerms: 'Net 45',
  ),
  PosSupplier(
    id: 's5',
    name: 'Old Town Packaging',
    companyName: 'Old Town Packaging',
    code: 'SUP-005',
    phone: '0333 1010101',
    email: 'info@oldtownpack.pk',
    city: 'Multan',
    country: 'Pakistan',
    industry: 'Packaging',
    businessType: 'Sole Proprietorship',
    paymentTerms: 'Cash',
    status: 'inactive',
    syncStatus: 'LOCAL',
  ),
];

// ── Suppliers Screen ──────────────────────────────────────────────────
class SuppliersScreen extends StatefulWidget {
  final bool embedded;
  const SuppliersScreen({super.key, this.embedded = true});

  @override
  State<SuppliersScreen> createState() => _SuppliersScreenState();
}

class _SuppliersScreenState extends State<SuppliersScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _filter = 'all'; // all | active | inactive

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    final rows =
        await PosDataService.instance.loadSuppliers(forceRefresh: true);
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _suppliers
        ..clear()
        ..addAll(rows.map((s) => PosSupplier(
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
            )));
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PosSupplier> get _visible {
    return _suppliers.where((r) {
      final status = r.status == 'inactive' ? 'inactive' : 'active';
      if (_filter != 'all' && status != _filter) return false;
      if (_search.isEmpty) return true;
      final hay = [
        r.name,
        r.companyName,
        r.phone,
        r.email,
        r.city,
        r.code,
        r.contactPerson,
      ].join(' ').toLowerCase();
      return hay.contains(_search);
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

  // ── Build ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final body = _wide ? _tabletBody() : _mobileBody();
    if (widget.embedded) {
      return ColoredBox(color: SuppColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: SuppColors.bg,
      appBar: AppBar(
        backgroundColor: SuppColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Suppliers'),
      ),
      body: body,
    );
  }

  Widget _tabletBody() {
    return Column(
      children: [
        _toolbar(),
        Expanded(child: _list()),
      ],
    );
  }

  Widget _mobileBody() {
    return Column(
      children: [
        _toolbar(),
        Expanded(child: _list()),
      ],
    );
  }

  // ── Toolbar ─────────────────────────────────────────────────────────
  Widget _toolbar() {
    final active = _suppliers.where((r) => r.status != 'inactive').length;
    final inactive = _suppliers.length - active;
    final pending = _suppliers.where((r) => r.syncStatus != 'SYNCED').length;
    final kpis = [
      ('Total Suppliers', '${_suppliers.length}', SuppColors.brand),
      ('Active', '$active', SuppColors.green),
      ('Inactive', '$inactive', SuppColors.red),
      ('Pending sync', '$pending', SuppColors.orange),
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Suppliers',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: SuppColors.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: () => _openSupplierForm(null),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Supplier'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SuppColors.brand,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) {
              final cols = c.maxWidth >= 700 ? 4 : 2;
              const gap = 10.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final k in kpis)
                    SizedBox(
                      width: w,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: SuppColors.bg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: SuppColors.line),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              k.$1,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: SuppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              k.$2,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: k.$3,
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
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            decoration: _fieldDeco(
              hint: 'Search name, company, phone, email, city...',
              icon: Icons.search_rounded,
            ),
            onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            children: [
              _filterChip('All', 'all'),
              _filterChip('Active', 'active'),
              _filterChip('Inactive', 'inactive'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final active = _filter == value;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: SuppColors.brand,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: active ? Colors.white : SuppColors.ink,
      ),
      visualDensity: VisualDensity.compact,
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
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _supplierTile(rows[i]),
    );
  }

  Widget _supplierTile(PosSupplier s) {
    final active = s.status != 'inactive';
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openSupplierDetail(s),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: SuppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SuppColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? SuppColors.brand.withValues(alpha: 0.12)
                    : SuppColors.muted.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                s.name.isNotEmpty ? s.name[0].toUpperCase() : '?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: active ? SuppColors.brand : SuppColors.muted,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: SuppColors.ink,
                          ),
                        ),
                      ),
                      if (s.syncStatus != 'SYNCED') ...[
                        const SizedBox(width: 6),
                        _syncBadge(s.syncStatus),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      s.code,
                      s.contactPerson,
                    ].where((v) => v.isNotEmpty).join(' · '),
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: SuppColors.muted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 10,
                    runSpacing: 4,
                    children: [
                      if (s.companyName.isNotEmpty)
                        _contactLine(Icons.business_rounded, s.companyName),
                      if (s.phone.isNotEmpty)
                        _contactLine(Icons.phone_outlined, s.phone),
                      if (s.city.isNotEmpty)
                        _contactLine(Icons.location_on_outlined, s.city),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _statusBadge(active ? 'Active' : 'Inactive', active),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _iconBtn(
                      Icons.visibility_outlined,
                      () => _openSupplierDetail(s),
                      SuppColors.brand,
                    ),
                    _iconBtn(
                      Icons.edit_outlined,
                      () => _openSupplierForm(s),
                      SuppColors.ink,
                    ),
                    _iconBtn(
                      Icons.delete_outline_rounded,
                      () => _delete(s),
                      SuppColors.red,
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _contactLine(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: SuppColors.muted),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11.5, color: SuppColors.muted),
          ),
        ),
      ],
    );
  }

  Widget _syncBadge(String status) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: SuppColors.orange.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: SuppColors.orange,
        ),
      ),
    );
  }

  Widget _statusBadge(String label, bool active) {
    final color = active ? SuppColors.green : SuppColors.muted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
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

  Widget _iconBtn(IconData icon, VoidCallback onTap, Color color) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: SizedBox(
        width: 32,
        height: 32,
        child: Icon(icon, size: 17, color: color),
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
                          color: SuppColors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isEdit ? 'Edit Supplier' : 'Add New Supplier',
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 14),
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
                      Text(
                        error!,
                        style: const TextStyle(
                          color: SuppColors.red,
                          fontSize: 12.5,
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
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: const Text('Cancel'),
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
                              });
                              Navigator.pop(ctx);
                              _toast(
                                isEdit
                                    ? 'Supplier updated — will upload on Sync'
                                    : 'Supplier saved — will upload on Sync',
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: SuppColors.brand,
                              foregroundColor: Colors.white,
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
      fillColor: SuppColors.bg,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.brand),
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: SuppColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: SuppColors.muted),
      filled: true,
      fillColor: SuppColors.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SuppColors.brand),
      ),
    );
  }
}
