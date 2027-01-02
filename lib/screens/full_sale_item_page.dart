part of 'sell_screen.dart';

class FullSaleItemPage extends StatefulWidget {
  const FullSaleItemPage({
    super.key,
    required this.product,
    required this.available,
    required this.save,
    required this.editing,
    required this.scan,
    required this.create,
    this.purchase = false,
  });
  final PosProduct Function(Map<String, dynamic>) product;
  final double Function(PosProduct) available;
  final ValueChanged<CartLine> save;
  final CartLine? editing;
  final bool scan;
  final bool purchase;
  final Future<PosProduct?> Function(String)? create;

  @override
  State<FullSaleItemPage> createState() => FullSaleItemPageState();
}

class FullSaleItemPageState extends State<FullSaleItemPage> {
  static const blue = Color(0xff0075ce);
  final name = TextEditingController(),
      qty = TextEditingController(text: '1'),
      rate = TextEditingController(),
      desc = TextEditingController(),
      count = TextEditingController();
  final focus = FocusNode();
  final form = GlobalKey<FormState>();
  Timer? timer;
  int revision = 0;
  bool manual = false, searching = false, pending = false;
  String? error, unitNotice;
  PosProduct? selected;
  List<PosProduct> choices = [], results = [];
  double get quantity => double.tryParse(qty.text) ?? 0;
  double get price => double.tryParse(rate.text) ?? 0;
  SaleDiscount discount = const SaleDiscount(0);
  double get gross => _money(quantity * price);

