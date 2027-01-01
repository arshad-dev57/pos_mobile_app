import '../widgets/sale_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/pos_data_service.dart';
import '../services/print_preference_service.dart';
import '../widgets/cart_customer_search.dart';
import '../widgets/sale_discount_sheet.dart';
import 'additional_charges_screen.dart';

double _round(double value) => (value * 100).round() / 100;
String _rs(num value) => 'Rs ${value.toStringAsFixed(2)}';

String _lineRate(Map<String, dynamic> item) {
  final unit = (item['unitName'] ?? '').toString().trim();
  final qty = [item['quantity'], if (unit.isNotEmpty) unit].join(' ');
  return "$qty × ${_rs(item['unitPrice'])}";
}

class InvoiceDraft {
  InvoiceDraft({required this.credit, required this.discount});
  bool credit;
  double discount;
  bool editedDiscount = false;
  SaleDiscount? discountChoice;
  double taxRate = 0;
  double received = 0;
  bool receivePartial = false;
  String method = 'Cash';
  String? secondMethod;
  double secondAmount = 0;
  String note = '';
  String billingName='',billingNumber='';
  final transport = <String, String>{};
  final charges = <String, double>{};

  double tax(double subtotal) => _round((subtotal - discount) * taxRate / 100);
  double total(double subtotal) => _round(
    subtotal -
        discount +
        tax(subtotal) +
        charges.values.fold<double>(0, (sum, v) => sum + v),
  );
  double paid(double subtotal) =>
      credit ? (receivePartial ? received : 0) : total(subtotal);
  double due(double subtotal) => _round(total(subtotal) - paid(subtotal));
  List<Map<String, dynamic>> payments(double subtotal) {
    final amount = paid(subtotal);
    final second = secondMethod == null ? 0.0 : secondAmount;
    return [
      if (amount > second || total(subtotal) == 0)
        {
          'paymentMethod': method,
          'amount': _round(amount - second),
          'reference': '',
        },
      if (second > 0)
        {'paymentMethod': secondMethod, 'amount': second, 'reference': ''},
      if (due(subtotal) > 0)
        {'paymentMethod': 'Credit', 'amount': due(subtotal), 'reference': ''},
    ];
  }
}

class InvoiceCheckoutScreen extends StatefulWidget {
  const InvoiceCheckoutScreen({
    super.key,
    required this.draft,
    required this.items,
    required this.subtotal,
    required this.invoiceNumber,
    required this.flags,
    required this.taxEnabled,
    required this.customer,
    required this.onCustomer,
    required this.onSubmit,
    required this.canConfigure,
    this.createCustomer,
    this.onEdit,
    this.onAddItems,
    this.onScan,
    this.onMobileMode,
    this.onChargeSettings,
    this.onPrice,
    this.onDiscount,
    this.lineDiscounts = const [],
    this.onRemove,
    this.onStepQty,
    this.partyBalance,
    this.onBalance,
    this.onRecord,
    this.showTransport = false,
    this.editDate,
    this.purchase = false,
    this.searchSuppliers,
  });
  final void Function(int index, SaleDiscount discount)? onDiscount;
  final List<SaleDiscount> lineDiscounts;
  final ValueChanged<int>? onEdit;
  final VoidCallback? onAddItems, onScan, onMobileMode;
  final ValueChanged<Map<String, bool>>? onChargeSettings;
  final void Function(int index, double price)? onPrice;
  final ValueChanged<int>? onRemove;
  final void Function(int index, double delta)? onStepQty;
  final InvoiceDraft draft;
  final List<Map<String, dynamic>> items;
  final double subtotal;
  final String invoiceNumber;
  final Map<String, bool> flags;
  final bool taxEnabled, canConfigure;
  final String? customer;
  final double? partyBalance;
  final ValueChanged<double?>? onBalance;
  final ValueChanged<Map<String, dynamic>>? onRecord;
  final bool showTransport;
  final DateTime? editDate;
  final bool purchase;
  final Future<List<Map<String, dynamic>>> Function(String)? searchSuppliers;
  final void Function(String?, String?) onCustomer;
  final Future<Map<String, dynamic>> Function(String, String)? createCustomer;
  final Future<void> Function(bool) onSubmit;

