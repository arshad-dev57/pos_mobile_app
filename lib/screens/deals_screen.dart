import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/i18n/locale_controller.dart';
import '../core/utils/product_uom.dart';
import '../models/pos_deal.dart';
import '../services/mj_menu_seed.dart';
import '../services/pos_data_service.dart';

bool isDealComponent(Map<String, dynamic> product) =>
    product.isNotEmpty &&
    product['showInPos'] != false &&
    product['isActive'] != false &&
    '${product['itemType']}'.toUpperCase() != 'INGREDIENT' &&
    !MjMenuSeed.isLegacyDealProduct(product);

class _DealColors {
  static const brand = Color(0xFF111111);
  static const bg = Color(0xFFF7F7F8);
  static const card = Colors.white;
  static const line = Color(0xFFEAEAEE);
  static const ink = Color(0xFF111111);
  static const muted = Color(0xFF8E8E93);
  static const accent = Color(0xFFC2410C);
  static const accentSoft = Color(0xFFFFF7ED);
}

class DealsScreen extends StatefulWidget {
  final bool embedded;
  const DealsScreen({super.key, this.embedded = false});

  @override
  State<DealsScreen> createState() => _DealsScreenState();
}

class _DealsScreenState extends State<DealsScreen> {
  List<PosDeal> _deals = const [];
  Map<String, Map<String, dynamic>> _products = const {};
  bool _loading = true;
  bool _seeding = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    try {
      final deals = await LocalDb.instance.getDeals();
      final ids = <String>{
        for (final d in deals)
          for (final i in d.items) i.productId,
      };
      final products = await MasterSqliteDb.instance.getProductsById(ids);
      if (!mounted) return;
      setState(() {
        _deals = deals;
        _products = products;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _seedMjDeals() async {
    if (_seeding) return;
    setState(() => _seeding = true);
    try {
      final count = await MjMenuSeed.reseedDealsFromMenu();
      await _reload();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.t('Loaded $count MJ menu deals from catalog products'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t('Could not seed MJ deals')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _seeding = false);
    }
  }

  Future<void> _edit([PosDeal? current]) async {
    final updated = await Navigator.of(context).push<List<PosDeal>>(
      MaterialPageRoute(
        builder: (_) => _DealEditor(deals: _deals, current: current),
      ),
    );
    if (updated != null) {
      await _reload();
    }
  }

  List<PosDeal> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _deals;
    return _deals.where((d) {
      if (d.label.toLowerCase().contains(q) ||
          d.number.toLowerCase().contains(q) ||
          d.name.toLowerCase().contains(q)) {
        return true;
      }
      for (final item in d.items) {
        final name = (_products[item.productId]?['name'] ?? '').toString();
        if (name.toLowerCase().contains(q)) return true;
      }
      return false;
    }).toList();
  }

  String _itemsSummary(PosDeal deal) {
    final parts = <String>[];
    for (final item in deal.items) {
      final name =
          (_products[item.productId]?['name'] ?? 'Item').toString();
      final qty = item.quantity % 1 == 0
          ? item.quantity.toStringAsFixed(0)
          : item.quantity.toString();
      parts.add('$qty× $name');
    }
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final body = _loading
        ? const Center(child: CircularProgressIndicator())
        : RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                if (!widget.embedded) const SizedBox(height: 4),
                Text(
                  context.t(
                    'Build combo deals from your current products. Price is fixed — items are pulled from the catalog.',
                  ),
                  style: const TextStyle(
                    fontSize: 13,
                    color: _DealColors.muted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _edit(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: Text(context.t('Create deal')),
                        style: FilledButton.styleFrom(
                          backgroundColor: _DealColors.brand,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: _seeding ? null : _seedMjDeals,
                      icon: _seeding
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 18),
                      label: Text(context.t('MJ menu deals')),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _DealColors.accent,
                        side: const BorderSide(color: Color(0xFFFDBA74)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: context.t('Search deals or products…'),
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: _DealColors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _DealColors.line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: _DealColors.line),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 40),
                    child: Column(
                      children: [
                        Icon(
                          Icons.local_offer_outlined,
                          size: 48,
                          color: _DealColors.line,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          context.t(
                            _deals.isEmpty
                                ? 'No deals yet — create one or load MJ menu deals'
                                : 'No deals match this search',
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: _DealColors.muted,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  for (final deal in _filtered) ...[
                    _DealCard(
                      deal: deal,
                      summary: _itemsSummary(deal),
                      onTap: () => _edit(deal),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          );

    if (widget.embedded) {
      return ColoredBox(
        color: _DealColors.bg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                context.t('Deals'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _DealColors.ink,
                ),
              ),
            ),
            Expanded(child: body),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: _DealColors.bg,
      appBar: AppBar(
        title: Text(context.t('Deals')),
        backgroundColor: Colors.white,
        foregroundColor: _DealColors.ink,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: body,
    );
  }
}

class _DealCard extends StatelessWidget {
  const _DealCard({
    required this.deal,
    required this.summary,
    required this.onTap,
  });

  final PosDeal deal;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _DealColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _DealColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _DealColors.accentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.local_offer_rounded,
                      color: _DealColors.accent,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deal.name.isNotEmpty
                              ? deal.name
                              : 'Deal ${deal.number}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '#${deal.number} · ${deal.items.length} items',
                          style: const TextStyle(
                            fontSize: 12,
                            color: _DealColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'PKR ${deal.price.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: _DealColors.accent,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: _DealColors.muted,
                  ),
                ],
              ),
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  summary,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: _DealColors.ink,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DealEditor extends StatefulWidget {
  const _DealEditor({required this.deals, this.current});

  final List<PosDeal> deals;
  final PosDeal? current;

  @override
  State<_DealEditor> createState() => _DealEditorState();
}

class _DealEditorState extends State<_DealEditor> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(text: widget.current?.number);
  late final _name = TextEditingController(text: widget.current?.name);
  late final _price = TextEditingController(
    text: widget.current?.price.toStringAsFixed(2),
  );
  late final _quantities = {
    for (final item in widget.current?.items ?? const <DealItem>[])
      item.productId: TextEditingController(text: _quantityText(item.quantity)),
  };
  final _products = <String, Map<String, dynamic>>{};
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _loadExistingProducts();
  }

  Future<void> _loadExistingProducts() async {
    final products = await MasterSqliteDb.instance.getProductsById(
      _quantities.keys.toSet(),
    );
    if (!mounted) return;
    setState(() => _products.addAll(products));
  }

  String _quantityText(double qty) =>
      qty % 1 == 0 ? qty.toStringAsFixed(0) : qty.toString();

  @override
  void dispose() {
    _number.dispose();
    _name.dispose();
    _price.dispose();
    for (final controller in _quantities.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickProduct() async {
    final product = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ProductPicker(excludedIds: _quantities.keys.toSet()),
    );
    if (product == null || !mounted) return;
    final id = _productId(product);
    setState(() {
      _products[id] = product;
      _quantities[id] = TextEditingController(text: '1');
    });
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.t(message))));
  }

  Future<void> _persist(List<PosDeal> deals) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await LocalDb.instance.saveDeals(deals);
      if (mounted) Navigator.of(context).pop(deals);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast('Could not save deals on this device');
    }
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_quantities.isEmpty) {
      _toast('Add at least one product');
      return;
    }
    if (_quantities.keys.any(
      (id) => !isDealComponent(_products[id] ?? const {}),
    )) {
      _toast('Replace any unavailable products before saving');
      return;
    }
    final deal = PosDeal(
      id: widget.current?.id ?? 'deal-${DateTime.now().microsecondsSinceEpoch}',
      number: _number.text.trim(),
      name: _name.text.trim(),
      priceCents: (double.parse(_price.text.trim()) * 100).round(),
      items: [
        for (final entry in _quantities.entries)
          DealItem(
            productId: entry.key,
            quantity: double.parse(entry.value.text.trim()),
          ),
      ],
    );
    _persist([
      for (final existing in widget.deals)
        existing.id == deal.id ? deal : existing,
      if (widget.current == null) deal,
    ]);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.t('Delete deal?')),
        content: Text(widget.current!.label),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.t('Delete')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _persist(
      widget.deals.where((deal) => deal.id != widget.current!.id).toList(),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _DealColors.bg,
    appBar: AppBar(
      backgroundColor: Colors.white,
      foregroundColor: _DealColors.ink,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      title: Text(
        context.t(widget.current == null ? 'Create deal' : 'Edit deal'),
      ),
      actions: [
        if (widget.current != null)
          IconButton(
            onPressed: _saving ? null : _delete,
            icon: const Icon(Icons.delete_outline),
            tooltip: context.t('Delete deal'),
          ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 650),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _number,
                decoration: InputDecoration(
                  labelText: context.t('Deal number'),
                  filled: true,
                  fillColor: Colors.white,
                ),
                maxLength: 20,
                validator: (value) {
                  final number = value!.trim().toLowerCase();
                  if (number.isEmpty) return context.t('Enter a deal number');
                  if (widget.deals.any(
                    (deal) =>
                        deal.id != widget.current?.id &&
                        deal.number.toLowerCase() == number,
                  )) {
                    return context.t('This deal number is already in use');
                  }
                  return null;
                },
              ),
              TextFormField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: context.t('Deal name (optional)'),
                  filled: true,
                  fillColor: Colors.white,
                ),
                maxLength: 80,
              ),
              TextFormField(
                controller: _price,
                decoration: InputDecoration(
                  labelText: context.t('Deal price'),
                  prefixText: 'PKR ',
                  filled: true,
                  fillColor: Colors.white,
                ),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [LengthLimitingTextInputFormatter(12)],
                validator: (value) {
                  final text = value!.trim();
                  if (!RegExp(
                        r'^(?:\d+(?:\.\d{0,2})?|\.\d{1,2})$',
                      ).hasMatch(text) ||
                      double.parse(text) <= 0) {
                    return context.t(
                      'Enter a positive price with up to two decimal places',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              Text(
                context.t('Products in this deal'),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : _pickProduct,
                  icon: const Icon(Icons.add),
                  label: Text(context.t('Add product from catalog')),
                ),
              ),
              const SizedBox(height: 8),
              for (final entry in _quantities.entries)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: _DealColors.line),
                  ),
                  child: ListTile(
                    key: ValueKey(entry.key),
                    title: Text(
                      (_products[entry.key]?['name'] ??
                              context.t('Unavailable product'))
                          .toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: _products[entry.key] == null
                        ? Text(entry.key)
                        : Text(
                            'PKR ${(_products[entry.key]?['sellingPrice'] ?? _products[entry.key]?['price'] ?? 0)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 92,
                          child: TextFormField(
                            controller: entry.value,
                            decoration: InputDecoration(
                              labelText: context.t('Qty'),
                              isDense: true,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(9),
                            ],
                            validator: (value) {
                              final text = value!.trim();
                              if (!RegExp(
                                    r'^(?:\d+(?:\.\d{0,3})?|\.\d{1,3})$',
                                  ).hasMatch(text) ||
                                  double.parse(text) <= 0) {
                                return context.t('Invalid qty');
                              }
                              final product =
                                  _products[entry.key] ??
                                  const <String, dynamic>{};
                              final salesUnit =
                                  product['salesUnitName'] ??
                                  product['salesUnit'] ??
                                  product['unitName'] ??
                                  product['unit'];
                              final stockUnit =
                                  product['stockUnitName'] ??
                                  product['stockUnit'];
                              if (double.parse(text) % 1 != 0 &&
                                  product['allowFractionalQty'] != true &&
                                  !isFractionalUnitName('${salesUnit ?? ''}') &&
                                  !isFractionalUnitName('${stockUnit ?? ''}')) {
                                return context.t('Use a whole quantity');
                              }
                              return null;
                            },
                          ),
                        ),
                        IconButton(
                          onPressed: _saving
                              ? null
                              : () {
                                  setState(() => _quantities.remove(entry.key));
                                  WidgetsBinding.instance.addPostFrameCallback(
                                    (_) => entry.value.dispose(),
                                  );
                                },
                          icon: const Icon(Icons.close),
                          tooltip: context.t('Remove product'),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _DealColors.brand,
                  ),
                  child: Text(context.t(_saving ? 'Saving…' : 'Save deal')),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

String _productId(Map<String, dynamic> product) =>
    (product['id'] ?? product['_id'] ?? '').toString();

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({required this.excludedIds});

  final Set<String> excludedIds;

  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  late final _catalog = _loadProducts();
  String _query = '';

  Future<List<Map<String, dynamic>>> _loadProducts() async {
    final products = <String, Map<String, dynamic>>{};
    const size = 250;
    for (var offset = 0; ; offset += size) {
      final page = await PosDataService.instance.loadProducts(
        limit: size,
        offset: offset,
      );
      for (final product in page.where(isDealComponent)) {
        final id = _productId(product);
        if (id.isNotEmpty && !widget.excludedIds.contains(id)) {
          products[id] = product;
        }
      }
      if (page.length < size || !MasterSqliteDb.instance.isOpen) break;
    }
    final list = products.values.toList()
      ..sort(
        (a, b) => '${a['name']}'.toLowerCase().compareTo(
          '${b['name']}'.toLowerCase(),
        ),
      );
    return list;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Add product')),
    content: SizedBox(
      width: 450,
      height: 420,
      child: Column(
        children: [
          TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: context.t('Search by name or SKU'),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _catalog,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(context.t('Could not load products')),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final results = snapshot.data!
                    .where(
                      (p) => '${p['name']} ${p['sku'] ?? ''}'
                          .toLowerCase()
                          .contains(_query),
                    )
                    .toList();
                if (results.isEmpty) {
                  return Center(child: Text(context.t('No products found')));
                }
                return ListView.builder(
                  itemCount: results.length,
                  itemBuilder: (context, index) {
                    final product = results[index];
                    final price = product['sellingPrice'] ?? product['price'] ?? 0;
                    return ListTile(
                      title: Text('${product['name']}'),
                      subtitle: Text(
                        '${product['sku'] ?? ''} · PKR $price'
                        '${product['categoryName'] != null ? ' · ${product['categoryName']}' : ''}',
                      ),
                      onTap: () => Navigator.pop(context, product),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
    ],
  );
}
