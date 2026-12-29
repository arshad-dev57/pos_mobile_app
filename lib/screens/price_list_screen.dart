import '../core/database/local_db.dart';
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
  final VoidCallback? onBack;
  const PriceListScreen({super.key, this.embedded = true, this.onBack});

  @override
  State<PriceListScreen> createState() => _PriceListScreenState();
}

class _PriceListScreenState extends State<PriceListScreen> {
  final _searchCtrl = TextEditingController();
  final Set<String> _selected = {};
  static const _listFile = 'price_list_ids.json';
  List<PriceListItem> _catalog = const [];
  List<PriceListItem> _items = const [];
  String? _company;
  List<Map<String, dynamic>> _categories = const [];
  String _search = '';
  String _categoryId = 'all';
  bool _loading = true;
  bool _whatsAppOn = false;
  bool _searching = false;
  int _page = 1;
  static const _pageSize = 50;

  static const _ink = Color(0xff393c50),
      _hint = Color(0xff797f95),
      _blue = Color(0xff146bb5);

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
    final out = <String, Map<String, dynamic>>{};
    var offset = 0;
    const limit = 400;
    while (true) {
      final batch = await PosDataService.instance.loadProducts(
        activeOnly: true,
        limit: limit,
        offset: offset,
      );
      final before = out.length;
      for (final row in batch) {
        final id = (row['id'] ?? row['_id'] ?? '').toString();
        if (id.isNotEmpty) out[id] = row;
      }
      if (batch.length < limit || out.length == before) break;
      offset += batch.length;
    }
    return out.values.toList();
  }

  String _categoryName(
    Map<String, dynamic> product,
    Map<String, String> names,
  ) {
    final subId = (product['subcategoryId'] ?? product['subCategoryId'] ?? '')
        .toString();
    final catId = (product['categoryId'] ?? product['category'] ?? '')
        .toString();
    final named =
        (product['subcategoryName'] ??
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
      final db = LocalDb.instance;
      final company = db.activeCompanyId;
      final ids = (await db.readJson<List>(_listFile, const [])).toSet();
      final products = await _loadAllProducts();
      final cats = await PosDataService.instance.loadCategories();
      final names = <String, String>{
        for (final c in cats)
          (c['id'] ?? '').toString(): (c['name'] ?? '').toString(),
      };
      final items =
          products
              .map((p) {
                final id = (p['id'] ?? p['_id'] ?? '').toString();
                return PriceListItem(
                  id: id,
                  name: (p['name'] ?? 'Item').toString(),
                  sku: (p['sku'] ?? '').toString(),
                  barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '')
                      .toString(),
                  category: _categoryName(p, names),
                  categoryId: (p['categoryId'] ?? p['category'] ?? '')
                      .toString()
                      .trim(),
                  subcategoryId:
                      (p['subcategoryId'] ?? p['subCategoryId'] ?? '')
                          .toString()
                          .trim(),
                  unit:
                      (p['salesUnitName'] ??
                              p['salesUnit'] ??
                              p['stockUnitName'] ??
                              p['stockUnit'] ??
                              'Pcs')
                          .toString(),
                  sellingPrice:
                      double.tryParse(
                        '${p['sellingPrice'] ?? p['price'] ?? p['selling_price'] ?? 0}',
                      ) ??
                      0,
                );
              })
              .where((p) => p.id.isNotEmpty)
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      final wa = await WhatsAppShareService.instance.isEnabled();
      if (!mounted) return;
      setState(() {
        _company = company;
        _catalog = items;
        _items = items.where((item) => ids.contains(item.id)).toList();
        _categories = cats;
        _whatsAppOn = wa;
        _selected.retainAll(_items.map((p) => p.id));
        _loading = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Could not load price list: $err');
    }
  }

  Future<void> _editList() async {
    final ids = _items.map((item) => item.id).toSet();
    var query = '';
    final save = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, update) {
            final rows = _catalog
                .where((p) => _matchesSearch(p, query))
                .toList();
            return Scaffold(
              appBar: AppBar(title: const Text('Add Items')),
              body: SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Name, SKU, barcode or category',
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) =>
                            update(() => query = v.trim().toLowerCase()),
                      ),
                    ),
                    const Text('Uncheck an item to remove it from Prices.'),
                    Expanded(
                      child: rows.isEmpty
                          ? Center(
                              child: Text(
                                _catalog.isEmpty
                                    ? 'No products in your catalog.'
                                    : 'No matching items.',
                              ),
                            )
                          : ListView.builder(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              itemCount: rows.length,
                              itemBuilder: (_, i) {
                                final p = rows[i];
                                return CheckboxListTile(
                                  key: ValueKey(p.id),
                                  activeColor: _blue,
                                  title: Text(p.name),
                                  subtitle: Text(
                                    [
                                      if (p.sku.isNotEmpty) p.sku,
                                      '${_pkr(p.sellingPrice)} / ${p.unit}',
                                    ].join(' · '),
                                  ),
                                  value: ids.contains(p.id),
                                  onChanged: (checked) => update(() {
                                    if (checked == true) {
                                      ids.add(p.id);
                                    } else {
                                      ids.remove(p.id);
                                    }
                                  }),
                                );
                              },
                            ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _blue,
                          minimumSize: const Size.fromHeight(48),
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: Text('Save list (${ids.length})'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    if (!mounted || save != true) return;
    final db = LocalDb.instance;
    if (_company != db.activeCompanyId) return _load();
    setState(() => _loading = true);
    try {
      await db.writeJson(_listFile, ids.toList());
      final saved = await db.readJson<List>(_listFile, const []);
      if (!mounted) return;
      if (saved.length != ids.length || !ids.containsAll(saved)) {
        _toast('Could not save the price list.');
        return;
      }
      setState(() {
        _items = _catalog.where((p) => ids.contains(p.id)).toList();
        _selected.retainAll(ids);
        _page = 1;
        _categoryId = 'all';
        _searchCtrl.clear();
        _search = '';
        _searching = false;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _matchesSearch(PriceListItem p, String q) =>
      q.isEmpty ||
      p.name.toLowerCase().contains(q) ||
      p.sku.toLowerCase().contains(q) ||
      p.barcode.toLowerCase().contains(q) ||
      p.category.toLowerCase().contains(q);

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
    final parentId = (selected?['parentId'] ?? selected?['categoryId'] ?? '')
        .toString()
        .trim();
    if (parentId.isEmpty) {
      for (final c in _categories) {
        final childParent = (c['parentId'] ?? c['categoryId'] ?? '')
            .toString()
            .trim();
        if (childParent != _categoryId) continue;
        final childId = (c['id'] ?? '').toString().trim();
        final childName = (c['name'] ?? '').toString().trim();
        if (childId.isNotEmpty) wantedIds.add(childId);
        if (childName.isNotEmpty) wantedNames.add(childName.toLowerCase());
      }
    }

    if (wantedIds.contains(p.categoryId) ||
        wantedIds.contains(p.subcategoryId)) {
      return true;
    }
    return wantedNames.contains(p.category.toLowerCase());
  }

  List<PriceListItem> get _filtered {
    final q = _search.trim().toLowerCase();
    return _items.where((p) {
      return _matchesCategory(p) && _matchesSearch(p, q);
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
    await PriceListExportService.instance.exportExcel(
      items: rows,
      share: share,
    );
    _toast('Excel exported · ${rows.length} item(s)');
  }

  Future<void> _whatsAppSelected() async {
    final rows = _requireSelection();
    if (rows == null) return;
    final company = WhatsAppShareService.instance.companyName();
    var message =
        '$company Price List\n${rows.map((p) => '${p.name} · ${p.category} · ${_pkr(p.sellingPrice)}').join('\n')}';
    var note =
        'WhatsApp chat will open with this price list. Excel file will be shared so you can attach it.';
    if (message.length > 3500) {
      message =
          '$company Price List\n${rows.length} item(s).\nExcel file will be shared — attach it in WhatsApp.';
      note =
          'List is long, so Excel will be shared and WhatsApp will open with a short message.';
    }
    await showWhatsAppShareSheet(
      context: context,
      title: 'Send price list on WhatsApp',
      message: message,
      note: note,
      beforeSend: () =>
          PriceListExportService.instance.exportExcel(items: rows, share: true),
    );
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

  List<(String, String)> _categoryOptions() {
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
    return [
      ('all', 'All categories'),
      ('uncategorized', 'Uncategorized'),
      for (final c in parents)
        if ((c['id'] ?? '').toString().trim().isNotEmpty) ...[
          ((c['id'] ?? '').toString(), (c['name'] ?? '').toString()),
          for (final sub in _categories.where(
            (s) =>
                (s['parentId'] ?? s['categoryId'] ?? '').toString() ==
                    (c['id'] ?? '').toString() &&
                (s['id'] ?? '').toString().trim().isNotEmpty,
          ))
            (
              (sub['id'] ?? '').toString(),
              '${(c['name'] ?? '')} / ${(sub['name'] ?? '')}',
            ),
        ],
      for (final name in derivedNames) ('name:$name', name),
    ];
  }

  String get _categoryLabel {
    for (final o in _categoryOptions()) {
      if (o.$1 == _categoryId) return o.$2;
    }
    return 'Category';
  }

  Future<void> _chooseCategory() async {
    FocusScope.of(context).unfocus();
    final options = _categoryOptions();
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
                'Category',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: _ink,
                ),
              ),
              const SizedBox(height: 8),
              for (final o in options)
                ListTile(
                  selected: o.$1 == _categoryId,
                  selectedColor: _blue,
                  leading: Icon(
                    o.$1 == _categoryId
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(o.$2),
                  onTap: () => Navigator.pop(ctx, o.$1),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || choice == _categoryId) return;
    setState(() {
      _categoryId = choice;
      _page = 1;
    });
  }

  void _toggleSelectAll(List<PriceListItem> filtered, bool? v) {
    setState(() {
      if (v == true) {
        _selected.addAll(filtered.map((p) => p.id));
      } else {
        for (final p in filtered) {
          _selected.remove(p.id);
        }
      }
    });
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

    Widget total(String label, String value) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _hint, fontSize: 12)),
        Text(
          value,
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
                onChanged: (v) => setState(() {
                  _search = v;
                  _page = 1;
                }),
                decoration: const InputDecoration(
                  hintText: 'Name, SKU, barcode or category',
                  hintStyle: TextStyle(fontSize: 14),
                  border: InputBorder.none,
                ),
              )
            : const Text(
                'Price list',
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
                _page = 1;
              }
              setState(() => _searching = !_searching);
            },
          ),
          IconButton(
            key: const Key('price-list-print'),
            tooltip: 'Print',
            onPressed: _printSelected,
            icon: const Icon(Icons.print_outlined, color: _blue),
          ),
          IconButton(
            key: const Key('price-list-excel'),
            tooltip: 'Excel',
            onPressed: _excelSelected,
            icon: const Icon(Icons.table_chart_outlined, color: _blue),
          ),
          if (_whatsAppOn)
            IconButton(
              key: const Key('price-list-whatsapp'),
              tooltip: 'WhatsApp',
              onPressed: _whatsAppSelected,
              icon: const Icon(Icons.chat_outlined, color: PriceColors.wa),
            ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded, color: _hint),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          _selected.isEmpty || MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : FloatingActionButton.extended(
              shape: const StadiumBorder(),
              foregroundColor: Colors.white,
              backgroundColor: const Color(0xffed1539),
              onPressed: _printSelected,
              icon: const Icon(Icons.print_rounded),
              label: Text(
                'Print ${_selected.length}',
                style: const TextStyle(fontWeight: FontWeight.bold),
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
                    runSpacing: 8,
                    children: [
                      total('Total Items', '${_items.length}'),
                      total('Selected', '${_selected.length}'),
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
                        onPressed: _chooseCategory,
                        icon: const Icon(Icons.tune, size: 16),
                        label: Text(
                          _categoryId == 'all' ? 'Category' : _categoryLabel,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 0, 9, 8),
              child: _panel(
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 8, 0),
                  child: Row(
                    children: [
                      Checkbox(
                        key: const Key('price-list-select-all'),
                        value: allSelected,
                        onChanged: filtered.isEmpty
                            ? null
                            : (v) => _toggleSelectAll(filtered, v),
                      ),
                      const Expanded(
                        child: Text(
                          'Select all',
                          style: TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_selected.isNotEmpty)
                        IconButton(
                          tooltip: 'Clear selection',
                          onPressed: () => setState(_selected.clear),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      Flexible(
                        flex: 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _blue,
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          onPressed: _loading ? null : _editList,
                          icon: const Icon(Icons.add, size: 18),
                          label: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Add Items'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _loading && _items.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : pageRows.isEmpty
                  ? Center(
                      child: Text(
                        _items.isEmpty
                            ? 'Tap Add Items to build your price list.'
                            : 'No items found.',
                        style: const TextStyle(color: _hint),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(9, 2, 9, 100),
                        itemCount: pageRows.length + 1,
                        separatorBuilder: (_, _) => const SizedBox(height: 11),
                        itemBuilder: (_, i) {
                          if (i == pageRows.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Wrap(
                                alignment: WrapAlignment.spaceEvenly,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Showing ${start + 1} to $end of ${filtered.length}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: _hint,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: page <= 1
                                        ? null
                                        : () =>
                                              setState(() => _page = page - 1),
                                    child: const Text('Previous'),
                                  ),
                                  Text(
                                    '$page / $pages',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: _ink,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: page >= pages
                                        ? null
                                        : () =>
                                              setState(() => _page = page + 1),
                                    child: const Text('Next'),
                                  ),
                                ],
                              ),
                            );
                          }
                          return _priceCard(pageRows[i]);
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceCard(PriceListItem p) {
    final checked = _selected.contains(p.id);
    const detail = TextStyle(fontSize: 12, color: _hint);
    return _panel(
      InkWell(
        onTap: () => setState(() {
          if (checked) {
            _selected.remove(p.id);
          } else {
            _selected.add(p.id);
          }
        }),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 11, 8),
          child: Row(
            children: [
              Checkbox(
                value: checked,
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(p.id);
                  } else {
                    _selected.remove(p.id);
                  }
                }),
              ),
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xffedf6ff),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.sell_outlined, color: _blue, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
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
                      _pkr(p.sellingPrice),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${p.sku.isEmpty ? '—' : p.sku} · ${p.category} · ${p.unit}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: detail,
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
}
