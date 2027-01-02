import 'document_preview_screen.dart';
import '../models/order_document_kind.dart';
import 'accounts_screen.dart';
import 'estimate_create_screen.dart';
import 'returns_screen.dart';
import '../widgets/load_more_list.dart';
import '../widgets/share_format_sheet.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../services/invoice_share_service.dart';
import '../services/party_statement.dart';
import '../services/payment_reminder.dart';
import '../services/sale_branding.dart';
import '../services/pos_data_service.dart';
import '../services/receipt_service.dart';
import '../services/sale_print_service.dart';
import '../widgets/sale_done_sheet.dart';
import 'party_payment_screen.dart';
import 'sell_screen.dart';
import '../controllers/auth_controller.dart';

const _blue = Color(0xff0074e4);
const _red = Color(0xffed1a3b);
const _bg = Color(0xffe4f2ff);
const _title = Color(0xff3a4256);
const _dark = Color(0xff222222);
const _grey = Color(0xff8d93a5);
const _green = Color(0xff00b386);
const _orange = Color(0xffee9b17);

class PartyLedgerScreen extends StatefulWidget {
  final String kind, id;
  const PartyLedgerScreen({super.key, required this.kind, required this.id});
  static Future<void> open(BuildContext context, String kind, String id) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PartyLedgerScreen(kind: kind, id: id),
        ),
      );
  @override
  State<PartyLedgerScreen> createState() => _PartyLedgerScreenState();
}

class _PartyLedgerScreenState extends State<PartyLedgerScreen> {
  StatementRow? data;
  DateTimeRange? range;
  String? error;
  bool busy = false;
  String query = '';
  int page = 0, revision = 0;
  bool loadingMore = false, moreFailed = false;
  bool get hasMore => data?['pagination']?['hasNext'] == true;
  Timer? searchTimer;
  final _searchController = TextEditingController();
  final expanded = <Object>{};

  bool get isCustomer => widget.kind == 'customer';

  String _english(Object? value, String fallback) {
    final text = (value ?? '')
        .toString()
        .replaceAll(RegExp(r'[\u0600-\u06ff\u0750-\u077f\u08a0-\u08ff]+'), '')
        .trim();
    return text.isEmpty ? fallback : text;
  }

