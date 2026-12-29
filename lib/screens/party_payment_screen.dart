import 'package:flutter/material.dart';
import '../services/party_statement.dart';
import '../services/pos_data_service.dart';

const _blue = Color(0xff0074e4);
const _page = Color(0xfff2f2f2);
const _grey = Color(0xff6f7785);
const _line = Color(0xff8b94a3);
const _text = Color(0xff222222);

class PartyPaymentScreen extends StatefulWidget {
  const PartyPaymentScreen({
    super.key,
    required this.kind,
    required this.id,
    required this.statement,
    this.sale,
  });
  final String kind, id;
  final PartyStatement statement;
  final StatementRow? sale;
  @override
  State<PartyPaymentScreen> createState() => _PartyPaymentScreenState();
}

class _PartyPaymentScreenState extends State<PartyPaymentScreen> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController();
  final note = TextEditingController();
  final billing = TextEditingController();
  final methods = <String>['Cash', 'Bank'];
  DateTime paymentDate = DateTime.now();
  String method = 'Cash';
  bool busy = false;
  bool savedAny = false;
  int paidHere = 0; // paisa saved on this screen via Save & New

  int get due =>
      (widget.sale?['outstanding'] as int? ?? widget.statement.closing) -
      paidHere;

  bool get isCustomer => widget.kind == 'customer';

  @override
  void initState() {
    super.initState();
    _fillAmount();
  }

  void _fillAmount() {
    amount.text = due > 0 ? (due / 100).toStringAsFixed(2) : '';
  }

  @override
  void dispose() {
    amount.dispose();
    note.dispose();
    billing.dispose();
    super.dispose();
  }

  Future<void> save({bool addNew = false}) async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      final value = double.parse(amount.text);
      await PosDataService.instance.recordPartyPayment(
        widget.kind,
        widget.id,
        widget.statement.name,
        value,
        method,
        note.text.trim(),
        saleEntryId: widget.sale?['id'] as String?,
        paymentDate: paymentDate,
        billingName: billing.text.trim(),
      );
      if (!mounted) return;
      savedAny = true;
      if (addNew) {
        setState(() {
          paidHere += (value * 100).round();
          paymentDate = DateTime.now();
          note.clear();
          billing.clear();
          _fillAmount();
        });
        _toast('Payment saved');
      } else {
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) _toast('Could not save payment: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _soon() => _toast('Ye feature abhi available nahi hai');

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: paymentDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    setState(() {
      paymentDate = DateTime(
        date.year,
        date.month,
        date.day,
        paymentDate.hour,
        paymentDate.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(paymentDate),
    );
    if (time == null || !mounted) return;
    setState(() {
      paymentDate = DateTime(
        paymentDate.year,
        paymentDate.month,
        paymentDate.day,
        time.hour,
        time.minute,
      );
    });
  }

  Future<void> _addMethod() async {
    var name = '';
    final result = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Add payment type'),
        content: TextField(
          autofocus: true,
          onChanged: (v) => name = v,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, name.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    setState(() {
      if (!methods.contains(result)) methods.add(result);
      method = result;
    });
  }

  String? _validateAmount(String? v) {
    final n = double.tryParse(v ?? '');
    if (n == null ||
        !n.isFinite ||
        n <= 0 ||
        !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(v ?? '')) {
      return 'Enter a valid positive amount';
    }
    if (widget.sale != null && (n * 100).round() > due) {
      return 'Amount exceeds the sale balance';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.statement;
    final currency = s.currency == 'PKR' ? 'Rs' : s.currency;
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${two(paymentDate.day)}/${two(paymentDate.month)}/${paymentDate.year}';
    final hour = paymentDate.hour % 12 == 0 ? 12 : paymentDate.hour % 12;
    final time =
        '${two(hour)}:${two(paymentDate.minute)} ${paymentDate.hour < 12 ? 'AM' : 'PM'}';

    return PopScope(
      canPop: !busy && !savedAny,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) Navigator.pop(context, true);
      },
      child: Scaffold(
        backgroundColor: _page,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          foregroundColor: _text,
          titleSpacing: 8,
          title: Text(
            isCustomer ? 'Payment-In' : 'Payment-Out',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: _soon,
            ),
          ],
          shape: const Border(bottom: BorderSide(color: Color(0xffdddddd))),
        ),
        bottomNavigationBar: _bottomBar(),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Receipt / Date / Time strip
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: IntrinsicHeight(
                    child: Row(
                      children: [
                        _headerCell(
                          'Receipt No.',
                          '${paymentDate.year}   ${widget.sale?['reference'] ?? '-'}',
                        ),
                        const VerticalDivider(width: 1),
                        _headerCell('Date', date, onTap: _pickDate),
                        const VerticalDivider(width: 1),
                        _headerCell('Time', time, onTap: _pickTime),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 9),
                // Party fields
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
                  child: Column(
                    children: [
                      TextFormField(
                        initialValue: s.name,
                        readOnly: true,
                        style: const TextStyle(fontSize: 14),
                        decoration: _outlined(
                          isCustomer ? 'Customer Name *' : 'Supplier Name *',
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: billing,
                        style: const TextStyle(fontSize: 14),
                        decoration: _outlined(null, hint: 'Billing Name(Optional)'),
                      ),
                    ],
                  ),
                ),
                // Amounts with zigzag edge
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  child: Column(
                    children: [
                      _amountRow(
                        'Discount Amount',
                        GestureDetector(
                          onTap: _soon,
                          child: _dotted(currency, const SizedBox()),
                        ),
                      ),
                      const SizedBox(height: 10),
                      _amountRow(
                        'Balance Due',
                        _dotted(
                          currency,
                          Text(
                            ((due > 0 ? due : 0) / 100).toStringAsFixed(2),
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      _amountRow(
                        isCustomer ? 'Received' : 'Paid',
                        _dotted(
                          currency,
                          TextFormField(
                            controller: amount,
                            textAlign: TextAlign.right,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                            style: const TextStyle(fontSize: 14),
                            decoration: const InputDecoration(
                              isDense: true,
                              filled: false,
                              contentPadding: EdgeInsets.zero,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              errorMaxLines: 2,
                            ),
                            validator: _validateAmount,
                          ),
                          color: _blue,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 8,
                  child: CustomPaint(painter: _ZigZagPainter()),
                ),
                const SizedBox(height: 9),
                // Payment type
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'Payment Type',
                            style: TextStyle(color: _grey, fontSize: 12.5),
                          ),
                          const Spacer(),
                          Container(
                            width: 20,
                            height: 13,
                            color: const Color(0xff2e9e4f),
                            child: const Icon(
                              Icons.currency_rupee,
                              size: 10,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: method,
                              style: const TextStyle(
                                color: _text,
                                fontSize: 13,
                              ),
                              items: [
                                for (final m in methods)
                                  DropdownMenuItem(value: m, child: Text(m)),
                              ],
                              onChanged: (v) =>
                                  setState(() => method = v ?? 'Cash'),
                            ),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: _addMethod,
                        style: TextButton.styleFrom(
                          foregroundColor: _blue,
                          padding: EdgeInsets.zero,
                        ),
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Payment Type'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
                // Description + image
                Container(
                  color: Colors.white,
                  padding: const EdgeInsets.fromLTRB(14, 20, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 64,
                          child: TextFormField(
                            controller: note,
                            expands: true,
                            maxLines: null,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(fontSize: 13),
                            decoration: _outlined(
                              'Description',
                              hint: 'Add Note',
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      InkWell(
                        onTap: _soon,
                        child: Container(
                          width: 76,
                          height: 64,
                          decoration: BoxDecoration(
                            border: Border.all(color: _line),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Icon(
                            Icons.add_photo_alternate,
                            size: 36,
                            color: Color(0xffb8bfcc),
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
      ),
    );
  }

  Widget _bottomBar() {
    const shape = RoundedRectangleBorder();
    return Material(
      color: Colors.white,
      child: SafeArea(
        child: SizedBox(
          height: 42,
          child: Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: busy ? null : () => save(addNew: true),
                  style: TextButton.styleFrom(
                    foregroundColor: _grey,
                    shape: shape,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  child: const Text('Save & New'),
                ),
              ),
              Expanded(
                child: FilledButton(
                  onPressed: busy ? null : () => save(),
                  style: FilledButton.styleFrom(
                    backgroundColor: _blue,
                    shape: shape,
                    minimumSize: const Size.fromHeight(42),
                  ),
                  child: Text(busy ? 'Saving…' : 'Save'),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_vert, color: _blue),
                onPressed: _soon,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerCell(String label, String value, {VoidCallback? onTap}) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(color: _grey, fontSize: 12)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  children: [
                    Text(value, style: const TextStyle(fontSize: 12.5)),
                    const Icon(
                      Icons.keyboard_arrow_down,
                      size: 16,
                      color: _grey,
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

  InputDecoration _outlined(String? label, {String? hint}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(5),
      borderSide: const BorderSide(color: _line),
    );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: _line, fontSize: 13),
      floatingLabelBehavior: FloatingLabelBehavior.always,
      filled: false,
      contentPadding: const EdgeInsets.all(12),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: const BorderSide(color: _blue, width: 1.5),
      ),
    );
  }

  Widget _amountRow(String label, Widget field) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 13.5))),
        SizedBox(width: 128, child: field),
      ],
    );
  }

  Widget _dotted(String currency, Widget child, {Color color = _line}) {
    return CustomPaint(
      foregroundPainter: _DottedLinePainter(color),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(currency, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 6),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _DottedLinePainter extends CustomPainter {
  const _DottedLinePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + 3, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DottedLinePainter old) => old.color != color;
}

class _ZigZagPainter extends CustomPainter {
  const _ZigZagPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    for (double x = 0; x < size.width; x += 16) {
      path
        ..lineTo(x + 8, size.height)
        ..lineTo(x + 16, 0);
    }
    path
      ..lineTo(size.width + 16, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.clipRect(Offset.zero & size);
    canvas.drawPath(path, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_ZigZagPainter old) => false;
}