  @override
  void initState() {
    super.initState();
    final line = widget.editing;
    if (line != null) {
      qty.text = number(line.qty);
      desc.text = line.description ?? '';
      count.text = line.count == 0 ? '' : '${line.count}';
      discount = line.discount;
      final p = widget.product({
        ...?line.productRaw,
        'id': line.productId,
        'name': line.name,
        'salesUnitName': line.unitName,
        'sellingPrice': line.retailPrice,
        if (line.productRaw == null) 'trackStock': false,
      });
      select(p, editing: true);
    } else if (widget.scan) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) scan();
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    for (final c in [name, qty, rate, desc, count]) {
      c.dispose();
    }
    focus.dispose();
    super.dispose();
  }

  String number(double v) =>
      v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  bool visible(PosProduct p) =>
      p.id.isNotEmpty &&
      (widget.purchase || p.showInPos && !p.isIngredient) &&
      p.raw['isActive'] != false &&
      p.raw['isDeleted'] != true &&
      !MjMenuSeed.isLegacyDealProduct(p.raw);

  void search(String query, {bool exact = false}) {
    timer?.cancel();
    final ticket = ++revision;
    setState(() {
      selected = null;
      unitNotice = null;
      choices = [];
      rate.clear();
      manual = false;
      results = [];
      searching = true;
      pending = true;
      error = null;
    });
    timer = Timer(Duration(milliseconds: exact ? 0 : 150), () async {
      try {
        final service = PosDataService.instance;
        if (exact && query.trim().isNotEmpty) {
          final row = await service.findProductByBarcode(query.trim());
          if (!mounted || ticket != revision) return;
          if (row != null && visible(widget.product(row))) {
            select(widget.product(row));
            return;
          }
        }
        final raw = await service.loadProducts(
          activeOnly: true,
          query: MasterSqliteDb.instance.isOpen ? query.trim() : '',
          limit: 80,
        );
        final found = raw
            .map(widget.product)
            .where(visible)
            .where(
              (p) => matchesCatalog(
                '${p.name} ${p.sku} ${p.barcode} ${p.qrCode}',
                query.trim(),
              ),
            )
            .toList();
        if (!mounted || ticket != revision) return;
        if (exact && query.trim().isNotEmpty) {
          final match = found
              .where(
                (p) => [
                  p.barcode,
                  p.qrCode,
                  p.sku,
                  p.name,
                ].any((v) => v.toLowerCase() == query.trim().toLowerCase()),
              )
              .firstOrNull;
          if (match != null) {
            select(match);
            return;
          }
        }
        setState(() {
          results = found;
          pending = false;
        });
      } catch (_) {
        if (mounted && ticket == revision) {
          setState(() {
            error = 'Could not load items. Try searching again.';
            pending = false;
          });
        }
      }
    });
  }

  Future<void> scan() async {
    final code = await BarcodeScannerPage.scan(
      context,
      title: 'Scan item',
      subtitle: 'Point the camera at the barcode or QR code',
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    name.text = code;
    search(code, exact: true);
  }

  List<PosProduct> units(PosProduct product) => [
    product,
    ...alternateSaleUnits(product.raw).map(widget.product),
  ];

  Future<void> select(PosProduct p, {bool editing = false}) async {
    timer?.cancel();
    final ticket = ++revision;
    setState(() {
      selected = null;
      choices = [];
      name.text = p.name;
      results = [];
      searching = false;
      pending = true;
      unitNotice = null;
      error = null;
    });
    focus.unfocus();
    try {
      if (!widget.purchase && p.id.isNotEmpty) {
        final result = await PosDataService.instance.saleItemUnits(p.raw);
        if (!mounted || ticket != revision) return;
        p = widget.product(result.product);
        if (result.offline) unitNotice = 'Offline · using saved item units';
      }
      final options = units(p);
      final previous = editing ? widget.editing?.unitName : null;
      final choice = options
          .where((u) => u.salesUnit.toLowerCase() == previous?.toLowerCase())
          .firstOrNull;
      final keepPrice = editing && choice != null;
      setState(() {
        selected = choice ?? p;
        choices = options;
        pending = false;
        manual = keepPrice && widget.editing!.manualPriceOverride;
        rate.text = number(
          keepPrice
              ? widget.editing!.unitPrice
              : selected!.priceForQty(quantity),
        );
        if (!editing) {
          desc.text = '${p.raw['description'] ?? ''}';
          discount = const SaleDiscount(0);
        }
        if (editing && choice == null) {
          unitNotice =
              'Previous unit unavailable. Review the new unit and rate.';
        }
      });
    } catch (e) {
      if (!mounted || ticket != revision) return;
      setState(() {
        pending = false;
        error =
            'Could not load item units. Select the item to retry. ${e is StateError ? e.message : ''}';
      });
    }
  }

  void save(bool another) {
    final p = selected;
    if (p == null) {
      setState(() => error = 'Select an item from the catalog.');
      return;
    }
    if (!form.currentState!.validate()) return;
    if (quantity > widget.available(p) + 1e-9) {
      setState(() => error = 'Not enough stock for this quantity.');
      return;
    }
    final line = CartLine(
      id: widget.editing?.id ?? const Uuid().v4(),
      productId: p.id,
      name: p.name,
      sku: p.sku,
      description: desc.text.trim().isEmpty ? null : desc.text.trim(),
      qty: quantity,
      unitName: p.salesUnit,
      unitPrice: price,
      count: int.tryParse(count.text) ?? 0,
      retailPrice: p.price,
      manualPriceOverride: manual,
      wholesalePrice: p.wholesalePrice,
      minWholesaleQty: p.minWholesaleQty,
      productRaw: p.raw,
    )..discount = discount;
    widget.save(line);
    if (!another) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    form.currentState?.reset();
    name.clear();
    qty.text = '1';
    rate.clear();
    desc.clear();
    count.clear();
    discount = const SaleDiscount(0);
    focus.requestFocus();
    search('');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${p.name} added'),
          duration: const Duration(seconds: 1),
        ),
      );
  }

  Widget numeric(
    String label,
    TextEditingController controller, {
    bool whole = false,
  }) {
    return TextFormField(
      controller: controller,
      decoration: saleField(label).copyWith(
        hintText: whole
            ? 'Optional'
            : controller == rate
            ? '0.00'
            : '1',
        prefixIcon: whole
            ? const Icon(Icons.tag)
            : controller == rate
            ? const Icon(Icons.sell_outlined)
            : null,
        prefixText: controller == rate ? 'Rs  ' : null,
        errorMaxLines: 2,
      ),
      keyboardType: TextInputType.numberWithOptions(decimal: !whole),
      inputFormatters: [
        FilteringTextInputFormatter.allow(
          whole ? RegExp('[0-9]') : RegExp('[0-9.]'),
        ),
      ],
      validator: (v) {
        if (whole) {
          return v!.isEmpty || int.tryParse(v) != null ? null : 'Enter a count';
        }
        final n = double.tryParse(v ?? '');
        if (n == null || !n.isFinite || n < 0) return 'Invalid number';
        if (controller == qty) {
          if (n <= 0 || (n * 1000 - (n * 1000).round()).abs() > 1e-7) {
            return 'Use up to 3 decimals';
          }
          if (selected?.allowFractionalQty == false && n % 1 != 0) {
            return 'Whole units only';
          }
        }
        return null;
      },
      onChanged: (_) => setState(() {
        error = null;
        if (controller == rate) manual = true;
        if (controller == qty && selected != null && !manual) {
          rate.text = number(selected!.priceForQty(quantity));
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = selected;
    final available = p == null ? null : widget.available(p);
    final equations = p == null
        ? const <String>[]
        : catalogUnitEquations([
            p.raw,
          ]).where((line) => line.contains(' = ')).toList();
    return Scaffold(
      backgroundColor: const Color(0xfff3f6fa),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        title: Text(
          widget.purchase
              ? (widget.editing == null
                    ? 'Add purchase items'
                    : 'Edit purchase item')
              : widget.editing == null
              ? 'Add Items to Sale'
              : 'Edit sale item',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        actions: [
          IconButton(
            onPressed: scan,
            tooltip: 'Scan barcode or QR',
            icon: const Icon(Icons.qr_code_scanner, color: blue),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Container(
                decoration: salePanel(Colors.white),
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: name,
                            focusNode: focus,
                            decoration: saleField('Item Name').copyWith(
                              hintText: 'Search by name or barcode',
                              suffixIcon: IconButton(
                                tooltip: 'Search catalog',
                                icon: const Icon(Icons.search),
                                onPressed: () => search(name.text),
                              ),
                            ),
                            onChanged: search,
                            onTap: () {
                              if (selected == null) {
                                search(name.text);
                              } else {
                                name.selection = TextSelection(
                                  baseOffset: 0,
                                  extentOffset: name.text.length,
                                );
                              }
                            },
                            onSubmitted: (v) => search(v, exact: true),
                          ),
                          if (widget.create != null && selected == null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton.icon(
                                icon: const Icon(Icons.add_circle_outline),
                                label: const Text('Create new item'),
                                onPressed: () async {
                                  FocusScope.of(context).unfocus();
                                  final item = await widget.create!(
                                    name.text.trim(),
                                  );
                                  if (mounted && item != null) select(item);
                                },
                              ),
                            ),
                          if (pending && !searching)
                            const LinearProgressIndicator(),
                          if (unitNotice != null) Text(unitNotice!),
                          if (searching) ...[
                            if (pending)
                              const LinearProgressIndicator()
                            else if (results.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(12),
                                child: Text('No matching items'),
                              )
                            else
                              ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 224,
                                ),
                                child: ListView.builder(
                                  shrinkWrap: true,
                                  itemCount: results.length,
                                  itemBuilder: (_, index) {
                                    final item = results[index];
                                    return ListTile(
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                      onTap: () => select(item),
                                      title: Text(
                                        item.name,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      subtitle: Text(
                                        [
                                              '${item.raw['description'] ?? ''}'
                                                  .trim(),
                                              if (widget.purchase)
                                                item.salesUnit,
                                            ]
                                            .where((v) => v.isNotEmpty)
                                            .join(' · '),
                                      ),
                                      trailing: Text(
                                        'Rs ${number(item.price)}',
                                        style: const TextStyle(
                                          color: blue,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: numeric('Quantity', qty)),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<PosProduct>(
                                  key: ObjectKey(p),
                                  initialValue: p,
                                  isExpanded: true,
                                  decoration: saleField('Unit'),
                                  items: [
                                    for (final u in choices)
                                      DropdownMenuItem(
                                        value: u,
                                        child: Text(
                                          u.salesUnit,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: (u) {
                                    if (u != null) {
                                      setState(() {
                                        selected = u;
                                        manual = false;
                                        rate.text = number(
                                          u.priceForQty(quantity),
                                        );
                                        error = null;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          if (equations.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                equations.join(' · '),
                                style: const TextStyle(color: Colors.blueGrey),
                              ),
                            ),
                          if (available != null && available.isFinite)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'Available: ${number(available)} ${p!.salesUnit}',
                                style: const TextStyle(color: Colors.blueGrey),
                              ),
                            ),
                          const SizedBox(height: 18),
                          numeric('Rate (Price/Unit)', rate),
                          if (!widget.purchase && p != null)
                            Card(
                              color: const Color(0xfff1f8fb),
                              elevation: 0,
                              child: ListTile(
                                key: ValueKey(p.id),
                                leading: const Icon(Icons.history, color: blue),
                                title: const Text('Last Sale Prices'),
                                subtitle: const Text(
                                  'View all recorded prices',
                                  style: TextStyle(fontSize: 12),
                                ),
                                trailing: const Icon(
                                  Icons.chevron_right,
                                  color: Colors.blueGrey,
                                ),
                                onTap: () async {
                                  final picked = await Navigator.of(context)
                                      .push<double>(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              SalePriceHistoryScreen(
                                                productId: p.id,
                                                productName: p.name,
                                              ),
                                        ),
                                      );
                                  if (picked != null && mounted) {
                                    setState(() {
                                      rate.text = number(picked);
                                      manual = true;
                                      error = null;
                                    });
                                  }
                                },
                              ),
                            ),
                          const SizedBox(height: 18),
                          TextFormField(
                            controller: desc,
                            decoration: saleField('Description (optional)')
                                .copyWith(
                                  prefixIcon: const Icon(Icons.notes_outlined),
                                ),
                            textInputAction: TextInputAction.next,
                            onChanged: (_) => setState(() => error = null),
                          ),
                          const SizedBox(height: 18),
                          numeric('Count', count, whole: true),
                          if (p != null) ...[
                            TextButton.icon(
                              onPressed: () async {
                                final d = await showSaleDiscountSheet(
                                  context,
                                  itemName: p.name,
                                  base: gross,
                                  initial: discount,
                                );
                                if (mounted && d != null) {
                                  setState(() => discount = d);
                                }
                              },
                              icon: const Icon(Icons.discount_outlined),
                              label: Text(
                                discount.value > 0
                                    ? 'Discount · ${discount.label}'
                                    : 'Add discount',
                              ),
                            ),
                            ListTile(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              tileColor: const Color(0xffeaf5ff),
                              textColor: const Color(0xff075c9e),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                              title: const Text('Item subtotal'),
                              trailing: Text(
                                'Rs ${(gross - discount.amount(gross)).toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                          if (error != null)
                            Text(
                              error!,
                              style: const TextStyle(color: Colors.red),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              if (widget.editing == null)
                Expanded(
                  child: TextButton(
                    onPressed: p == null ? null : () => save(true),
                    child: const Text('Save & New'),
                  ),
                ),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: blue,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                    minimumSize: const Size.fromHeight(54),
                  ),
                  onPressed: p == null ? null : () => save(false),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
