import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/pos_data_service.dart';
import '../services/print_preference_service.dart';
import '../widgets/cart_customer_search.dart';
import 'additional_charges_screen.dart';

double _round(double value) => (value * 100).round() / 100;
String _rs(num value) => 'Rs ${value.toStringAsFixed(2)}';

class InvoiceDraft {
  InvoiceDraft({required this.credit, required this.discount});
  bool credit;
  double discount;
  bool editedDiscount = false;
  double taxRate = 0;
  double received = 0;
  bool receivePartial = false;
  String method = 'Cash';
  String? secondMethod;
  double secondAmount = 0;
  String note = '';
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
    this.onPrice,
    this.onRemove,
    this.onStepQty,
    this.partyBalance,
    this.onBalance,
    this.onRecord,
    this.showTransport = false,
    this.editDate,
  });
  final ValueChanged<int>? onEdit;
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
  final form = GlobalKey<FormState>();
  InvoiceDraft get d => widget.draft;
  double get subtotal => widget.subtotal;
  late String? customer = widget.customer;
  late double? balance = widget.partyBalance;
  void updateBalance(double? value) {
    balance = value;
    widget.onBalance?.call(value);
  }

  bool busy = false, expanded = true, percent = false;
  late double discountPct = subtotal == 0 ? 0 : d.discount * 100 / subtotal;
  @override
  void initState() {
    super.initState();
    applyFlags(widget.flags);
    if (!widget.taxEnabled) d.taxRate = 0;
  }

  @override
  void didUpdateWidget(InvoiceCheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (percent && oldWidget.subtotal != subtotal) {
      d.discount = _round(subtotal * discountPct / 100);
    }
  }

  void applyFlags(Map<String, bool> flags) {
    d.charges.removeWhere((k, _) => flags[k] != true);
    for (final k in PrintPreferenceService.labels.keys) {
      if (flags[k] == true) d.charges.putIfAbsent(k, () => 0);
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> settings() async {
    final next = await openChargeSettings(context);
    if (mounted && next != null) setState(() => applyFlags(next));
  }

  void message(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  Future<void> save(bool another) async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    if (search.text.trim().isNotEmpty) {
      return message('Select a customer or clear the search.');
    }
    if (d.credit && customer == null) {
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
        color: color,
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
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
            decoration: InputDecoration(
              isDense: true,
              hintText: '0.00',
              prefixText: rate ? '%  ' : 'Rs  ',
              border: const OutlineInputBorder(),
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
        decoration: const InputDecoration(
          labelText: 'Payment Type',
          prefixIcon: Icon(Icons.payments_outlined, color: green),
          border: OutlineInputBorder(),
        ),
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
              decoration: const InputDecoration(
                labelText: 'Unit price',
                prefixText: 'Rs ',
              ),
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
        backgroundColor: const Color(0xfff1f3f5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          centerTitle: false,
          titleSpacing: 0,
          title: Text(
            widget.editDate == null ? 'Sale' : 'Edit Sale',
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
            if (widget.canConfigure)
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
                        decoration: InputDecoration(
                          labelText: 'Customer',
                          border: const OutlineInputBorder(),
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
                        decoration: InputDecoration(
                          labelText: d.credit ? 'Customer *' : 'Customer',
                          hintText: 'Walk-in Customer',
                          border: const OutlineInputBorder(),
                        ),
                        search: (q) =>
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
                            border: Border.all(color: const Color(0xffe0e4e9)),
                          ),
                          child: Column(
                            children: [
                              pair(
                                '#${i + 1}  ${item['name']}',
                                _rs(item['lineTotal']),
                                bold: true,
                              ),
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
                                                "${item['quantity']} × ${_rs(item['unitPrice'])}",
                                                style: const TextStyle(
                                                  color: blue,
                                                  decoration:
                                                      TextDecoration.underline,
                                                ),
                                              ),
                                            ),
                                          )
                                        : Text(
                                            "${item['quantity']} × ${_rs(item['unitPrice'])}",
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
                            ],
                          ),
                        ),
                    const SizedBox(height: 10),
                    pair(
                      'Total Qty  ${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2)}',
                      'Subtotal  ${_rs(subtotal)}',
                      bold: true,
                    ),
                    pair(
                      'Discount  ${_rs(d.discount)}',
                      'Tax  ${_rs(d.tax(subtotal))}',
                      color: Colors.black54,
                    ),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () => Navigator.pop(context, true),
                      icon: const Icon(Icons.add_circle),
                      label: const Text('Add Items'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: blue,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ]),
                  panel([
                    const Text(
                      'Tax, Discount & Charges',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: amount(
                            'Discount',
                            percent ? discountPct : d.discount,
                            (v) {
                              d.editedDiscount = true;
                              if (percent) {
                                discountPct = v;
                                d.discount = _round(subtotal * v / 100);
                              } else {
                                d.discount = v;
                              }
                            },
                            rate: percent,
                          ),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            percent = !percent;
                            if (percent) {
                              discountPct = subtotal > 0
                                  ? d.discount * 100 / subtotal
                                  : 0;
                            }
                          }),
                          child: Text(percent ? 'Rs' : '%'),
                        ),
                      ],
                    ),
                    if (percent) pair('Discount amount', _rs(d.discount)),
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
                  panel([
                    pair('Total Amount', _rs(total), bold: true),
                    if (d.credit)
                      Row(
                        children: [
                          Checkbox(
                            value: d.receivePartial,
                            onChanged: (v) => setState(() {
                              d.receivePartial = v!;
                              d.secondMethod = null;
                            }),
                          ),
                          const Text('Payment received'),
                        ],
                      ),
                    if (d.credit && d.receivePartial)
                      amount('Received', d.received, (v) => d.received = v)
                    else
                      pair('Received', _rs(paid)),
                    pair(
                      'Balance Due',
                      _rs(d.due(subtotal)),
                      color: green,
                      bold: true,
                    ),
                  ], color: const Color(0xfff8fafb)),
                  panel([
                    if (!d.credit || d.receivePartial) ...[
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
                                child: TextFormField(
                                  initialValue: d.transport[label],
                                  maxLength: 80,
                                  keyboardType: label == 'Contact Number'
                                      ? TextInputType.phone
                                      : TextInputType.text,
                                  decoration: InputDecoration(
                                    labelText: label,
                                    border: const OutlineInputBorder(),
                                    counterText: '',
                                  ),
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
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Add Note',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (v) => d.note = v,
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: Material(
          color: Colors.white,
          child: SafeArea(
            top: false,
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
                      shape: const RoundedRectangleBorder(),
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
