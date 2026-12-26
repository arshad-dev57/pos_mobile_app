import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SaleDiscount {
  const SaleDiscount(this.value, {this.percent = true});
  final double value;
  final bool percent;

  double amount(double base) {
    final raw = percent ? base * value / 100 : value;
    return (raw.clamp(0, base) * 100).round() / 100;
  }

  String get label => percent ? '${_number(value)}%' : _rs(value);
}

String _number(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
String _rs(double value) => 'Rs ${value.toStringAsFixed(2)}';

Future<SaleDiscount?> showSaleDiscountSheet(
  BuildContext context, {
  required double base,
  required SaleDiscount initial,
  String? itemName,
}) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<SaleDiscount>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) =>
        _DiscountSheet(base: base, initial: initial, itemName: itemName),
  );
}

class _DiscountSheet extends StatefulWidget {
  const _DiscountSheet({
    required this.base,
    required this.initial,
    this.itemName,
  });
  final double base;
  final SaleDiscount initial;
  final String? itemName;
  @override
  State<_DiscountSheet> createState() => _DiscountSheetState();
}

class _DiscountSheetState extends State<_DiscountSheet> {
  static const blue = Color(0xff0075ce);
  static const ink = Color(0xff172b40);
  late bool percent = widget.initial.percent;
  late final input = TextEditingController(
    text: widget.initial.value > 0 ? _number(widget.initial.value) : '',
  );
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void changeMode(bool next) {
    if (percent == next) return;
    final value = double.tryParse(input.text);
    setState(() {
      if (value != null &&
          value <= (percent ? 100 : widget.base) &&
          widget.base > 0) {
        input.text = _number(
          next ? value * 100 / widget.base : widget.base * value / 100,
        );
      } else {
        input.clear();
      }
      percent = next;
      input.selection = TextSelection(
        baseOffset: 0,
        extentOffset: input.text.length,
      );
    });
  }

  Widget mode(bool pct, String title) => Expanded(
    child: Material(
      color: pct == percent ? blue : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => changeMode(pct),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: pct == percent ? Colors.white : ink,
            ),
          ),
        ),
      ),
    ),
  );

  Widget summary(String label, String amount, {bool bold = false}) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: ink,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ),
      Flexible(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            amount,
            style: TextStyle(
              fontSize: bold ? 19 : 15,
              color: bold ? ink : const Color(0xff008866),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final value = double.tryParse(input.text);
    final max = percent ? 100.0 : widget.base;
    final valid = value != null && value.isFinite && value >= 0 && value <= max;
    final choice = SaleDiscount(valid ? value : 0, percent: percent);
    final saving = choice.amount(widget.base);
    final item = widget.itemName;
    void apply() {
      if (valid) Navigator.pop(context, choice);
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xffd8dfe6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xffeaf5ff),
                    child: Icon(Icons.discount_outlined, color: blue, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      item == null ? 'Total discount' : 'Item discount',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Close',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '${item ?? "Subtotal"} · ${_rs(widget.base)}',
                style: const TextStyle(color: Color(0xff536779), fontSize: 15),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xffeff3f7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [mode(true, 'Percentage'), mode(false, 'Amount')],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: input,
                autofocus: true,
                selectAllOnFocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  TextInputFormatter.withFunction(
                    (old, next) =>
                        RegExp(r'^\d{0,12}(\.\d{0,2})?$').hasMatch(next.text)
                        ? next
                        : old,
                  ),
                ],
                style: const TextStyle(
                  fontSize: 22,
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => apply(),
                decoration: InputDecoration(
                  hintText: '0.00',
                  prefixText: percent ? null : 'Rs  ',
                  suffixText: percent ? '%' : null,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  errorText: valid || input.text.isEmpty
                      ? null
                      : 'Enter 0 to ${percent ? "100%" : _rs(max)}',
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xfff4f8fb),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  children: [
                    summary('You save', _rs(saving)),
                    const Divider(height: 24),
                    summary(
                      item == null ? 'After discount' : 'Item total',
                      _rs(widget.base - saving),
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: valid ? apply : null,
                style: FilledButton.styleFrom(
                  backgroundColor: blue,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Apply discount',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
              ),
              if (widget.initial.value > 0)
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, const SaleDiscount(0)),
                  child: const Text(
                    'Remove discount',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
