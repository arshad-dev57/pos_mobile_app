import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/price_list_export_service.dart';
import 'package:bisonstechs_pos_mobile/services/whatsapp_share_service.dart';
import 'package:bisonstechs_pos_mobile/widgets/whatsapp_share_sheet.dart';
import 'package:flutter/material.dart';

class PriceColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const wa = Color(0xFF128C7E);
}

String _pkr(double v) => 'PKR ${v.toStringAsFixed(2)}';

class PriceListScreen extends StatefulWidget {
  final bool embedded;
  const PriceListScreen({super.key, this.embedded = true});

  @override
  State<PriceListScreen> createState() => _PriceListScreenState();
}

class _PriceListScreenState extends State<PriceListScreen> {
  final _searchCtrl = TextEditingController();
  final Set<String> _selected = {};
  List<PriceListItem> _items = const [];
  List<Map<String, dynamic>> _categories = const [];
  String _search = '';
  String _categoryId = 'all';
  bool _loading = true;
  bool _whatsAppOn = false;
  int _page = 1;
  static const _pageSize = 50;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<List<Map<String, dynamic>>> _loadAllProducts() async {
    final out = <Map<String, dynamic>>[];
    var offset = 0;
    const limit = 400;
    while (true) {
      final batch = await PosDataService.instance.loadProducts(
        limit: limit,
        offset: offset,
      );
      out.addAll(batch);
      if (batch.length < limit) break;
      offset += batch.length;
    }
    return out;
  }

