import 'package:uuid/uuid.dart';
import 'package:flutter/material.dart';
import '../core/database/local_db.dart';
import '../services/party_statement.dart';
import '../services/payment_receipt.dart';
import '../services/receipt_service.dart';
import '../services/pos_data_service.dart';
import '../services/sale_branding.dart';
import 'document_preview_screen.dart';
import 'unpaid_invoices_screen.dart';

const _blue = Color(0xff0074e4);
const _page = Color(0xfff2f2f2);
const _grey = Color(0xff6f7785);
const _line = Color(0xff8b94a3);
const _text = Color(0xff222222);

class PartyPaymentScreen extends StatefulWidget {
  const PartyPaymentScreen({
    super.key,
    required this.kind,
    this.id,
    this.statement,
    this.sale,
    this.initialAmount,
    this.initialMethod,
    this.initialNote,
    this.embedded = false,
    this.edit,
  });
  final String kind;
  final String? id;
  final PartyStatement? statement;
  final StatementRow? sale;
  final double? initialAmount;
  final String? initialMethod, initialNote;
  final bool embedded;
  final Map<String, dynamic>? edit;
  @override
  State<PartyPaymentScreen> createState() => _PartyPaymentScreenState();
}

class _PartyPaymentScreenState extends State<PartyPaymentScreen> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController();
  final discount = TextEditingController();
  final note = TextEditingController();
  final billing = TextEditingController();
  final partyCtrl = TextEditingController();
  final methods = <String>['Cash', 'Bank'];
  DateTime paymentDate = DateTime.now();
  String method = 'Cash';
  String paymentId = const Uuid().v4();
  bool busy = false;
  bool savedAny = false;
  int paidHere = 0; // paisa saved on this screen via Save & New

  PartyStatement? _loaded;
  String? _partyId;
  List<Map<String, dynamic>> _allocations = [];
  bool _partyBusy = false;
  final FocusNode partyFocus = FocusNode();
  List<Map<String, dynamic>> _parties = [];
  Map<String, double> _balances = {};
  String _query = '';
  bool _showList = false;

  PartyStatement? get _stmt => widget.statement ?? _loaded;
  bool get _pickMode => widget.statement == null;
  bool get _editMode => widget.edit != null;
  String get _selectedId => widget.id ?? _partyId ?? '';

  int get due =>
      (widget.sale?['outstanding'] as int? ?? _stmt?.closing ?? 0) - paidHere;

  double get _discountValue {
    final n = double.tryParse(discount.text.trim());
    return n != null && n.isFinite && n > 0 ? n : 0;
  }

  int get _discountCents => (_discountValue * 100).round();

  bool get isCustomer => widget.kind == 'customer';

  @override
  void initState() {
    super.initState();
    if (_editMode) {
      _initEdit();
    } else {
      _fillAmount();
      if (widget.initialAmount != null) {
        amount.text = widget.initialAmount!.toStringAsFixed(2);
      }
      if (methods.contains(widget.initialMethod)) {
        method = widget.initialMethod!;
      }
      note.text = widget.initialNote ?? '';
    }
    if (_pickMode && !_editMode) {
      _loadParties();
      partyFocus.addListener(() {
        if (!partyFocus.hasFocus && mounted) {
          setState(() => _showList = false);
        }
      });
    }
  }

  void _fillAmount() {
    final left = due - _discountCents;
    amount.text = left > 0 ? (left / 100).toStringAsFixed(2) : '';
  }

  void _initEdit() {
    final edit = widget.edit!;
    _partyId = '${edit['partyId'] ?? ''}';
    partyCtrl.text = '${edit['partyName'] ?? ''}';
    final amt = (edit['amount'] as num?)?.toDouble() ?? 0;
    amount.text = amt > 0 ? amt.toStringAsFixed(2) : '';
    final m = '${edit['method'] ?? ''}'.trim();
    if (m.isNotEmpty && !methods.contains(m)) methods.add(m);
    if (m.isNotEmpty) method = m;
    note.text = '${edit['note'] ?? ''}';
    billing.text = '${edit['billingName'] ?? ''}';
    final disc = (edit['discount'] as num?)?.toDouble() ?? 0;
    discount.text = disc > 0 ? disc.toStringAsFixed(2) : '';
    final d = edit['date'];
    paymentDate = d is DateTime ? d : DateTime.tryParse('$d') ?? DateTime.now();
    _loadEditStatement();
  }

  Future<void> _loadEditStatement() async {
    if (_partyId == null || _partyId!.isEmpty) return;
    setState(() => _partyBusy = true);
    try {
      final data = await PosDataService.instance.partyStatement(
        widget.kind,
        _partyId!,
      );
      if (!mounted) return;
      setState(() {
        _loaded = PartyStatement(data);
        if (partyCtrl.text.trim().isEmpty) {
          partyCtrl.text = _loaded!.name;
        }
      });
    } catch (_) {
      // Statement is for display only; editing can continue without it.
    } finally {
      if (mounted) setState(() => _partyBusy = false);
    }
  }

  @override
  void dispose() {
    amount.dispose();
    discount.dispose();
    note.dispose();
    billing.dispose();
    partyCtrl.dispose();
    partyFocus.dispose();
    super.dispose();
  }

  Future<void> _selectParty(Map<String, dynamic> p) async {
    final id = '${p['id'] ?? ''}';
    if (id.isEmpty) return;
    setState(() {
      _partyId = id;
      _loaded = null;
      _partyBusy = true;
      paidHere = 0;
      paymentId = const Uuid().v4();
      partyCtrl.text = '${p['name'] ?? ''}';
    });
    try {
      final data = await PosDataService.instance.partyStatement(
        widget.kind,
        id,
      );
      if (!mounted) return;
      setState(() => _loaded = PartyStatement(data));
      _fillAmount();
    } catch (e) {
      if (mounted) _toast('Could not load balance: $e');
    } finally {
      if (mounted) setState(() => _partyBusy = false);
    }
  }

  Future<void> _loadParties() async {
    setState(() => _partyBusy = true);
    try {
      if (isCustomer) {
        final rows = await PosDataService.instance.loadCustomers(
          limit: null,
          refreshCredit: true,
        );
        if (!mounted) return;
        setState(() {
          _parties = rows;
          _balances = {
            for (final p in rows)
              '${p['id'] ?? p['_id'] ?? ''}':
                  double.tryParse('${p['accountBalance'] ?? 0}') ?? 0,
          };
        });
      } else {
        final rows = await PosDataService.instance.loadSuppliers();
        final byName = <String, double>{};
        for (final r in await LocalDb.instance.getAccountsLedger()) {
          final type = '${r['type'] ?? ''}';
          final account = '${r['account'] ?? ''}'.toLowerCase();
          if (type != 'payable' &&
              type != 'supplier_payment' &&
              account != 'payable') {
            continue;
          }
          final party = '${r['party'] ?? ''}'.trim().toLowerCase();
          if (party.isEmpty) continue;
          final amount =
              double.tryParse(
                '${r['amount'] ?? r['debit'] ?? r['credit'] ?? 0}',
              ) ??
              0;
          final credit = double.tryParse('${r['credit'] ?? 0}') ?? 0;
          byName[party] =
              (byName[party] ?? 0) +
              (type == 'supplier_payment'
                  ? -amount
                  : (credit > 0 ? credit : amount));
        }
        if (!mounted) return;
        setState(() {
          _parties = rows;
          _balances = {
            for (final p in rows)
              '${p['id'] ?? p['_id'] ?? ''}':
                  byName['${p['name'] ?? ''}'.trim().toLowerCase()] ?? 0,
          };
        });
      }
    } catch (_) {
      if (mounted) {
        _toast('Could not load ${isCustomer ? 'customers' : 'suppliers'}');
      }
    } finally {
      if (mounted) setState(() => _partyBusy = false);
    }
  }

  List<Map<String, dynamic>> get _filteredParties {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _parties;
    return _parties
        .where(
          (p) => '${p['name'] ?? ''} ${p['phone'] ?? ''} ${p['email'] ?? ''}'
              .toLowerCase()
              .contains(q),
        )
        .toList();
  }

  Widget _partyList() {
    final rows = _filteredParties;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      constraints: const BoxConstraints(maxHeight: 260),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: _partyBusy && rows.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : rows.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'No ${isCustomer ? 'customers' : 'suppliers'} found',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _grey, fontSize: 13),
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: rows.length,
              itemBuilder: (_, i) {
                final p = rows[i];
                final bal = _balances['${p['id'] ?? p['_id'] ?? ''}'] ?? 0;
                return ListTile(
                  dense: true,
                  title: Text(
                    '${p['name'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    '${p['phone'] ?? p['email'] ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _grey, fontSize: 12),
                  ),
                  trailing: Text(
                    'Rs ${bal.abs().toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: bal > 0.009 ? const Color(0xffd32f2f) : _grey,
                    ),
                  ),
                  onTap: () {
                    partyFocus.unfocus();
                    _showList = false;
                    _selectParty(p);
                  },
                );
              },
            ),
    );
  }

  // "Link" — distributes the received amount across the customer's open
  // invoices; the allocations ride along the payment record to the cloud.
  Future<void> _linkInvoices() async {
    final pid = _selectedId;
    if (pid.isEmpty) {
      _toast('Select a customer first');
      return;
    }
    final result = await UnpaidInvoicesScreen.open(
      context,
      partyId: pid,
      partyName: (_stmt?.name ?? partyCtrl.text.trim()),
      received: double.tryParse(amount.text.trim()) ?? 0,
    );
    if (!mounted || result == null) return;
    setState(() => _allocations = result);
  }

  double get _linkedTotal =>
      _allocations.fold(0.0, (s, a) => s + (a['amount'] as num).toDouble());

  // Prepares the receipt data (no context needed) for the post-save preview.
  Future<Map<String, Object?>> _receiptData(
    String partyName,
    double value,
  ) async {
    final settings = await PosDataService.instance.getPosSettings();
    final branding = await SaleBranding.load();
    final receiptSettings = await PosDataService.instance.getReceiptSettings();
    final company = ReceiptTemplate.fromMap(
      receiptSettings,
    ).resolvedWithCompany();
    final cents = (value * 100).round();
    final text = paymentReceiptMessage(
      settings,
      received: isCustomer,
      amount: 'Rs ${ledgerMoney(cents)}',
      partyName: partyName,
      businessName: branding.name,
    );
    final party = _stmt?.data['party'] is Map
        ? _stmt!.data['party'] as Map
        : const {};
    return {
      'cents': cents,
      'text': text,
      'branding': branding,
      'company': company,
      'phone': '${party['phone'] ?? ''}',
      'partyContact': [
        party['phone'],
        party['email'],
      ].where((x) => x != null && '$x'.trim().isNotEmpty).join('  ·  '),
    };
  }

  DocumentPreviewScreen _receiptPreview(
    String partyName,
    Map<String, Object?> d,
  ) {
    final cents = d['cents'] as int;
    final branding = d['branding'] as SaleBranding;
    final ref = 'Pay-${paymentId.split('-').first.toUpperCase()}';
    return DocumentPreviewScreen(
      reference: ref,
      partyName: partyName,
      documentType: isCustomer ? 'Payment In' : 'Payment Out',
      title: isCustomer ? 'Payment In receipt' : 'Payment Out receipt',
      shareText: '${d['text'] ?? ''}',
      whatsappPhone: '${d['phone'] ?? ''}',
      loadPdf: () {
        final company = d['company'] as ReceiptTemplate;
        return buildPaymentReceiptPdf(
          received: isCustomer,
          businessName: branding.name,
          partyName: partyName,
          voucher: ref,
          method: method,
          amountCents: cents,
          date: paymentDate,
          balanceCents: due - cents,
          note: note.text.trim(),
          logo: branding.logo,
          companyAddress: company.storeAddress,
          companyPhone: company.phone,
          companyEmail: company.email,
          partyContact: '${d['partyContact'] ?? ''}',
          discountCents: (_discountValue * 100).round(),
          allocations: _allocations,
        );
      },
    );
  }

  Future<void> save({bool addNew = false}) async {
    if (busy || !form.currentState!.validate()) return;
    final stmt = _stmt;
    final pid = _selectedId;
    final partyName = (stmt?.name ?? '').trim().isNotEmpty
        ? stmt!.name
        : partyCtrl.text.trim();
    if (pid.isEmpty || (!_editMode && stmt == null) || partyName.isEmpty) {
      _toast('Select ${isCustomer ? 'a customer' : 'a supplier'} first');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => busy = true);
    try {
      final value = double.parse(amount.text);
      final disc = _discountValue;
      if (_editMode) {
        await PosDataService.instance.updateCustomerPayment(
          customerId: pid,
          customerName: partyName,
          oldClientId: '${widget.edit?['clientId'] ?? ''}',
          wasSynced: widget.edit?['synced'] == true,
          amount: value,
          method: method,
          note: note.text.trim(),
          paymentDate: paymentDate,
          billingName: billing.text.trim().isEmpty ? null : billing.text.trim(),
          discount: disc,
        );
        if (!mounted) return;
        Navigator.pop(context, true);
        return;
      }
      await PosDataService.instance.recordPartyPayment(
        widget.kind,
        pid,
        partyName,
        value,
        method,
        note.text.trim(),
        saleEntryId: widget.sale?['id'] as String?,
        paymentDate: paymentDate,
        billingName: billing.text.trim(),
        clientId: paymentId,
        discount: disc,
        allocations: _allocations.isEmpty ? null : _allocations,
      );
      if (!mounted) return;
      savedAny = true;
      if (addNew) {
        setState(() {
          paymentId = const Uuid().v4();
          paidHere += ((value + disc) * 100).round();
          paymentDate = DateTime.now();
          note.clear();
          billing.clear();
          discount.clear();
          _fillAmount();
        });
        _toast('Payment saved');
      } else {
        final receipt = await _receiptData(partyName, value);
        if (!mounted) return;
        if (widget.embedded) {
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => _receiptPreview(partyName, receipt),
            ),
          );
          if (!mounted) return;
          setState(() {
            paymentId = const Uuid().v4();
            paidHere = 0;
            paymentDate = DateTime.now();
            amount.clear();
            discount.clear();
            note.clear();
            billing.clear();
            partyCtrl.clear();
            _partyId = null;
            _loaded = null;
            _query = '';
            _showList = false;
            _allocations = [];
          });
          _toast('Payment saved');
        } else {
          // Pop first so the ledger refreshes underneath, then show the
          // receipt on the same navigator — closing it lands on the ledger.
          final nav = Navigator.of(context);
          Navigator.pop(context, true);
          await nav.push(
            MaterialPageRoute(
              builder: (_) => _receiptPreview(partyName, receipt),
            ),
          );
        }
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
    if (widget.sale != null && (n * 100).round() + _discountCents > due) {
      return 'Received + discount exceeds the sale balance';
    }
    return null;
  }

  String? _validateDiscount(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    final n = double.tryParse(t);
    if (n == null ||
        !n.isFinite ||
        n < 0 ||
        !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(t)) {
      return 'Enter a valid discount';
    }
    final cents =
        ((double.tryParse(amount.text.trim()) ?? 0) * 100).round() +
        (n * 100).round();
    if (widget.sale != null && cents > due) {
      return 'Received + discount exceeds the sale balance';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final s = _stmt;
    final currency = s?.currency == 'PKR' ? 'Rs' : (s?.currency ?? 'Rs');
    String two(int n) => n.toString().padLeft(2, '0');
    final date =
        '${two(paymentDate.day)}/${two(paymentDate.month)}/${paymentDate.year}';
    final hour = paymentDate.hour % 12 == 0 ? 12 : paymentDate.hour % 12;
    final time =
        '${two(hour)}:${two(paymentDate.minute)} ${paymentDate.hour < 12 ? 'AM' : 'PM'}';

    final scaffold = Scaffold(
      backgroundColor: _page,
      appBar: widget.embedded
          ? null
          : AppBar(
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              foregroundColor: _text,
              titleSpacing: 8,
              title: Text(
                _editMode
                    ? 'Edit Payment-In'
                    : isCustomer
                    ? 'Payment-In'
                    : 'Payment-Out',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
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
                    if (_stmt != null || _editMode)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Balance Due: $currency ${ledgerMoney(due > 0 ? due : 0)}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xffd32f2f),
                            ),
                          ),
                        ),
                      ),
                    if (_pickMode && !_editMode) ...[
                      TextFormField(
                        controller: partyCtrl,
                        focusNode: partyFocus,
                        textCapitalization: TextCapitalization.words,
                        onTap: () => setState(() {
                          _query = partyCtrl.text;
                          _showList = true;
                        }),
                        onChanged: (v) => setState(() {
                          _query = v;
                          _showList = true;
                          _partyId = null;
                          _loaded = null;
                          paidHere = 0;
                        }),
                        style: const TextStyle(fontSize: 14),
                        decoration:
                            _outlined(
                              isCustomer
                                  ? 'Customer Name *'
                                  : 'Supplier Name *',
                            ).copyWith(
                              hintText: 'Search & select',
                              suffixIcon: _partyBusy
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : const Icon(
                                      Icons.search,
                                      color: _grey,
                                      size: 20,
                                    ),
                            ),
                      ),
                      if (_showList) _partyList(),
                    ] else
                      TextFormField(
                        controller: _editMode ? partyCtrl : null,
                        initialValue: _editMode ? null : (s?.name ?? ''),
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
                      decoration: _outlined(
                        null,
                        hint: 'Billing Name(Optional)',
                      ),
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
                      _dotted(
                        currency,
                        TextFormField(
                          controller: discount,
                          textAlign: TextAlign.right,
                          keyboardType: const TextInputType.numberWithOptions(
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
                            hintText: '0.00',
                          ),
                          validator: _validateDiscount,
                          onChanged: (_) => setState(() {}),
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
                          keyboardType: const TextInputType.numberWithOptions(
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
                          onChanged: (_) => setState(() {}),
                        ),
                        color: _blue,
                      ),
                    ),
                    if (isCustomer && !_editMode)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: _blue,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          onPressed: busy ? null : _linkInvoices,
                          icon: const Icon(Icons.link, size: 15),
                          label: Text(
                            _allocations.isEmpty
                                ? 'Link'
                                : 'Linked · ${_allocations.length} ${_allocations.length == 1 ? 'invoice' : 'invoices'} · Rs ${_linkedTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    _amountRow(
                      'Total',
                      _dotted(
                        currency,
                        Text(
                          ((double.tryParse(amount.text.trim()) ?? 0) +
                                  _discountValue)
                              .toStringAsFixed(2),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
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
                            style: const TextStyle(color: _text, fontSize: 13),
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.embedded) return scaffold;

    return PopScope(
      canPop: !busy && !savedAny,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) Navigator.pop(context, true);
      },
      child: scaffold,
    );
  }

  Widget _bottomBar() {
    const shape = RoundedRectangleBorder();
    if (_editMode) {
      return Material(
        color: Colors.white,
        child: SafeArea(
          child: SizedBox(
            height: 42,
            child: FilledButton(
              onPressed: busy ? null : () => save(),
              style: FilledButton.styleFrom(
                backgroundColor: _blue,
                shape: shape,
                minimumSize: const Size.fromHeight(42),
              ),
              child: Text(busy ? 'Updating…' : 'Update'),
            ),
          ),
        ),
      );
    }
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
