import '../models/order_document_kind.dart';
import '../services/print_preference_service.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../controllers/auth_controller.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/network/api_client.dart';
import '../core/storage/auth_store.dart';
import '../core/utils/product_uom.dart';
import '../services/pos_data_service.dart';
import '../widgets/cart_customer_search.dart';
import '../widgets/sale_discount_sheet.dart';
import '../widgets/sale_ui.dart';
import 'sell_screen.dart';

class EstimateCreateScreen extends StatefulWidget {
  const EstimateCreateScreen({
    super.key,
    this.kind = OrderDocumentKind.estimate,
    this.edit,
    this.initialCustomer,
  });
  final OrderDocumentKind kind;
  final Map? edit;

  /// `{id, name, phone}` — pre-selects the party when creating from a ledger.
  final Map? initialCustomer;

  @override
  State<EstimateCreateScreen> createState() => _EstimateCreateScreenState();
}

class _EstimateCreateScreenState extends State<EstimateCreateScreen> {
  static const blue = Color(0xff0075ce);
  static const ink = Color(0xff393c50);
  late final company = ApiClient.instance.activeCompanyId;
  final requestId = const Uuid().v4();
  final transport = {
    for (final key in ['transportName', 'rider', 'location'])
      key: TextEditingController(),
  };
  final customer = TextEditingController(),
      billingName = TextEditingController(),
      billingNumber = TextEditingController(),
      reference = TextEditingController(),
      notes = TextEditingController(),
      terms = TextEditingController(),
      shipping = TextEditingController(),
      packaging = TextEditingController(),
      adjustment = TextEditingController();
  Map<String, bool> charges = {};
  String? customerId;
  final cart = <CartLine>[];
  SaleDiscount invoiceDiscount = const SaleDiscount(0);
  DateTime date = DateTime.now();
  late DateTime validUntil = widget.kind == OrderDocumentKind.deliveryNote
      ? date
      : date.add(const Duration(days: 7));
  String currency = 'PKR';
  bool taxEnabled = false, inclusive = false, saving = false;
  String? error;
  bool configReady = false;
  String? configError;

  bool get _editMode => widget.edit != null;

  @override
  void initState() {
    super.initState();
    if (_editMode) {
      _prefill();
    } else if (widget.initialCustomer != null) {
      final c = widget.initialCustomer!;
      customerId = '${c['id'] ?? ''}';
      customer.text = '${c['name'] ?? ''}';
      billingName.text = '${c['name'] ?? ''}';
      billingNumber.text = '${c['phone'] ?? ''}';
    }
    _loadConfig();
  }

