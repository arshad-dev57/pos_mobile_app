import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import '../services/invoice_share_service.dart';
import '../services/party_statement.dart';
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
  int page=1, revision=0;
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
    final sale = ReceiptSaleData(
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
            'Invoice-${sale.invoiceNumber}.pdf',
          );
        },
      ),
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

  Future<void> load() async {
    final request=++revision;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final end=range?.end;
      final next = await PosDataService.instance.partyStatementPage(widget.kind,widget.id,{
        'page':page,'limit':20,'search':query,
        'from':range?.start.toUtc().toIso8601String(),
        if(end!=null) 'until':DateTime(end.year,end.month,end.day+1).toUtc().toIso8601String(),
      });
      if (mounted && request==revision) setState(() {data=next;page=next['pagination']['page'];});
    } catch (e) {
      if (mounted && request==revision) setState(() => error = e.toString());
    } finally {
      if (mounted && request==revision) setState(() => busy = false);
    }
  }

  Future<void> output(PartyStatement s, String action) async {
    if (busy) return;
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    setState(() => busy = true);
    try {
      if (s.data['pagination'] != null) {
        s=PartyStatement(await PosDataService.instance.partyStatement(widget.kind,widget.id),start:s.start,end:s.end);
      }
      final bytes = await s.pdf();
      if (!mounted) return;
      if (action == 'Print') {
        await Printing.layoutPdf(
          name: 'Ledger-${s.name}.pdf',
          onLayout: (_) => bytes,
        );
      } else if (action == 'WhatsApp image') {
        final pages = await Printing.raster(
          bytes,
          dpi: 140,
        ).asyncMap((page) => page.toPng()).toList();
        if (!mounted) return;
        await InvoiceShareService.shareImage(
          pages,
          s.name,
          origin,
          ledger: true,
          whatsappPhone: '${s.data['party']['phone'] ?? ''}',
        );
      } else {
        await InvoiceShareService.share(
          bytes,
          s.name,
          origin,
          ledger: true,
          whatsappPhone: action == 'WhatsApp'
              ? (s.data['party']['phone'] ?? '')
              : null,
        );
      }
    } catch (e) {
      if (mounted) _toast('Could not prepare statement: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> outputEntry(
    PartyStatement statement,
    StatementRow row,
    String action,
  ) async {
    final debit = (row['debit'] as num).toInt();
    final credit = (row['credit'] as num).toInt();
    final balance = (row['balance'] as num).toInt();
    final opening = balance - (statement.customer ? 1 : -1) * (debit - credit);
    final selected = PartyStatement({
      ...statement.data,
      'pagination':null,
      'opening': opening,
      'rows': [row],
    });
    await output(selected, action);
  }

  Future<void> payment(PartyStatement s, [StatementRow? sale]) async {
    if (sale == null && range != null) {
      try {
        s = PartyStatement(await PosDataService.instance.partyStatementPage(widget.kind,widget.id,{'page':1}));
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
      page=1; await load();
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
    page=1;load();
  }

  /// Lets the user pick how to send on WhatsApp — PDF document or images.
  Future<String?> _pickWhatsAppFormat() {
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
              child: Text(
                'Send on WhatsApp',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('Send as PDF'),
              subtitle: const Text('Document, one file'),
              onTap: () => Navigator.pop(ctx, 'WhatsApp'),
            ),
            ListTile(
              leading: const Icon(Icons.image_outlined),
              title: const Text('Send as image'),
              subtitle: const Text('One image per page'),
              onTap: () => Navigator.pop(ctx, 'WhatsApp image'),
            ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    );
  }

  Future<void> _outputWhatsApp(PartyStatement s) async {
    final format = await _pickWhatsAppFormat();
    if (format != null) await output(s, format);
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
    final rows=s.rows.reversed.toList();
    final meta=s.data['pagination'];
    return RefreshIndicator(
      onRefresh: load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(7, 10, 7, 90),
        itemCount: rows.isEmpty ? 2 : rows.length + 1,
        itemBuilder: (_, i) {
          if (i == 0) {
            return Column(
              children: [_summary(s), const SizedBox(height: 10), _search(s),
                Row(mainAxisAlignment:MainAxisAlignment.center,children:[
                  IconButton(tooltip:'Previous page',icon:const Icon(Icons.chevron_left),onPressed:busy || page<=1 ? null : (){page--;load();}),
                  Text("Page $page of ${meta['pages']} · ${meta['total']} entries"),
                  IconButton(tooltip:'Next page',icon:const Icon(Icons.chevron_right),onPressed:busy || meta['hasNext']!=true ? null : (){page++;load();}),
                ]),
              ],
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
          return _entry(s, rows[i - 1]);
        },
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
                  () => _outputWhatsApp(s),
                ),
                const SizedBox(height: 26, child: VerticalDivider(width: 1)),
                _summaryButton(
                  Icons.assignment_outlined,
                  'Send Statement',
                  () => output(s, 'Share PDF'),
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
                  query=value.trim(); page=1; searchTimer?.cancel();
                  searchTimer=Timer(const Duration(milliseconds:220),load);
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
                      Icons.print_outlined,
                      'Print',
                      () => outputEntry(s, r, 'Print'),
                    ),
                    _iconButton(
                      Icons.reply_outlined,
                      'Share PDF',
                      () => outputEntry(s, r, 'Share PDF'),
                      mirrored: true,
                    ),
                    SizedBox(
                      width: 32,
                      child: PopupMenuButton<String>(
                        padding: EdgeInsets.zero,
                        icon: const Icon(Icons.more_vert, color: _grey),
                        onSelected: (v) async {
                          if (v == 'payment') return payment(s, r);
                          if (v == 'whatsapp') {
                            final format = await _pickWhatsAppFormat();
                            if (format != null) await outputEntry(s, r, format);
                            return;
                          }
                          return outputEntry(s, r, v);
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'Share PDF',
                            child: Text('Share as PDF'),
                          ),
                          const PopupMenuItem(
                            value: 'whatsapp',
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

  Future<void> _openActions(PartyStatement s) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) {
        Widget tile(IconData icon, String label, String value) => ListTile(
          leading: CircleAvatar(
            radius: 18,
            backgroundColor: _blue.withValues(alpha: .1),
            child: Icon(icon, size: 18, color: _blue),
          ),
          title: Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          trailing: const Icon(Icons.chevron_right, color: _grey),
          onTap: () => Navigator.of(sheetContext).pop(value),
        );
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xffe0e0e0),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  s.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _title,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              if (isCustomer) ...[
                tile(
                  Icons.receipt_long_outlined,
                  'Sales Invoice',
                  'sale',
                ),
                tile(Icons.payments_outlined, 'Payment In', 'payment'),
                tile(
                  Icons.assignment_return_outlined,
                  'Credit Note',
                  'credit',
                ),
              ] else ...[
                tile(
                  Icons.receipt_long_outlined,
                  'Purchase Invoice',
                  'purchase',
                ),
                tile(Icons.payments_outlined, 'Payment Out', 'payment'),
                tile(
                  Icons.assignment_return_outlined,
                  'Debit Note',
                  'debit',
                ),
              ],
              tile(
                Icons.notification_add_outlined,
                'Send Reminder',
                'reminder',
              ),
              tile(
                Icons.assignment_outlined,
                'Send Statement',
                'statement',
              ),
              const SizedBox(height: 10),
            ],
          ),
        );
      },
    );
    if (!mounted || action == null) return;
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
      case 'credit':
      case 'debit':
        _soon();
      case 'reminder':
        _outputWhatsApp(s);
      case 'statement':
        output(s, 'Share PDF');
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
          pill(isCustomer ? 'Add Sale' : 'Add Purchase', _red, _soon),
        ],
      ),
    );
  }
}