  Future<void> _openSale(PartyStatement statement, StatementRow row) async {
    final id = '${row['id'] ?? ''}';
    if (id.startsWith('sale:')) {
      final auth = AuthController.instance;
      if (busy) return;
      if (!auth.canViewNavIndex(1) || !auth.isManagerUser()) {
        _toast('Only managers or admins with sales access can edit this sale.');
        return;
      }
      Map<String, dynamic>? original;
      setState(() => busy = true);
      try {
        original = await PosDataService.instance.versionedSale({
          'id': id.substring('sale:'.length),
          'syncStatus': 'synced',
        });
      } catch (_) {
        if (mounted) _toast('Could not load the sale. Please try again.');
        return;
      } finally {
        if (mounted) setState(() => busy = false);
      }
      if (!mounted) return;
      final items = original?['items'] as List? ?? const [];
      final payments = original?['payments'] as List? ?? const [];
      if (original == null ||
          items.isEmpty ||
          payments
                  .whereType<Map>()
                  .where(
                    (p) => '${p['paymentMethod']}'.toLowerCase() != 'credit',
                  )
                  .length >
              2) {
        _toast('This sale cannot be edited in the sale screen.');
        return;
      }
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => SellScreen(embedded: false, editSale: original),
        ),
      );
      if (mounted && changed == true) await load();
      return;
    }
    _toast('This imported sale is available as a historical invoice.');
    final sale = _historicalInvoice(statement, row);
    final service = SalePrintService.instance;
    final pdf = service.buildNewSaleInvoice(sale);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SaleDoneSheet(
        readOnly: true,
        sale: sale,
        pdf: pdf,
        onPrint: () async {
          await service.printInvoicePdf(
            await pdf,
            InvoiceShareService.partyFilename(sale.customerName),
          );
        },
      ),
    );
  }

  ReceiptSaleData _historicalInvoice(
    PartyStatement statement,
    StatementRow row,
  ) {
    final lines = (row['items'] as List? ?? const []).whereType<Map>().map((
      item,
    ) {
      final quantity = double.tryParse('${item['qty']}') ?? 0;
      final total = (double.tryParse('${item['amount']}') ?? 0) / 100;
      final rate = double.tryParse('${item['rate']}');
      return ReceiptLineItem(
        name: _english(item['name'], 'Item'),
        qty: quantity,
        unitName: _english(item['unit'], ''),
        unitPrice: rate != null
            ? rate / 100
            : quantity != 0
            ? total / quantity
            : 0,
        total: total,
      );
    }).toList();
    final total = ((row['total'] ?? row['debit']) as num) / 100;
    final due = row['outstanding'] as num?;
    return ReceiptSaleData(
      invoiceNumber: '${row['reference'] ?? row['id']}',
      createdAt: DateTime.parse('${row['date']}').toLocal(),
      customerName: _english(statement.name, 'Customer'),
      customerPhone: '${statement.data['party']['phone'] ?? ''}',
      cashierName: '',
      terminalName: '',
      paymentMethod: '',
      subtotal: total,
      total: total,
      amountPaid: due == null
          ? 0
          : (total - due / 100).clamp(0.0, total).toDouble(),
      items: lines,
    );
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    searchTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> load({bool append = false}) async {
    if (append &&
        (busy || loadingMore || !hasMore || searchTimer?.isActive == true)) {
      return;
    }
    searchTimer?.cancel();
    final request = ++revision;
    final requested = append ? page + 1 : 1;
    setState(() {
      busy = !append;
      loadingMore = append;
      moreFailed = false;
      error = null;
    });
    try {
      final end = range?.end;
      final next = await PosDataService.instance
          .partyStatementPage(widget.kind, widget.id, {
            'page': requested,
            'limit': 20,
            'search': query,
            'from': range?.start.toUtc().toIso8601String(),
            if (end != null)
              'until': DateTime(
                end.year,
                end.month,
                end.day + 1,
              ).toUtc().toIso8601String(),
          });
      if (!mounted || request != revision) return;
      if (append) {
        final existing = data!['rows'] as List;
        final ids = existing.map((row) => row['id']).toSet();
        // The API returns each page oldest first. Older pages precede the
        // existing rows so the reversed view keeps the newest entry on top.
        next['rows'] = [
          for (final row in next['rows'])
            if (ids.add(row['id'])) row,
          ...existing,
        ];
      }
      setState(() {
        data = next;
        page = next['pagination']['page'];
      });
    } catch (e) {
      if (mounted && request == revision) {
        setState(() {
          if (append) {
            moreFailed = true;
          } else {
            error = e.toString();
          }
        });
      }
    } finally {
      if (mounted && request == revision) {
        setState(() {
          if (!append) busy = false;
          loadingMore = false;
        });
      }
    }
  }

  Future<void> _deletePayment(StatementRow row) async {
    if (busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete payment?'),
        content: Text(
          'Remove ${row['reference']} (Rs ${ledgerMoney((row['credit'] as num).toInt())}) from this customer ledger? The balance will be recalculated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete payment'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      final source = row['deletePaymentSource'] as String;
      final key = row['id'] as String;
      await PosDataService.instance.deleteCustomerPayment(
        widget.id,
        source,
        source == 'pos' ? key.substring('account:'.length) : key,
      );
      if (mounted) {
        _toast('Payment removed');
        await load();
      }
    } catch (e) {
      if (mounted) _toast(e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<ReceiptSaleData> _invoiceForRow(
    PartyStatement s,
    StatementRow saleRow,
  ) async {
    final service = SalePrintService.instance;
    final id = '${saleRow['id']}';
    return id.startsWith('sale:')
        ? service.saleFromMap({
            ...await PosDataService.instance.saleForInvoice(id.substring(5)),
            'customerName': s.name,
          })
        : _historicalInvoice(s, saleRow);
  }

  Future<void> sendStatement(PartyStatement statement) async {
    if (busy) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final period = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      initialDateRange: range ?? DateTimeRange(start: today, end: today),
      helpText: 'Statement dates · for one day, select it twice',
      saveText: 'Continue',
    );
    if (!mounted || period == null) return;
    await output(statement, 'Share', period: period);
  }

  Future<void> output(
    PartyStatement s,
    String action, {
    StatementRow? saleRow,
    DateTimeRange? period,
  }) async {
    if (busy) return;
    final whatsapp = action == 'WhatsApp';
    final format = action == 'Print'
        ? InvoiceShareFormat.pdf
        : await pickShareFormat(
            context,
            title: whatsapp
                ? 'Send on WhatsApp'
                : saleRow == null
                ? 'Share statement'
                : 'Share invoice',
          );
    if (!mounted || format == null) return;
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() => busy = true);
    try {
      if (saleRow != null) {
        final service = SalePrintService.instance;
        final sale = await _invoiceForRow(s, saleRow);
        final bytes = await service.buildNewSaleInvoice(sale);
        if (!mounted) return;
        await InvoiceShareService.share(
          bytes,
          sale.invoiceNumber,
          origin,
          partyName: s.name,
          format: format,
          whatsappPhone: whatsapp ? '${s.data['party']['phone'] ?? ''}' : null,
        );
        return;
      }
      if (period != null || s.data['pagination'] != null) {
        final complete = await PosDataService.instance.partyStatement(
          widget.kind,
          widget.id,
        );
        s = PartyStatement(
          complete,
          start: period?.start ?? s.start,
          end: period?.end ?? s.end,
        );
      }
      final bytes = await s.pdf();
      if (!mounted) return;
      if (action == 'Print') {
        await Printing.layoutPdf(
          name: InvoiceShareService.partyFilename(
            s.name,
            documentType: 'Ledger',
          ),
          onLayout: (_) => bytes,
        );
      } else {
        await InvoiceShareService.share(
          bytes,
          s.name,
          origin,
          partyName: s.name,
          documentType: 'Ledger',
          format: format,
          whatsappPhone: whatsapp ? (s.data['party']['phone'] ?? '') : null,
        );
      }
    } catch (e) {
      if (mounted)
        _toast(
          'Could not prepare ${saleRow == null ? 'statement' : 'invoice'}: $e',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Vyapar-style reminder: branded card + the bank-detail message from
  // Settings → WhatsApp → Payment reminder.
  Future<void> _sendReminder(PartyStatement s) async {
    if (busy) return;
    final format = await pickShareFormat(context, title: 'Send reminder');
    if (!mounted || format == null) return;
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() => busy = true);
    try {
      final branding = await SaleBranding.load();
      final pos = await PosDataService.instance.getPosSettings();
      final reminder = PaymentReminder.fromSettings(pos);
      final current = s.end == null
          ? s
          : PartyStatement(
              await PosDataService.instance.partyStatementPage(
                widget.kind,
                widget.id,
                {'page': 1},
              ),
            );
      final signed = current.customer ? current.closing : -current.closing;
      final amount = signed > 0 ? signed : 0;
      final user = AuthController.instance.currentUser ?? const {};
      final business = user['businessDetails'] is Map
          ? user['businessDetails'] as Map
          : const {};
      final email = (business['email'] ?? user['email'] ?? '').toString();
      final bytes = await buildPaymentReminderPdf(
        businessName: branding.name,
        businessEmail: email,
        amount: amount,
        details: reminder,
        partyName: s.name,
      );
      if (!mounted) return;
      await InvoiceShareService.share(
        bytes,
        'Reminder-${s.name}',
        origin,
        partyName: s.name,
        documentType: 'Payment Reminder',
        format: format,
        whatsappPhone: '${s.data['party']['phone'] ?? ''}',
        text: reminder.message(
          party: s.name,
          amount: 'Rs ${ledgerMoney(amount)}',
          businessName: branding.name,
        ),
      );
    } catch (e) {
      if (mounted) _toast('Could not prepare reminder: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> outputEntry(
    PartyStatement statement,
    StatementRow row,
    String action, {
    bool isSale = false,
  }) async {
    if (isSale && action == 'Preview') {
      return DocumentPreviewScreen.open(
        context,
        partyName: statement.name,
        reference: '${row['reference'] ?? row['id']}',
        loadPdf: () async => SalePrintService.instance.buildNewSaleInvoice(
          await _invoiceForRow(statement, row),
        ),
      );
    }
    if (isSale && action != 'Print') {
      return output(statement, action, saleRow: row);
    }
    final debit = (row['debit'] as num).toInt();
    final credit = (row['credit'] as num).toInt();
    final balance = (row['balance'] as num).toInt();
    final opening = balance - (statement.customer ? 1 : -1) * (debit - credit);
    final selected = PartyStatement({
      ...statement.data,
      'pagination': null,
      'opening': opening,
      'rows': [row],
    });
    if (action == 'Preview') {
      return DocumentPreviewScreen.open(
        context,
        title: 'Transaction preview',
        documentType: 'Ledger',
        partyName: statement.name,
        reference: '${row['reference'] ?? row['id']}',
        loadPdf: selected.pdf,
      );
    }
    await output(selected, action);
  }

  Future<void> payment(PartyStatement s, [StatementRow? sale]) async {
    if (sale == null && range != null) {
      try {
        s = PartyStatement(
          await PosDataService.instance.partyStatementPage(
            widget.kind,
            widget.id,
            {'page': 1},
          ),
        );
      } catch (e) {
        if (mounted) _toast('Could not load current balance: $e');
        return;
      }
      if (!mounted) return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PartyPaymentScreen(
          kind: widget.kind,
          id: widget.id,
          statement: sale == null ? PartyStatement(s.data) : s,
          sale: sale,
        ),
      ),
    );
    if (saved == true && mounted) await load();
  }

  Future<void> _pickDates() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final from = await showDatePicker(
      context: context,
      helpText: 'From date',
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
      initialDate: range?.start ?? now,
    );
    if (!mounted || from == null) return;
    final end = range?.end ?? now;
    final to = await showDatePicker(
      context: context,
      helpText: 'To date',
      firstDate: from,
      lastDate: DateTime(2100),
      initialDate: end.isBefore(from) ? from : end,
    );
    if (mounted && to != null) {
      setState(() => range = DateTimeRange(start: from, end: to));
      await load();
    }
  }

  void _filterDates(String period) {
    if (period == 'custom') {
      _pickDates();
      return;
    }
    final now = DateUtils.dateOnly(DateTime.now());
    setState(() {
      range = switch (period) {
        'today' => DateTimeRange(start: now, end: now),
        'month' => DateTimeRange(
          start: DateTime(now.year, now.month),
          end: now,
        ),
        _ => null,
      };
    });
    load();
  }

  void _toast(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _soon() => _toast('Ye feature abhi available nahi hai');

  @override
  Widget build(BuildContext context) {
    final s = data == null
        ? null
        : PartyStatement(data!, start: range?.start, end: range?.end);
    final ready = s != null && error == null;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _title,
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          s == null ? 'Party Details' : s.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'refresh') {
                load();
              } else if (s != null) {
                output(s, 'Print');
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'refresh', child: Text('Refresh')),
              if (ready)
                const PopupMenuItem(
                  value: 'print',
                  child: Text('Print statement'),
                ),
            ],
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          ready && MediaQuery.viewInsetsOf(context).bottom == 0
          ? _actions(s)
          : null,
      body: SafeArea(
        child: Column(
          children: [
            if (busy) const LinearProgressIndicator(color: _blue),
            if (error != null)
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(error!, textAlign: TextAlign.center),
                      ),
                      TextButton(onPressed: load, child: const Text('Retry')),
                    ],
                  ),
                ),
              )
            else if (s != null)
              Expanded(child: _list(s)),
          ],
        ),
      ),
    );
  }

  Widget _list(PartyStatement s) {
    final rows = s.rows.reversed.toList();
    return LoadMoreList(
      onLoadMore: hasMore && !busy && !loadingMore && !moreFailed
          ? () => load(append: true)
          : null,
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(7, 10, 7, 90),
          itemCount: rows.isEmpty
              ? 2
              : rows.length + 1 + (loadingMore || moreFailed ? 1 : 0),
          itemBuilder: (_, i) {
            if (i == 0) {
              return Column(
                children: [_summary(s), const SizedBox(height: 10), _search(s)],
              );
            }
            if (rows.isEmpty) {
              return const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No transactions found.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _grey),
                ),
              );
            }
            if (i > rows.length) {
              return LoadMoreFooter(
                loading: loadingMore,
                onRetry: () => load(append: true),
              );
            }
            return _entry(s, rows[i - 1]);
          },
        ),
      ),
    );
  }

  Widget _card({required Widget child}) => Material(
    color: Colors.white,
    elevation: 2,
    shadowColor: Colors.black38,
    borderRadius: BorderRadius.circular(8),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _summary(PartyStatement s) {
    final signed = s.customer ? s.closing : -s.closing;
    final color = signed >= 0 ? _green : _red;
    final phone = '${s.data['party']['phone'] ?? ''}';
    return _card(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        s.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: _dark, fontSize: 12.5),
                      ),
                      const SizedBox(height: 4),
                      if (phone.isNotEmpty)
                        InkWell(
                          onTap: () async {
                            await Clipboard.setData(ClipboardData(text: phone));
                            if (mounted) _toast('Phone number copied');
                          },
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  phone,
                                  style: const TextStyle(
                                    color: _grey,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.phone_in_talk_outlined,
                                size: 13,
                                color: _title,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 8,
                          backgroundColor: color.withValues(alpha: .12),
                          child: Icon(
                            signed >= 0 ? Icons.south_west : Icons.north_east,
                            size: 11,
                            color: color,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${signed >= 0 ? 'Receivable' : 'Payable'}: Rs ${ledgerMoney(signed.abs())}',
                          style: TextStyle(color: color, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            color: const Color(0xfffafafa),
            height: 40,
            child: Row(
              children: [
                _summaryButton(
                  Icons.notification_add_outlined,
                  'Send Reminder',
                  () => _sendReminder(s),
                ),
                const SizedBox(height: 26, child: VerticalDivider(width: 1)),
                _summaryButton(
                  Icons.assignment_outlined,
                  'Send Statement',
                  () => sendStatement(s),
                ),
              ],
            ),
          ),
          if (s.warning.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                s.warning,
                style: const TextStyle(color: Colors.deepOrange),
              ),
            ),
        ],
      ),
    );
  }

  Widget _summaryButton(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: TextButton.icon(
        onPressed: busy ? null : onTap,
        style: TextButton.styleFrom(foregroundColor: _blue),
        icon: Icon(icon, size: 17),
        label: Text(
          label,
          maxLines: 1,
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _search(PartyStatement statement) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _card(
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  query = value.trim();
                  revision++;
                  searchTimer?.cancel();
                  searchTimer = Timer(const Duration(milliseconds: 220), load);
                },
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'Search transactions',
                  hintStyle: TextStyle(color: _grey),
                  border: InputBorder.none,
                  isDense: true,
                  prefixIcon: Icon(Icons.search, color: _blue, size: 20),
                ),
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Filter by date',
              onSelected: _filterDates,
              icon: Icon(
                range == null ? Icons.filter_alt_outlined : Icons.filter_alt,
                color: _blue,
                size: 20,
              ),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'all', child: Text('All dates')),
                PopupMenuItem(value: 'today', child: Text('Today')),
                PopupMenuItem(value: 'month', child: Text('This month')),
                PopupMenuItem(value: 'custom', child: Text('Custom range')),
              ],
            ),
          ],
        ),
      ),
      if (range != null)
        Align(
          alignment: Alignment.centerLeft,
          child: InputChip(
            visualDensity: VisualDensity.compact,
            label: Text(statement.period),
            deleteButtonTooltipMessage: 'Clear date filter',
            onDeleted: () => _filterDates('all'),
          ),
        ),
    ],
  );

  String _dateTime(Object? raw) {
    final d = DateTime.tryParse('$raw')?.toLocal();
    if (d == null) return ledgerDate('$raw');
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    String two(int n) => n.toString().padLeft(2, '0');
    final date = '${two(d.day)} ${months[d.month - 1]}, ${two(d.year % 100)}';
    if ('$raw'.length <= 10) return date; // date only, no time saved
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$date  •  ${two(hour)}:${two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  Widget _entry(PartyStatement s, StatementRow r) {
    final outstanding = r['outstanding'] as int?;
    final total = r['total'] as int?;
    final unused = r['unused'] as int?;
    final debit = (r['debit'] as num).toInt();
    final credit = (r['credit'] as num).toInt();
    final balance = (r['balance'] as num).toInt();
    final items = r['items'] as List? ?? const [];
    final key = (r['id'] ?? r) as Object;
    final label = _english(r['label'], 'Transaction');
    final isSale =
        isCustomer &&
        (r['total'] is num ||
            r['type'] == 'SALE' ||
            RegExp(
              r'^sale\b|^pos invoice\b|^sales invoice\b',
              caseSensitive: false,
            ).hasMatch(label));

    String? status;
    var badge = _green;
    if (outstanding != null) {
      if (outstanding <= 0) {
        status = 'PAID';
      } else if (outstanding >= (total ?? 0)) {
        status = 'UNPAID';
        badge = _orange;
      } else {
        status = 'PARTIAL';
        badge = _blue;
      }
    } else if (unused != null) {
      status = unused == 0 ? 'USED' : 'UNUSED';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _card(
        child: InkWell(
          onTap: isSale
              ? () => _openSale(s, r)
              : items.isEmpty
              ? null
              : () => setState(() {
                  if (!expanded.remove(key)) expanded.add(key);
                }),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 11, 4, 6),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isSale ? 'Sale' : label,
                            style: const TextStyle(
                              color: _dark,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (status != null)
                            Container(
                              margin: const EdgeInsets.only(top: 6),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: badge.withValues(alpha: .14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                status,
                                style: TextStyle(
                                  color: badge,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '#${r['reference'] ?? ''}',
                            style: const TextStyle(color: _grey, fontSize: 11),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _dateTime(r['date']),
                            style: const TextStyle(color: _grey, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    _value('Total', total ?? (debit > 0 ? debit : credit)),
                    _value(
                      unused != null ? 'Unused' : 'Balance',
                      outstanding ?? unused ?? balance,
                    ),
                    _iconButton(
                      Icons.visibility_outlined,
                      isSale ? 'Preview invoice' : 'Preview transaction',
                      () => outputEntry(s, r, 'Preview', isSale: isSale),
                    ),
                    _iconButton(
                      Icons.print_outlined,
                      'Print',
                      () => outputEntry(s, r, 'Print'),
                    ),
                    _iconButton(
                      Icons.reply_outlined,
                      'Share',
                      () => outputEntry(s, r, 'Share', isSale: isSale),
                      mirrored: true,
                    ),
                    SizedBox(
                      width: 32,
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_vert, color: _grey),
                        onSelected: (v) async {
                          if (v == 'payment') return payment(s, r);
                          if (v == 'deletePayment') return _deletePayment(r);
                          return outputEntry(s, r, v, isSale: isSale);
                        },
                        itemBuilder: (_) => [
                          if (isCustomer &&
                              r['deletePaymentSource'] != null &&
                              AuthController.instance.isManagerUser())
                            const PopupMenuItem(
                              value: 'deletePayment',
                              child: Text('Delete payment'),
                            ),
                          const PopupMenuItem(
                            value: 'Share',
                            child: Text('Share'),
                          ),
                          const PopupMenuItem(
                            value: 'WhatsApp',
                            child: Text('Send via WhatsApp'),
                          ),
                          const PopupMenuItem(
                            value: 'Print',
                            child: Text('Print'),
                          ),
                          if (isCustomer && (outstanding ?? 0) > 0)
                            const PopupMenuItem(
                              value: 'payment',
                              child: Text('Receive payment'),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (expanded.contains(key))
                  for (final item in items)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(right: 6),
                      title: Text(_english(item['name'], 'Item')),
                      subtitle: Text(
                        '${item['qty'] ?? ''} ${item['unit'] ?? ''}',
                      ),
                      trailing: Text(
                        'Rs ${ledgerMoney((item['amount'] as num).toInt())}',
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _value(String label, int value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: _grey, fontSize: 11)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'Rs ${ledgerMoney(value)}',
            style: const TextStyle(
              color: _dark,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _iconButton(
    IconData icon,
    String tooltip,
    VoidCallback onTap, {
    bool mirrored = false,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: busy ? null : onTap,
      icon: Transform.flip(
        flipX: mirrored,
        child: Icon(icon, size: 19, color: _grey),
      ),
    );
  }

  Future<void> _newSale(PartyStatement s) async {
    if (!AuthController.instance.canViewNavIndex(1)) {
      _toast('You do not have permission for New Sale');
      return;
    }
    final party = s.data['party'] as Map? ?? const {};
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SellScreen(
          embedded: false,
          initialCustomer: {
            'id': widget.id,
            'name': party['name'],
            'phone': party['phone'],
            'email': party['email'],
          },
        ),
      ),
    );
    if (mounted) await load();
  }

  // Vyapar-style actions sheet: grouped icon grid of everything creatable
  // from this party's ledger.
  Future<void> _openActions(PartyStatement s) async {
    final party = s.data['party'] as Map? ?? const {};
    final initialCustomer = {
      'id': widget.id,
      'name': party['name'],
      'phone': party['phone'],
    };
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        Widget tile(IconData icon, String label, String value) => SizedBox(
          width: 84,
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => Navigator.of(sheetContext).pop(value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _blue.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, size: 21, color: _blue),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      height: 1.25,
                      color: _title,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        Widget section(String title, List<Widget> tiles) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: _title,
                ),
              ),
            ),
            Wrap(children: tiles),
          ],
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 8),
                if (isCustomer)
                  section('Sale Transactions', [
                    tile(Icons.receipt_long_outlined, 'Sale Invoice', 'sale'),
                    tile(Icons.currency_rupee, 'Payment-In', 'payment'),
                    tile(
                      Icons.assignment_return_outlined,
                      'Cr. Note/ Sale Return',
                      'return',
                    ),
                    tile(
                      Icons.shopping_bag_outlined,
                      'Sale Order',
                      'doc:salesOrder',
                    ),
                    tile(
                      Icons.description_outlined,
                      'Estimate/ Quotation',
                      'doc:estimate',
                    ),
                    tile(
                      Icons.local_shipping_outlined,
                      'Delivery Note',
                      'doc:deliveryNote',
                    ),
                  ])
                else
                  section('Purchase Transactions', [
                    tile(Icons.shopping_cart_outlined, 'Purchase', 'purchase'),
                    tile(Icons.currency_rupee, 'Payment-Out', 'payment'),
                  ]),
                section('Other Transactions', [
                  tile(Icons.wallet_outlined, 'Expenses', 'expenses'),
                ]),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => Navigator.of(sheetContext).pop(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(
                      color: Color(0xff222222),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    if (action.startsWith('doc:')) {
      final kind = OrderDocumentKind.values.firstWhere(
        (k) => 'doc:${k.name}' == action,
      );
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => EstimateCreateScreen(
            kind: kind,
            initialCustomer: initialCustomer,
          ),
        ),
      );
      if (mounted) await load();
      return;
    }
    switch (action) {
      case 'sale':
        await _newSale(s);
      case 'purchase':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const SellScreen(embedded: false, purchase: true),
          ),
        );
        if (mounted) await load();
      case 'payment':
        await payment(s);
      case 'return':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const ReturnsScreen(embedded: false),
          ),
        );
        if (mounted) await load();
      case 'expenses':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const AccountsModuleScreen(
              embedded: false,
              bookTab: 'expenses',
            ),
          ),
        );
        if (mounted) await load();
      case 'reminder':
        _sendReminder(s);
      case 'statement':
        await sendStatement(s);
    }
  }

  Widget _actions(PartyStatement s) {
    Widget pill(String label, Color color, VoidCallback? onTap) => Expanded(
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          disabledBackgroundColor: color.withValues(alpha: .6),
          disabledForegroundColor: Colors.white,
          elevation: 4,
          minimumSize: const Size.fromHeight(42),
          shape: const StadiumBorder(),
        ),
        child: Text(
          label,
          maxLines: 1,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 13),
      child: Row(
        children: [
          pill(
            isCustomer ? 'Take Payment' : 'Make Payment',
            _blue,
            busy ? null : () => payment(s),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 46,
            child: FilledButton(
              onPressed: busy ? null : () => _openActions(s),
              style: FilledButton.styleFrom(
                backgroundColor: _title,
                disabledBackgroundColor: _title.withValues(alpha: .6),
                elevation: 4,
                minimumSize: const Size.fromHeight(42),
                padding: EdgeInsets.zero,
                shape: const StadiumBorder(),
              ),
              child: const Icon(Icons.add, color: Colors.white),
            ),
          ),
          const SizedBox(width: 8),
          pill(
            isCustomer ? 'Add Sale' : 'Add Purchase',
            _red,
            busy
                ? null
                : isCustomer
                ? () => _newSale(s)
                : _soon,
          ),
        ],
      ),
    );
  }
}