  void _prefill() {
    final d = (widget.edit?['document'] as Map?) ?? {};
    final cust = (d['customer'] as Map?) ?? {};
    customerId = '${cust['id'] ?? ''}';
    customer.text = '${cust['name'] ?? ''}';
    billingName.text = '${d['billingName'] ?? cust['name'] ?? ''}';
    billingNumber.text = '${d['billingNumber'] ?? cust['phone'] ?? ''}';
    reference.text = '${d['reference'] ?? ''}';
    notes.text = '${d['notes'] ?? ''}';
    terms.text = '${d['terms'] ?? ''}';
    for (final e in transport.entries) {
      e.value.text = '${(d['transport'] as Map?)?[e.key] ?? ''}';
    }
    String num2(dynamic v) {
      final n = (v as num?)?.toDouble() ?? 0;
      return n == 0 ? '' : n.toStringAsFixed(2);
    }

    shipping.text = num2(d['shipping']);
    packaging.text = num2(d['packaging']);
    adjustment.text = num2(d['adjustment']);
    final discountTotal = (d['discountTotal'] as num?)?.toDouble() ?? 0;
    invoiceDiscount = SaleDiscount(discountTotal, percent: discountTotal == 0);
    date = DateTime.tryParse('${d['date']}') ?? date;
    validUntil = DateTime.tryParse('${d['validUntil']}') ?? validUntil;
    for (final i in (d['items'] as List?) ?? const []) {
      final item = i as Map;
      cart.add(
        CartLine(
          id: const Uuid().v4(),
          productId: '${item['productId'] ?? ''}',
          name: '${item['productName'] ?? item['name'] ?? ''}',
          sku: '${item['sku'] ?? ''}',
          description: '${item['notes'] ?? ''}'.isEmpty
              ? null
              : '${item['notes']}',
          qty: (item['quantity'] as num?)?.toDouble() ?? 1,
          count: (item['count'] as num?)?.toInt() ?? 0,
          unitPrice: (item['unitPrice'] as num?)?.toDouble() ?? 0,
          discountPct: (item['discountPct'] as num?)?.toDouble() ?? 0,
          unitName: '${item['unitName'] ?? 'Pcs'}',
          manualPriceOverride: true,
          productRaw: {
            'productUnitId': item['productUnitId'],
            'taxRate': item['taxRate'],
            'salesConversionFactor': item['conversionFactor'] ?? 1,
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final c in [
      ...transport.values,
      customer,
      billingName,
      billingNumber,
      reference,
      notes,
      terms,
      shipping,
      packaging,
      adjustment,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadConfig() async {
    setState(() => configError = null);
    try {
      final session =
          AuthController.instance.session ??
          await AuthStore.instance.getValidSession();
      if (session == null) throw StateError('Sign in again.');
      final res = await ApiClient.instance.authRequest(
        session.accessToken,
        'GET',
        '${widget.kind.endpoint}/config',
        companyIdOverride: company,
      );
      final data = res.data;
      final settings = await PosDataService.instance.getPosSettings();
      if (!mounted) return;
      if (!res.success || data is! Map) throw StateError(res.message);

      setState(() {
        configReady = true;
        charges = PrintPreferenceService.flags(settings);
        currency = (data['currency'] ?? 'PKR').toString();
        taxEnabled = data['taxEnabled'] == true;
        inclusive = data['inclusive'] == true;
      });
    } catch (e) {
      if (mounted)
        setState(
          () => configError = 'Could not load tax and currency settings. $e',
        );
    }
  }

  PosProduct _mapProduct(Map<String, dynamic> p, {double? stock}) {
    final itemType = (p['itemType'] ?? 'READY_ITEM').toString().toUpperCase();
    final isMenu = itemType == 'MENU_ITEM' || itemType == 'MODIFIER';
    final salesUnit =
        (p['salesUnitName'] ??
                p['salesUnit'] ??
                p['unitName'] ??
                p['unit'] ??
                p['stockUnitName'] ??
                p['stockUnit'] ??
                'Pcs')
            .toString();
    return PosProduct(
      id: (p['id'] ?? p['_id'] ?? '').toString(),
      name: (p['name'] ?? 'Product').toString(),
      sku: (p['sku'] ?? '').toString(),
      barcode: (p['barcode'] ?? p['barcodeNumber'] ?? '').toString(),
      qrCode: (p['qrCode'] ?? p['qr_code'] ?? '').toString(),
      categoryId: () {
        for (final key in ['subcategoryId', 'subCategoryId', 'categoryId']) {
          final v = (p[key] ?? '').toString().trim();
          if (v.isNotEmpty && v.toLowerCase() != 'null') return v;
        }
        return '';
      }(),
      price: double.tryParse('${p['sellingPrice'] ?? p['price'] ?? 0}') ?? 0,
      wholesalePrice:
          double.tryParse(
            '${p['wholesalePrice'] ?? p['wholesale_price'] ?? 0}',
          ) ??
          0,
      minWholesaleQty:
          double.tryParse(
            '${p['minWholesaleQty'] ?? p['min_wholesale_qty'] ?? p['wholesaleMinQty'] ?? 0}',
          ) ??
          0,
      stock: sellableStockQty(p, stock ?? MasterSqliteDb.parseStockOf(p)),
      trackStock: isMenu
          ? false
          : (p['trackStock'] != false && p['trackInventory'] != false),
      itemType: itemType,
      salesUnit: salesUnit.isEmpty ? 'Pcs' : salesUnit,
      showInPos: p['showInPos'] != false && itemType != 'INGREDIENT',
      allowFractionalQty:
          p['allowFractionalQty'] == true ||
          isFractionalUnitName(salesUnit) ||
          isFractionalUnitName(
            (p['stockUnitName'] ?? p['stockUnit'] ?? p['unit'] ?? '')
                .toString(),
          ),
      image:
          (p['mainImage'] ??
                  p['image'] ??
                  (p['images'] is List && (p['images'] as List).isNotEmpty
                      ? (p['images'] as List).first
                      : '') ??
                  '')
              .toString(),
      raw: p,
    );
  }

  Future<Map<String, dynamic>> _createCustomer(
    String name,
    String phone,
  ) async {
    final result = await PosDataService.instance.createCustomer({
      'name': name,
      'phone': phone,
    });
    if (!result.success || result.data is! Map) {
      throw StateError(result.message);
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

  Future<void> _addItem({CartLine? editing, bool scan = false}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullSaleItemPage(
          editing: editing,
          scan: scan,
          create: null,
          product: _mapProduct,
          available: (_) => double.infinity,
          save: (line) {
            if (!mounted) return;
            setState(() {
              if (editing == null) {
                cart.add(line);
              } else {
                final index = cart.indexOf(editing);
                if (index >= 0) cart[index] = line;
              }
            });
          },
        ),
      ),
    );
  }

  Future<void> _addCustomItem() async {
    final name = TextEditingController(),
        qty = TextEditingController(text: '1'),
        rate = TextEditingController(),
        desc = TextEditingController();
    final line = await showDialog<CartLine>(
      context: context,
      builder: (dialog) {
        final form = GlobalKey<FormState>();
        return AlertDialog(
          title: const Text('Custom item'),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: saleField('Item name'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Enter a name.' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: qty,
                        decoration: saleField('Quantity'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0
                            ? null
                            : 'Invalid',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: rate,
                        decoration: saleField('Rate'),
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        validator: (v) => (double.tryParse(v ?? '') ?? -1) >= 0
                            ? null
                            : 'Invalid',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: desc,
                  decoration: saleField('Description (optional)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (!form.currentState!.validate()) return;
                Navigator.pop(
                  dialog,
                  CartLine(
                    id: const Uuid().v4(),
                    productId: '',
                    name: name.text.trim(),
                    description: desc.text.trim().isEmpty
                        ? null
                        : desc.text.trim(),
                    qty: double.parse(qty.text),
                    unitPrice: double.tryParse(rate.text) ?? 0,
                    unitName: 'Pcs',
                  ),
                );
              },
              child: const Text('Add'),
            ),
          ],
        );
      },
    );
    name.dispose();
    qty.dispose();
    rate.dispose();
    desc.dispose();
    if (line != null && mounted) setState(() => cart.add(line));
  }

  String _d(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  double _money(double v) => (v * 100).round() / 100;
  double get _subtotal => _money(cart.fold(0.0, (s, l) => s + l.lineTotal));
  double _taxRate(CartLine l) =>
      taxEnabled ? double.tryParse('${l.productRaw?['taxRate'] ?? 0}') ?? 0 : 0;
  double get _taxTotal => _money(
    cart.fold(0.0, (s, l) {
      final rate = _taxRate(l);
      if (rate <= 0) return s;
      return s +
          (inclusive
              ? l.lineTotal - l.lineTotal / (1 + rate / 100)
              : l.lineTotal * rate / 100);
    }),
  );
  double get _discount =>
      _money(invoiceDiscount.amount(_subtotal).clamp(0, _subtotal).toDouble());
  double get _shipping => double.tryParse(shipping.text) ?? 0;
  double get _packaging => double.tryParse(packaging.text) ?? 0;
  double get _adjustment => double.tryParse(adjustment.text) ?? 0;
  double get _total => _money(
    _subtotal -
        _discount +
        (inclusive ? 0 : _taxTotal) +
        _shipping +
        _packaging +
        _adjustment,
  );

  Future<void> _pick({required bool valid}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: valid ? validUntil : date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => valid ? validUntil = picked : date = picked);
    }
  }

  Future<void> _save() async {
    if (saving) return;
    if (customerId == null) {
      setState(() => error = 'Select a customer.');
      return;
    }
    if (cart.isEmpty) {
      setState(() => error = 'Add at least one item.');
      return;
    }
    if (_d(validUntil).compareTo(_d(date)) < 0) {
      setState(() => error = 'End date precedes the document date.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final session =
          AuthController.instance.session ??
          await AuthStore.instance.getValidSession();
      if (session == null || company != ApiClient.instance.activeCompanyId) {
        throw StateError('Reopen this page for the active company.');
      }
      final res = await ApiClient.instance.authRequest(
        session.accessToken,
        _editMode ? 'PUT' : 'POST',
        _editMode
            ? '${widget.kind.endpoint}/${widget.edit!['id']}'
            : widget.kind.endpoint,
        companyIdOverride: company,
        body: {
          'requestId': requestId,
          if (widget.kind == OrderDocumentKind.deliveryNote)
            'transport': transport.map((k, v) => MapEntry(k, v.text.trim())),
          'date': _d(date),
          'validUntil': _d(validUntil),
          'customerId': customerId,
          'billingName': billingName.text.trim(),
          'billingNumber': billingNumber.text.trim(),
          'reference': reference.text.trim(),
          'notes': notes.text.trim(),
          'terms': terms.text.trim(),
          'discountTotal': _discount,
          'shipping': _shipping,
          if (widget.kind != OrderDocumentKind.estimate) ...{
            'packaging': _packaging,
            'adjustment': _adjustment,
          },
          'items': [
            for (final l in cart)
              {
                'productId': l.productId,
                'isCustom': l.productId.isEmpty,
                'name': l.name,
                'quantity': l.qty,
                'count': l.count,
                'unitPrice': l.unitPrice,
                'unitName': l.unitName,
                'productUnitId':
                    l.productRaw?['productUnitId'] ?? l.productRaw?['unitId'],
                'discountPct': double.parse(l.discountPct.toStringAsFixed(10)),
                'taxRate': _taxRate(l),
                'notes': l.description,
              },
          ],
        },
      );
      if (!mounted) return;
      if (!res.success || res.data is! Map) {
        throw StateError(res.message.isEmpty ? 'Could not save.' : res.message);
      }
      Navigator.pop(context, Map<String, dynamic>.from(res.data as Map));
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e.toString().replaceFirst(RegExp(r'^\w+: '), '');
        });
      }
    }
  }

  static const _muted = Color(0xff8a8fa3);
  static const _border = Color(0xffe3e6ee);

  InputDecoration _field(String label, {IconData? icon}) {
    OutlineInputBorder side(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _muted, fontSize: 14),
      prefixIcon: icon == null ? null : Icon(icon, size: 20, color: _muted),
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
      border: side(_border),
      enabledBorder: side(_border),
      focusedBorder: side(blue, 1.5),
    );
  }

  Widget _input(
    TextEditingController c,
    String label, {
    IconData? icon,
    TextInputType? keyboard,
    int lines = 1,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: TextField(
      controller: c,
      decoration: _field(label, icon: icon),
      keyboardType: keyboard,
      minLines: 1,
      maxLines: lines,
      onChanged: onChanged,
    ),
  );

  Widget _date(String label, DateTime value, {required bool valid}) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _pick(valid: valid),
      child: InputDecorator(
        decoration: _field(label, icon: Icons.calendar_today_outlined),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(_d(value), style: const TextStyle(color: ink)),
        ),
      ),
    ),
  );

