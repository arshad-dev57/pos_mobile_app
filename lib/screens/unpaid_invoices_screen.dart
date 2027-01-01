import 'package:flutter/material.dart';
import '../services/party_statement.dart';
import '../services/pos_data_service.dart';

/// Lets the user link a payment amount to this party's open invoices.
/// Returns `List<Map>` allocations — `{saleId, invoiceNumber, amount}`.
class UnpaidInvoicesScreen extends StatefulWidget {
  const UnpaidInvoicesScreen({
    super.key,
    required this.partyId,
    required this.partyName,
    this.received = 0,
  });
  final String partyId;
  final String partyName;

  /// Payment amount to distribute across invoices (in currency units).
  final double received;

  static Future<List<Map<String, dynamic>>?> open(
    BuildContext context, {
    required String partyId,
    required String partyName,
    double received = 0,
  }) => Navigator.of(context).push<List<Map<String, dynamic>>>(
    MaterialPageRoute(
      builder: (_) => UnpaidInvoicesScreen(
        partyId: partyId,
        partyName: partyName,
        received: received,
      ),
    ),
  );

  @override
  State<UnpaidInvoicesScreen> createState() => _UnpaidInvoicesScreenState();
}

class _Row {
  _Row(this.sale)
    : due =
          (((sale['grandTotal'] ?? sale['totalAmount'] ?? 0) as num) -
                  ((sale['paidAmount'] ?? sale['amountPaid'] ?? 0) as num))
              .toDouble(),
      ctrl = TextEditingController();
  final Map sale;
  final double due;
  final TextEditingController ctrl;
  double get entered => double.tryParse(ctrl.text.trim()) ?? 0;
}

class _UnpaidInvoicesScreenState extends State<UnpaidInvoicesScreen> {
  final _rows = <_Row>[];
  bool _loading = true;
  String? _error;

  static const _blue = Color(0xff0074e4),
      _ink = Color(0xff3a4256),
      _muted = Color(0xff8d93a5),
      _green = Color(0xff00b386),
      _red = Color(0xffed1a3b);

  double get _linked => _rows.fold(0.0, (s, r) => s + r.entered);
  double get _remaining => widget.received - _linked;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.ctrl.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final sales = await PosDataService.instance.unpaidCustomerSales(
        widget.partyId,
      );
      sales.sort(
        (a, b) => '${a['createdAt'] ?? a['date'] ?? ''}'.compareTo(
          '${b['createdAt'] ?? b['date'] ?? ''}',
        ),
      );
      if (!mounted) return;
      setState(() {
        _rows
          ..clear()
          ..addAll(
            sales
                .map((s) => _Row(Map<String, dynamic>.from(s)))
                .where((r) => r.due > 0.005),
          );
        _loading = false;
        _distribute();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  /// Fills invoice amounts oldest→newest until the received amount runs out.
  void _distribute() {
    var left = widget.received;
    for (final r in _rows) {
      final fill = left >= r.due ? r.due : left.clamp(0.0, r.due);
      r.ctrl.text = fill > 0 ? fill.toStringAsFixed(2) : '';
      left -= fill;
    }
    setState(() {});
  }

  String _fmt(double v) => 'Rs ${v.toStringAsFixed(2)}';

  void _apply() {
    final allocations = <Map<String, dynamic>>[
      for (final r in _rows)
        if (r.entered > 0)
          {
            'saleId': '${r.sale['id'] ?? r.sale['saleId']}',
            'invoiceNumber': '${r.sale['invoiceNumber'] ?? ''}',
            'amount': r.entered,
          },
    ];
    for (final r in _rows) {
      if (r.entered > r.due + 0.005) {
        _toast('Amount on ${r.sale['invoiceNumber']} exceeds its due');
        return;
      }
    }
    if (_linked > widget.received + 0.005) {
      _toast('Linked amount exceeds the payment received');
      return;
    }
    Navigator.of(context).pop(allocations);
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff4f6fb),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: const BackButton(color: _ink),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Link payment to invoices',
              style: TextStyle(
                color: _ink,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              widget.partyName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center),
              ),
            )
          : _rows.isEmpty
          ? const Center(
              child: Text(
                'No unpaid invoices for this customer',
                style: TextStyle(color: _muted),
              ),
            )
          : Column(
              children: [
                _summaryStrip(),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(12),
                    itemCount: _rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _invoiceCard(_rows[i]),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _rows.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _blue,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: _apply,
                    child: Text(
                      'Apply · linked ${_fmt(_linked)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _summaryStrip() => Container(
    width: double.infinity,
    color: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: Row(
      children: [
        _metric('Received', widget.received, _ink),
        _metric('Linked', _linked, _green),
        _metric(
          'Remaining',
          _remaining,
          _remaining < -0.005 ? _red : _muted,
        ),
        const Spacer(),
        TextButton.icon(
          onPressed: _distribute,
          icon: const Icon(Icons.auto_fix_high, size: 16),
          label: const Text('Auto'),
          style: TextButton.styleFrom(foregroundColor: _blue),
        ),
      ],
    ),
  );

  Widget _metric(String label, double value, Color color) => Padding(
    padding: const EdgeInsets.only(right: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 10.5, color: _muted)),
        Text(
          _fmt(value),
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );

  Widget _invoiceCard(_Row r) {
    final number = '${r.sale['invoiceNumber'] ?? 'INV'}';
    final date = '${r.sale['createdAt'] ?? r.sale['date'] ?? ''}';
    final hasAmount = r.entered > 0;
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () {
          // Fill the remaining payment into this invoice (capped by its due).
          final room = widget.received - (_linked - r.entered);
          final fill = room >= r.due ? r.due : room.clamp(0.0, r.due);
          setState(() {
            r.ctrl.text = fill > 0 ? fill.toStringAsFixed(2) : '';
          });
        },
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: hasAmount ? _green : const Color(0xffe4e8f0),
              width: hasAmount ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      number,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${ledgerDate(date.isEmpty ? DateTime.now().toIso8601String() : date)} · due ${_fmt(r.due)}',
                      style: const TextStyle(fontSize: 11.5, color: _muted),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 110,
                child: TextFormField(
                  controller: r.ctrl,
                  textAlign: TextAlign.right,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _blue,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '0.00',
                    prefixText: 'Rs ',
                    prefixStyle: const TextStyle(fontSize: 12, color: _muted),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    filled: true,
                    fillColor: const Color(0xfff4f6fb),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