  @override
  State<InvoiceCheckoutScreen> createState() => _InvoiceCheckoutScreenState();
}

class _InvoiceCheckoutScreenState extends State<InvoiceCheckoutScreen> {
  static const blue = Color(0xff0075ce), green = Color(0xff008866);
  static const methods = ['Cash', 'Card', 'Bank transfer', 'Mobile wallet'];
  final search = TextEditingController();
  final _deliveryDateCtrl = TextEditingController();
  final form = GlobalKey<FormState>();
  InvoiceDraft get d => widget.draft;
  double get subtotal => widget.subtotal;
  late String? customer = widget.customer;
  late double? balance = widget.partyBalance;
  void updateBalance(double? value) {
    balance = value;
    widget.onBalance?.call(value);
  }

  bool busy = false, expanded = true;

  void _updateDiscount() {
    final chosen = d.discountChoice;
    if (chosen != null) d.discount = chosen.amount(subtotal);
  }

  Future<void> _editTotalDiscount() async {
    final chosen = await showSaleDiscountSheet(
      context,
      base: subtotal,
      initial:
          d.discountChoice ??
          SaleDiscount(d.discount, percent: d.discount == 0),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      d.editedDiscount = true;
      d.discountChoice = chosen;
      _updateDiscount();
    });
  }

  SaleDiscount _lineDiscount(int i) {
    final item = widget.items[i];
    final choice = i < widget.lineDiscounts.length
        ? widget.lineDiscounts[i]
        : SaleDiscount((item['discountPct'] as num?)?.toDouble() ?? 0);
    if (choice.percent) return choice;
    final gross = (item['quantity'] as num) * (item['unitPrice'] as num);
    return SaleDiscount(choice.amount(gross.toDouble()), percent: false);
  }

  Future<void> _editLineDiscount(int i) async {
    final item = widget.items[i];
    final gross = (item['quantity'] as num) * (item['unitPrice'] as num);
    final chosen = await showSaleDiscountSheet(
      context,
      itemName: item['name'].toString(),
      base: gross.toDouble(),
      initial: _lineDiscount(i),
    );
    if (mounted && chosen != null) widget.onDiscount?.call(i, chosen);
  }

  @override
  void initState() {
    super.initState();
    _updateDiscount();
    _deliveryDateCtrl.text = d.transport['Delivery Date'] ?? '';
    applyFlags(widget.flags);
    if (!widget.taxEnabled) d.taxRate = 0;
  }

  @override
  void dispose() {
    search.dispose();
    _deliveryDateCtrl.dispose();
    super.dispose();
  }

  DateTime? _parseDeliveryDate(String raw) {
    final parts = raw.trim().split('/');
    if (parts.length == 3) {
      final day = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final year = int.tryParse(parts[2]);
      if (day != null && month != null && year != null) {
        return DateTime(year, month, day);
      }
    }
    return DateTime.tryParse(raw.trim());
  }

  Future<void> _pickDeliveryDate() async {
    final now = DateTime.now();
    final initial = _parseDeliveryDate(_deliveryDateCtrl.text) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    final formatted =
        '${picked.day.toString().padLeft(2, '0')}/${picked.month.toString().padLeft(2, '0')}/${picked.year}';
    setState(() {
      _deliveryDateCtrl.text = formatted;
      d.transport['Delivery Date'] = formatted;
    });
  }

  @override
  void didUpdateWidget(InvoiceCheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateDiscount();
  }

  void applyFlags(Map<String, bool> flags) {
    d.charges.removeWhere((k, _) => flags[k] != true);
    for (final k in PrintPreferenceService.labels.keys) {
      if (flags[k] == true) d.charges.putIfAbsent(k, () => 0);
    }
  }

  Future<void> settings() async {
    final next = await openChargeSettings(context);
    if (mounted && next != null) {
      widget.onChargeSettings?.call(next);
      setState(() => applyFlags(next));
    }
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  Future<void> save(bool another) async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (widget.items.isEmpty) return message('Add an item before saving.');
    if (search.text.trim().isNotEmpty) {
      return message(
        widget.purchase
            ? 'Select a supplier from the search.'
            : 'Select a customer or clear the search.',
      );
    }
    if (widget.purchase && customer == null)
      return message('Select a supplier.');
    if (!widget.purchase && d.credit && customer == null) {
      return message('Select a customer for a credit sale.');
    }
    if (d.discount > subtotal || d.total(subtotal) < 0) {
      return message('Check the discount and adjustment.');
    }
    if (d.due(subtotal) < 0) {
      return message('Received cannot exceed the invoice total.');
    }
    if (d.secondMethod != null &&
        (d.secondMethod == d.method ||
            d.secondAmount <= 0 ||
            d.secondAmount >= d.paid(subtotal))) {
      return message(
        'Choose two different payment types and split the received amount.',
      );
    }
    setState(() => busy = true);
    try {
      await widget.onSubmit(another);
    } catch (_) {
      if (mounted) message('Could not save invoice. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget panel(List<Widget> children, {Color color = Colors.white}) =>
      Container(
        decoration: salePanel(color),
        padding: EdgeInsets.symmetric(
          horizontal: MediaQuery.sizeOf(context).width < 360 ? 6 : 14,
          vertical: 14,
        ),
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
  Widget pair(String label, String value, {Color? color, bool bold = false}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: color,
                  fontWeight: bold ? FontWeight.w700 : null,
                ),
              ),
            ),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: color,
                  fontWeight: bold ? FontWeight.w700 : null,
                ),
              ),
            ),
          ],
        ),
      );
  Widget amount(
    String label,
    double initial,
    ValueChanged<double> update, {
    bool signed = false,
    bool rate = false,
  }) => Padding(
    key: ValueKey('$label-$rate'),
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(flex: 4, child: Text(label)),
        Expanded(
          flex: 7,
          child: TextFormField(
            initialValue: initial == 0 ? '' : initial.toStringAsFixed(2),
            textAlign: TextAlign.end,
            keyboardType: TextInputType.numberWithOptions(
              decimal: true,
              signed: signed,
            ),
            inputFormatters: [
              TextInputFormatter.withFunction(
                (old, next) =>
                    RegExp(
                      signed
                          ? r'^-?\d{0,9}(\.\d{0,2})?$'
                          : r'^\d{0,9}(\.\d{0,2})?$',
                    ).hasMatch(next.text)
                    ? next
                    : old,
              ),
            ],
            decoration: saleField(null).copyWith(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              hintText: '0.00',
              prefixText: rate ? '%  ' : 'Rs  ',
            ),
            validator: (text) {
              if (text == null || text.isEmpty) return null;
              final n = double.tryParse(text);
              if (n == null || (rate && n > 100)) return 'Invalid amount';
              return null;
            },
            onChanged: (v) => setState(() => update(double.tryParse(v) ?? 0)),
          ),
        ),
      ],
    ),
  );
  Widget payment(String method, ValueChanged<String> change) =>
      DropdownButtonFormField<String>(
        key: ValueKey(method),
        initialValue: method,
        isExpanded: true,
        decoration: saleField(
          'Payment Type',
        ).copyWith(prefixIcon: Icon(Icons.payments_outlined, color: green)),
        items: [
          for (final m in {...methods, method})
            DropdownMenuItem(value: m, child: Text(m)),
        ],
        onChanged: (m) => setState(() => change(m!)),
      );
  Future<void> _editPrice(int index) async {
    final item = widget.items[index];
    final form = GlobalKey<FormState>();
    var value = (item['unitPrice'] as num).toStringAsFixed(2);
    final price = await showDialog<double>(
      context: context,
      builder: (ctx) {
        void apply() {
          if (form.currentState!.validate()) {
            Navigator.pop(ctx, double.parse(value));
          }
        }

        return AlertDialog(
          title: Text("Edit price · ${item['name']}"),
          scrollable: true,
          content: Form(
            key: form,
            child: TextFormField(
              initialValue: value,
              autofocus: true,
              selectAllOnFocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: saleField('Unit price').copyWith(prefixText: 'Rs '),
              onChanged: (text) => value = text.trim(),
              validator: (_) {
                final amount = double.tryParse(value);
                if (!RegExp(
                      r'^(?:[0-9]+(?:\.[0-9]{0,2})?|\.[0-9]{1,2})$',
                    ).hasMatch(value) ||
                    amount == null ||
                    !amount.isFinite) {
                  return 'Enter a valid price';
                }
                return null;
              },
              onFieldSubmitted: (_) => apply(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: apply, child: const Text('Update price')),
          ],
        );
      },
    );
    if (mounted && price != null) widget.onPrice?.call(index, price);
  }

  @override
  Widget build(BuildContext context) {
    final date = widget.editDate ?? DateTime.now();
    final qty = widget.items.fold<double>(
      0,
      (s, item) => s + (item['quantity'] as num).toDouble(),
    );
    final total = d.total(subtotal);
    final paid = d.paid(subtotal);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        backgroundColor: const Color(0xfff3f6fa),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          centerTitle: false,
          titleSpacing: 0,
          title: Text(
            widget.purchase
                ? 'Purchase Invoice'
                : widget.editDate == null
                ? 'Sale'
                : 'Edit Sale',
            style: const TextStyle(fontSize: 18),
          ),
          actions: [
            Container(
              decoration: BoxDecoration(
                color: const Color(0xffedeef1),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  for (final isCredit in [true, false])
                    InkWell(
                      onTap: busy
                          ? null
                          : () => setState(() {
                              d.credit = isCredit;
                              d.secondMethod = null;
                            }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: d.credit == isCredit
                              ? green
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          isCredit ? 'Credit' : 'Cash',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: d.credit == isCredit
                                ? Colors.white
                                : Colors.black54,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (widget.onMobileMode != null)
              SaleMenu(
                tooltip: 'Sale settings',
                enabled: !busy,

                onSelected: (v) {
                  if (v == 'mobile') widget.onMobileMode!();
                  if (v == 'charges') settings();
                },
                full: true,
                canConfigure: widget.canConfigure,
              )
            else if (widget.canConfigure)
              IconButton(
                tooltip: 'Additional Charges',
                onPressed: busy ? null : settings,
                icon: const Icon(Icons.settings_outlined),
              ),
          ],
        ),
        body: AbsorbPointer(
          absorbing: busy,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                children: [
                  panel([
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Invoice No.',
                                style: TextStyle(color: Colors.black54),
                              ),
                              Text(widget.invoiceNumber),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Date',
                                style: TextStyle(color: Colors.black54),
                              ),
                              Text(
                                "${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}",
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ]),
                  panel([
                    if (customer != null && balance != null)
                      pair('Party Balance', _rs(balance!), color: green),
                    if (customer != null)
                      InputDecorator(
                        decoration:
                            saleField(
                              widget.purchase ? 'Supplier' : 'Customer',
                            ).copyWith(
                              prefixIcon: const Icon(Icons.person_outline),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.close),
                                onPressed: () {
                                  updateBalance(null);
                                  widget.onCustomer(null, null);
                                  setState(() => customer = null);
                                },
                              ),
                            ),
                        child: Text(customer!),
                      )
                    else
                      CartCustomerSearch(
                        controller: search,
                        decoration:
                            saleField(
                              widget.purchase
                                  ? 'Supplier *'
                                  : d.credit
                                  ? 'Customer *'
                                  : 'Customer',
                            ).copyWith(
                              prefixIcon: const Icon(Icons.person_outline),
                              hintText: widget.purchase
                                  ? 'Search supplier'
                                  : 'Walk-in Customer',
                            ),
                        search:
                            widget.searchSuppliers ??
                            (q) =>
                                PosDataService.instance.loadCustomers(query: q),
                        createCustomer: widget.createCustomer,
                        onBalance: updateBalance,
                        onRecord: widget.onRecord,
                        onSelected: (name, id) {
                          widget.onCustomer(name, id);
                          setState(() => customer = name);
                        },
                      ),
                    const SizedBox(height: 14),
                    if(customer!=null && !widget.purchase)...[
                      TextFormField(key:ValueKey('billing-name-$customer'),initialValue:d.billingName,
                        decoration:saleField('Billing name'),onChanged:(s)=>d.billingName=s),
                      const SizedBox(height:10),
                      TextFormField(key:ValueKey('billing-number-$customer'),initialValue:d.billingNumber,
                        keyboardType:TextInputType.phone,decoration:saleField('Billing number'),onChanged:(s)=>d.billingNumber=s),
                      const SizedBox(height:14),
                    ],
                    if (widget.items.isNotEmpty) ...[
                      Material(
                        color: const Color(0xff267fc3),
                        borderRadius: BorderRadius.circular(7),
                        child: InkWell(
                          onTap: () => setState(() => expanded = !expanded),
                          child: Padding(
                            padding: const EdgeInsets.all(9),
                            child: Row(
                              children: [
                                Icon(
                                  expanded
                                      ? Icons.expand_circle_down
                                      : Icons.chevron_right,
                                  color: Colors.white,
                                  size: 18,
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'Billed Items',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (expanded)
                        for (final (i, item) in widget.items.indexed)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            margin: const EdgeInsets.only(top: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xfff6f7f9),
                              borderRadius: BorderRadius.circular(9),
                              border: Border.all(
                                color: const Color(0xffe0e4e9),
                              ),
                            ),
                            child: Column(
                              children: [
                                pair(
                                  '#${i + 1}  ${item['name']}',
                                  _rs(item['lineTotal']),
                                  bold: true,
                                ),
                                if (item['count'] != null)
                                  pair('Count', '${item['count']}'),
                                Row(
                                  children: [
                                    Expanded(
                                      child:
                                          widget.onPrice != null &&
                                              item['deal'] == null
                                          ? InkWell(
                                              onTap: busy
                                                  ? null
                                                  : () => _editPrice(i),
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 12,
                                                    ),
                                                child: Text(
                                                  _lineRate(item),
                                                  style: const TextStyle(
                                                    color: blue,
                                                    decoration: TextDecoration
                                                        .underline,
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Text(
                                              _lineRate(item),
                                              style: const TextStyle(
                                                color: Colors.black54,
                                              ),
                                            ),
                                    ),
                                    if (widget.onStepQty != null &&
                                        item['deal'] == null) ...[
                                      IconButton(
                                        tooltip: 'Decrease quantity',
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: const Icon(
                                          Icons.remove_circle_outline,
                                          size: 20,
                                          color: blue,
                                        ),
                                        onPressed: busy
                                            ? null
                                            : () => widget.onStepQty!(i, -1),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                        ),
                                        child: Text(
                                          '${item['quantity']}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Increase quantity',
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: const Icon(
                                          Icons.add_circle_outline,
                                          size: 20,
                                          color: blue,
                                        ),
                                        onPressed: busy
                                            ? null
                                            : () => widget.onStepQty!(i, 1),
                                      ),
                                    ],
                                    if (widget.onEdit != null &&
                                        item['deal'] == null)
                                      IconButton(
                                        tooltip: 'Edit quantity and price',
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 19,
                                          color: blue,
                                        ),
                                        onPressed: busy
                                            ? null
                                            : () => widget.onEdit!(i),
                                      ),
                                    if (widget.onRemove != null)
                                      IconButton(
                                        tooltip: item['deal'] == null
                                            ? 'Remove item'
                                            : 'Remove deal',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 20,
                                          color: Colors.red,
                                        ),
                                        onPressed: busy
                                            ? null
                                            : () => widget.onRemove!(i),
                                      ),
                                  ],
                                ),
                                if (widget.onDiscount != null &&
                                    item['deal'] == null)
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton.icon(
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            _lineDiscount(i).value > 0
                                            ? green
                                            : blue,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                        ),
                                      ),
                                      onPressed: busy
                                          ? null
                                          : () => _editLineDiscount(i),
                                      icon: const Icon(
                                        Icons.discount_outlined,
                                        size: 17,
                                      ),
                                      label: Text(
                                        _lineDiscount(i).value > 0
                                            ? 'Discount · ${_lineDiscount(i).label}'
                                            : 'Add discount',
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      const SizedBox(height: 10),
                      pair(
                        'Total Qty  ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2)}',
                        'Subtotal  ${_rs(subtotal)}',
                        bold: true,
                      ),
                      if (!widget.purchase)
                        InkWell(
                          onTap: busy ? null : _editTotalDiscount,
                          child: pair(
                            'Discount  ${_rs(d.discount)}',
                            'Tax  ${_rs(d.tax(subtotal))}',
                            color: blue,
                          ),
                        ),
                      if (widget.onAddItems != null)
                        pair(
                          'Total Count',
                          '${widget.items.fold<int>(0, (n, r) => n + (r['count'] as int? ?? 0))}',
                        ),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: busy
                                ? null
                                : widget.onAddItems ??
                                      () => Navigator.pop(context, true),
                            icon: const Icon(Icons.add_circle),
                            label: const Text('Add Items'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: blue,
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                          ),
                        ),
                        if (widget.onScan != null) ...[
                          const SizedBox(width: 10),
                          IconButton.outlined(
                            tooltip: 'Scan barcode or QR',
                            onPressed: busy ? null : widget.onScan,
                            icon: const Icon(
                              Icons.qr_code_scanner,
                              color: blue,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ]),
                  if (!widget.purchase && widget.items.isNotEmpty)
                    panel([
                      const Text(
                        'Tax, Discount & Charges',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const Divider(height: 24),
                      TextFormField(
                        key: ValueKey((d.discount, d.discountChoice?.label)),
                        readOnly: true,
                        enabled: !busy,
                        onTap: _editTotalDiscount,
                        initialValue:
                            d.discountChoice?.percent == true && d.discount > 0
                            ? '${d.discountChoice!.label}  ·  ${_rs(d.discount)}'
                            : _rs(d.discount),
                        decoration: saleField('Total discount').copyWith(
                          prefixIcon: const Icon(
                            Icons.discount_outlined,
                            color: blue,
                          ),
                          suffixIcon: const Icon(
                            Icons.keyboard_arrow_down,
                            color: blue,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (widget.taxEnabled) ...[
                        amount(
                          'Tax',
                          d.taxRate,
                          (v) => d.taxRate = v,
                          rate: true,
                        ),
                        pair('Tax amount', _rs(d.tax(subtotal))),
                      ],
                      for (final e in PrintPreferenceService.labels.entries)
                        if (d.charges.containsKey(e.key))
                          amount(
                            e.value,
                            d.charges[e.key]!,
                            (v) => d.charges[e.key] = v,
                            signed: e.key == 'adjustment',
                          ),
                    ]),
                  if (widget.items.isEmpty && widget.onAddItems != null)
                    panel([
                      pair('Total Amount', _rs(0), bold: true),
                    ], color: const Color(0xfff3f6fa))
                  else ...[
                    panel([
                      pair('Total Amount', _rs(total), bold: true),
                      if (!widget.purchase && d.credit)
                        Row(
                          children: [
                            Checkbox(
                              value: d.receivePartial,
                              onChanged: (v) => setState(() {
                                d.receivePartial = v!;
                                d.secondMethod = null;
                              }),
                            ),
                            const Expanded(child: Text('Payment received')),
                          ],
                        ),
                      if (d.credit && d.receivePartial)
                        amount('Received', d.received, (v) => d.received = v)
                      else
                        pair(widget.purchase ? 'Paid' : 'Received', _rs(paid)),
                      pair(
                        'Balance Due',
                        _rs(d.due(subtotal)),
                        color: green,
                        bold: true,
                      ),
                    ], color: const Color(0xfff8fafb)),
                    panel([
                      if (widget.purchase && !d.credit)
                        pair('Payment type', 'Cash'),
                      if (!widget.purchase &&
                          (!d.credit || d.receivePartial)) ...[
                        payment(d.method, (m) => d.method = m),
                        if (d.secondMethod == null)
                          TextButton.icon(
                            onPressed: () => setState(
                              () => d.secondMethod = d.method == 'Cash'
                                  ? 'Card'
                                  : 'Cash',
                            ),
                            icon: const Icon(Icons.add),
                            label: const Text('Add Payment Type'),
                          )
                        else ...[
                          pair(d.method, _rs(paid - d.secondAmount)),
                          Row(
                            children: [
                              Expanded(
                                child: payment(
                                  d.secondMethod!,
                                  (m) => d.secondMethod = m,
                                ),
                              ),
                              IconButton(
                                onPressed: () =>
                                    setState(() => d.secondMethod = null),
                                icon: const Icon(Icons.close),
                              ),
                            ],
                          ),
                          amount(
                            'Second amount',
                            d.secondAmount,
                            (v) => d.secondAmount = v,
                          ),
                        ],
                      ],
                      const SizedBox(height: 12),
                      if (widget.showTransport)
                        Material(
                          color: Colors.white,
                          child: ExpansionTile(
                            title: const Text('Transportation Details'),
                            leading: const Icon(
                              Icons.local_shipping_outlined,
                              color: blue,
                            ),
                            tilePadding: EdgeInsets.zero,
                            maintainState: true,
                            children: [
                              for (final label in [
                                'Transport Name',
                                'Rider Name',
                                'Delivery Date',
                                'Delivery Location',
                                'Contact Number',
                              ])
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: label == 'Delivery Date'
                                      ? TextFormField(
                                          controller: _deliveryDateCtrl,
                                          readOnly: true,
                                          onTap: _pickDeliveryDate,
                                          decoration: saleField(label).copyWith(
                                            hintText: 'dd/mm/yyyy',
                                            suffixIcon: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_deliveryDateCtrl
                                                    .text
                                                    .isNotEmpty)
                                                  IconButton(
                                                    tooltip: 'Clear date',
                                                    icon: const Icon(
                                                      Icons.close,
                                                      size: 18,
                                                    ),
                                                    onPressed: () =>
                                                        setState(() {
                                                          _deliveryDateCtrl
                                                              .clear();
                                                          d.transport.remove(
                                                            'Delivery Date',
                                                          );
                                                        }),
                                                  ),
                                                IconButton(
                                                  tooltip: 'Select date',
                                                  icon: const Icon(
                                                    Icons
                                                        .calendar_today_outlined,
                                                    size: 20,
                                                  ),
                                                  onPressed: _pickDeliveryDate,
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : TextFormField(
                                          initialValue: d.transport[label],
                                          maxLength: 80,
                                          keyboardType:
                                              label == 'Contact Number'
                                              ? TextInputType.phone
                                              : TextInputType.text,
                                          decoration: saleField(
                                            label,
                                          ).copyWith(counterText: ''),
                                          onChanged: (value) =>
                                              d.transport[label] = value.trim(),
                                        ),
                                ),
                            ],
                          ),
                        ),
                      TextFormField(
                        initialValue: d.note,
                        maxLines: 3,
                        decoration: saleField(
                          'Description',
                        ).copyWith(hintText: 'Add Note'),
                        onChanged: (v) => d.note = v,
                      ),
                    ]),
                  ],
                ],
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
                if (widget.editDate == null)
                  Expanded(
                    child: TextButton(
                      onPressed: busy ? null : () => save(true),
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
                    onPressed: busy ? null : () => save(false),
                    child: Text(
                      busy
                          ? 'Saving…'
                          : widget.editDate == null
                          ? 'Save'
                          : 'Update Sale',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