  Widget _section(String title, IconData icon, List<Widget> children) =>
      Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 19, color: blue),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      );

  Widget _itemTile(CartLine l) => InkWell(
    onTap: () => _addItem(editing: l),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${l.qty} ${l.unitName} × $currency ${l.unitPrice.toStringAsFixed(2)}'
                  '${l.discount.value > 0 ? ' · ${l.discount.label}' : ''}'
                  '${l.description != null ? '\n${l.description}' : ''}',
                  style: const TextStyle(color: _muted, fontSize: 12.5),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$currency ${l.lineTotal.toStringAsFixed(2)}',
            style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          IconButton(
            tooltip: 'Remove item',
            icon: const Icon(Icons.close, size: 18, color: Colors.redAccent),
            onPressed: () => setState(() => cart.remove(l)),
          ),
        ],
      ),
    ),
  );

  Future<void> _editDiscount() async {
    final d = await showSaleDiscountSheet(
      context,
      itemName: '${widget.kind.title} discount',
      base: _subtotal,
      initial: invoiceDiscount,
    );
    if (mounted && d != null) setState(() => invoiceDiscount = d);
  }

  Widget _totalRow(String label, double value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: _muted)),
        Text(
          '$currency ${value.toStringAsFixed(2)}',
          style: const TextStyle(color: ink, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = widget.kind.title;
    final delivery = widget.kind == OrderDocumentKind.deliveryNote;
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
    );
    return Scaffold(
      backgroundColor: const Color(0xfff3f5f9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: ink,
        titleSpacing: 0,
        title: Text(
          'New $title',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(10),
        children: [
          if (configError != null)
            ListTile(
              title: Text(configError!),
              trailing: TextButton(
                onPressed: _loadConfig,
                child: const Text('Retry'),
              ),
            ),
          if (!configReady && configError == null)
            const LinearProgressIndicator(),
          _section('Customer', Icons.person_outline, [
            CartCustomerSearch(
              controller: customer,
              decoration: _field('Search customer', icon: Icons.search),
              search: (q) => PosDataService.instance.loadCustomers(query: q),
              createCustomer: AuthController.instance.canViewNavIndex(5)
                  ? _createCustomer
                  : null,
              onSelected: (name, id) => setState(() => customerId = id),
              onRecord: (record) => setState(() {
                billingName.text = (record['name'] ?? '').toString();
                billingNumber.text = (record['phone'] ?? '').toString();
              }),
            ),
            if (customerId != null) ...[
              _input(billingName, 'Billing name', icon: Icons.badge_outlined),
              _input(
                billingNumber,
                'Billing number',
                icon: Icons.phone_outlined,
                keyboard: TextInputType.phone,
              ),
            ],
          ]),
          _section('Details', Icons.description_outlined, [
            Row(
              children: [
                _date('$title date', date, valid: false),
                const SizedBox(width: 10),
                _date(
                  delivery ? 'Delivery date' : 'Valid until',
                  validUntil,
                  valid: true,
                ),
              ],
            ),
            _input(reference, 'Reference (optional)', icon: Icons.tag),
          ]),
          if (delivery)
            _section('Transport', Icons.local_shipping_outlined, [
              for (final f in {
                'transportName': 'Transport name',
                'rider': 'Rider name',
                'location': 'Delivery location',
              }.entries)
                _input(transport[f.key]!, f.value),
            ]),
          _section('Items (${cart.length})', Icons.inventory_2_outlined, [
            if (cart.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Add a product, scan it, or enter a custom item.',
                  style: TextStyle(color: _muted),
                ),
              ),
            for (final l in cart) _itemTile(l),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      shape: buttonShape,
                    ),
                    onPressed: _addItem,
                    icon: const Icon(Icons.add),
                    label: const Text('Add items'),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Scan item',
                  style: IconButton.styleFrom(shape: buttonShape),
                  onPressed: () => _addItem(scan: true),
                  icon: const Icon(Icons.qr_code_scanner, color: blue),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: blue,
                    shape: buttonShape,
                  ),
                  onPressed: _addCustomItem,
                  child: const Text('Custom'),
                ),
              ],
            ),
          ]),
          _section('Summary', Icons.receipt_long_outlined, [
            _totalRow('Subtotal', _subtotal),
            if (_discount > 0) _totalRow('Discount', -_discount),
            if (taxEnabled && _taxTotal > 0) _totalRow('Tax', _taxTotal),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _editDiscount,
                icon: const Icon(Icons.discount_outlined, size: 18),
                label: Text(
                  invoiceDiscount.value > 0
                      ? 'Discount: ${invoiceDiscount.label}'
                      : 'Add discount',
                ),
              ),
            ),
            for (final charge in {
              'shipping': shipping,
              'packaging': packaging,
              'adjustment': adjustment,
            }.entries)
              if (widget.kind == OrderDocumentKind.estimate
                  ? charge.key == 'shipping'
                  : charges[charge.key] == true)
                _input(
                  charge.value,
                  PrintPreferenceService.labels[charge.key]!,
                  keyboard: TextInputType.numberWithOptions(
                    decimal: true,
                    signed: charge.key == 'adjustment',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
          ]),
          _section('Notes & terms', Icons.notes, [
            _input(notes, 'Notes (optional)', lines: 3),
            _input(terms, 'Terms (optional)', lines: 3),
          ]),
        ],
      ),
      bottomNavigationBar: Material(
        color: Colors.white,
        elevation: 8,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(color: _muted, fontSize: 12),
                        ),
                        Text(
                          '$currency ${_total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            color: ink,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      shape: buttonShape,
                      minimumSize: const Size(170, 50),
                    ),
                    onPressed: saving || !configReady ? null : _save,
                    child: Text(
                      saving
                          ? 'Saving…'
                          : '${_editMode ? 'Update' : 'Save'} ${title.toLowerCase()}',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}