  String _categoryName(
    Map<String, dynamic> product,
    Map<String, String> names,
  ) {
    final subId =
        (product['subcategoryId'] ?? product['subCategoryId'] ?? '').toString();
    final catId = (product['categoryId'] ?? product['category'] ?? '').toString();
    final named = (product['subcategoryName'] ??
            product['categoryName'] ??
            names[subId] ??
            names[catId] ??
            '')
        .toString()
        .trim();
    return named.isEmpty ? 'Uncategorized' : named;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final products = await _loadAllProducts();
      final cats = await PosDataService.instance.loadCategories();
      final names = <String, String>{
        for (final c in cats)
          (c['id'] ?? '').toString(): (c['name'] ?? '').toString(),
      };
      final items = products.map((p) {
        final id = (p['id'] ?? p['_id'] ?? '').toString();
        return PriceListItem(
          id: id,
          name: (p['name'] ?? 'Item').toString(),
          sku: (p['sku'] ?? '').toString(),
          barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
          category: _categoryName(p, names),
          categoryId: (p['categoryId'] ?? p['category'] ?? '').toString().trim(),
          subcategoryId:
              (p['subcategoryId'] ?? p['subCategoryId'] ?? '').toString().trim(),
          unit: (p['salesUnitName'] ??
                  p['salesUnit'] ??
                  p['stockUnitName'] ??
                  p['stockUnit'] ??
                  'Pcs')
              .toString(),
          sellingPrice: double.tryParse(
                '${p['sellingPrice'] ?? p['price'] ?? p['selling_price'] ?? 0}',
              ) ??
              0,
        );
      }).where((p) => p.id.isNotEmpty).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final wa = await WhatsAppShareService.instance.isEnabled();
      if (!mounted) return;
      setState(() {
        _items = items;
        _categories = cats;
        _whatsAppOn = wa;
        _selected.removeWhere((id) => items.every((p) => p.id != id));
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Could not load price list: $err');
    }
  }

  bool _isUncategorized(PriceListItem p) =>
      p.categoryId.isEmpty &&
      p.subcategoryId.isEmpty &&
      (p.category.isEmpty || p.category == 'Uncategorized');

  bool _matchesCategory(PriceListItem p) {
    if (_categoryId == 'all') return true;
    if (_categoryId == 'uncategorized') return _isUncategorized(p);
    if (_categoryId.startsWith('name:')) {
      return p.category == _categoryId.substring(5);
    }

    final wantedIds = <String>{_categoryId};
    final wantedNames = <String>{};
    Map<String, dynamic>? selected;
    for (final c in _categories) {
      if ((c['id'] ?? '').toString() == _categoryId) {
        selected = c;
        break;
      }
    }
    final selectedName = (selected?['name'] ?? '').toString().trim();
    if (selectedName.isNotEmpty) wantedNames.add(selectedName.toLowerCase());
    final parentId =
        (selected?['parentId'] ?? selected?['categoryId'] ?? '').toString().trim();
    if (parentId.isEmpty) {
      for (final c in _categories) {
        final childParent =
            (c['parentId'] ?? c['categoryId'] ?? '').toString().trim();
        if (childParent != _categoryId) continue;
        final childId = (c['id'] ?? '').toString().trim();
        final childName = (c['name'] ?? '').toString().trim();
        if (childId.isNotEmpty) wantedIds.add(childId);
        if (childName.isNotEmpty) wantedNames.add(childName.toLowerCase());
      }
    }

    if (wantedIds.contains(p.categoryId) || wantedIds.contains(p.subcategoryId)) {
      return true;
    }
    return wantedNames.contains(p.category.toLowerCase());
  }

  List<PriceListItem> get _filtered {
    final q = _search.trim().toLowerCase();
    return _items.where((p) {
      if (!_matchesCategory(p)) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.barcode.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  List<PriceListItem> get _selectedRows =>
      _items.where((p) => _selected.contains(p.id)).toList();

  List<PriceListItem>? _requireSelection() {
    final rows = _selectedRows;
    if (rows.isEmpty) {
      _toast('Select items first');
      return null;
    }
    return rows;
  }

  Future<void> _printSelected() async {
    final rows = _requireSelection();
    if (rows == null) return;
    await PriceListExportService.instance.printA4(
      companyName: WhatsAppShareService.instance.companyName(),
      items: rows,
    );
  }

  Future<void> _excelSelected({bool share = true}) async {
    final rows = _requireSelection();
    if (rows == null) return;
    await PriceListExportService.instance.exportExcel(items: rows, share: share);
    _toast('Excel exported · ${rows.length} item(s)');
  }

  Future<void> _whatsAppSelected() async {
    final rows = _requireSelection();
    if (rows == null) return;
    final company = WhatsAppShareService.instance.companyName();
    var message = '$company Price List\n${rows.map((p) => '${p.name} · ${p.category} · ${_pkr(p.sellingPrice)}').join('\n')}';
    var note = 'WhatsApp chat will open with this price list. Excel file will be shared so you can attach it.';
    if (message.length > 3500) {
      message =
          '$company Price List\n${rows.length} item(s).\nExcel file will be shared — attach it in WhatsApp.';
      note = 'List is long, so Excel will be shared and WhatsApp will open with a short message.';
    }
    await showWhatsAppShareSheet(
      context: context,
      title: 'Send price list on WhatsApp',
      message: message,
      note: note,
      beforeSend: () => PriceListExportService.instance.exportExcel(
        items: rows,
        share: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    final pages = (filtered.length / _pageSize).ceil().clamp(1, 9999);
    final page = _page.clamp(1, pages);
    final start = (page - 1) * _pageSize;
    final end = (start + _pageSize).clamp(0, filtered.length);
    final pageRows = filtered.sublist(start, end);
    final allSelected =
        filtered.isNotEmpty && filtered.every((p) => _selected.contains(p.id));

    final parents = _categories
        .where((c) => (c['parentId'] ?? '').toString().trim().isEmpty)
        .toList();
    final derivedNames = parents.isEmpty
        ? (_items
            .map((p) => p.category)
            .where((c) => c != 'Uncategorized')
            .toSet()
            .toList()
          ..sort())
        : const <String>[];

    final content = ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Price list  ${_items.length}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const Text(
                    'Customer selling prices by category',
                    style: TextStyle(fontSize: 12.5, color: PriceColors.muted),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const Key('price-list-print'),
              onPressed: _printSelected,
              icon: const Icon(Icons.print_rounded, size: 18),
              label: const Text('Print'),
            ),
            OutlinedButton.icon(
              key: const Key('price-list-excel'),
              onPressed: _excelSelected,
              icon: const Icon(Icons.table_view_rounded, size: 18),
              label: const Text('Excel'),
            ),
            if (_whatsAppOn)
              FilledButton.icon(
                key: const Key('price-list-whatsapp'),
                style: FilledButton.styleFrom(backgroundColor: PriceColors.wa),
                onPressed: _whatsAppSelected,
                icon: const Icon(Icons.chat_rounded, size: 18),
                label: const Text('WhatsApp'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _searchCtrl,
          decoration: const InputDecoration(
            hintText: 'Search name, SKU, barcode, category…',
            prefixIcon: Icon(Icons.search_rounded),
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() {
            _search = v;
            _page = 1;
          }),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          key: ValueKey(_categoryId),
          initialValue: _categoryId,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
          ),
          items: [
            const DropdownMenuItem(value: 'all', child: Text('All categories')),
            const DropdownMenuItem(
              value: 'uncategorized',
              child: Text('Uncategorized'),
            ),
            for (final c in parents)
              if ((c['id'] ?? '').toString().trim().isNotEmpty) ...[
                DropdownMenuItem(
                  value: (c['id'] ?? '').toString(),
                  child: Text((c['name'] ?? '').toString()),
                ),
                for (final sub in _categories.where((s) =>
                    (s['parentId'] ?? s['categoryId'] ?? '').toString() ==
                        (c['id'] ?? '').toString() &&
                    (s['id'] ?? '').toString().trim().isNotEmpty))
                  DropdownMenuItem(
                    value: (sub['id'] ?? '').toString(),
                    child: Text(
                      '  ${(c['name'] ?? '')} / ${(sub['name'] ?? '')}',
                    ),
                  ),
              ],
            for (final name in derivedNames)
              DropdownMenuItem(value: 'name:$name', child: Text(name)),
          ],
          onChanged: (v) => setState(() {
            _categoryId = v ?? 'all';
            _page = 1;
          }),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Checkbox(
              key: const Key('price-list-select-all'),
              value: allSelected,
              onChanged: filtered.isEmpty
                  ? null
                  : (v) => setState(() {
                        if (v == true) {
                          _selected.addAll(filtered.map((p) => p.id));
                        } else {
                          for (final p in filtered) {
                            _selected.remove(p.id);
                          }
                        }
                      }),
            ),
            const Text('Select all', style: TextStyle(fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(
              onPressed: () => setState(_selected.clear),
              child: const Text('Clear'),
            ),
            Text(
              'Selected: ${_selected.length}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (pageRows.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 36),
            child: Center(child: Text('No items found.')),
          )
        else
          ...pageRows.map((p) {
            final checked = _selected.contains(p.id);
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: CheckboxListTile(
                value: checked,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(p.id);
                  } else {
                    _selected.remove(p.id);
                  }
                }),
                title: Text(
                  p.name,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${p.sku.isEmpty ? '—' : p.sku} · ${p.category} · ${p.unit}',
                ),
                secondary: Text(
                  _pkr(p.sellingPrice),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            );
          }),
        if (filtered.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Showing ${start + 1} to $end of ${filtered.length}'),
              const Spacer(),
              TextButton(
                onPressed: page <= 1 ? null : () => setState(() => _page = page - 1),
                child: const Text('Previous'),
              ),
              Text('Page $page / $pages'),
              TextButton(
                onPressed:
                    page >= pages ? null : () => setState(() => _page = page + 1),
                child: const Text('Next'),
              ),
            ],
          ),
        ],
      ],
    );

    if (widget.embedded) {
      return ColoredBox(color: PriceColors.bg, child: content);
    }
    return Scaffold(
      backgroundColor: PriceColors.bg,
      appBar: AppBar(title: const Text('Price list')),
      body: content,
    );
  }
}
