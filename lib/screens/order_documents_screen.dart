import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../controllers/auth_controller.dart';
import '../core/config/app_config.dart';
import '../core/network/api_client.dart';
import '../models/order_document_kind.dart';
import '../services/sale_pdf_document.dart';
import 'document_preview_screen.dart';
import 'estimate_create_screen.dart';
import 'sales_screen.dart';

const _red = Color(0xFFE91E3C);
const _blue = Color(0xFF0A73D9);
const _blueSoft = Color(0xFFE6F2FD);
const _pageBg = Color(0xFFE3F2FD);
const _ink = Color(0xFF383C4F);
const _muted = Color(0xFF9497AB);
const _line = Color(0xFFD9DAE5);

enum _Filter { all, open, closed }

class OrderDocumentsScreen extends StatefulWidget {
  const OrderDocumentsScreen({super.key, required this.kind});
  final OrderDocumentKind kind;

  @override
  State<OrderDocumentsScreen> createState() => _OrderDocumentsScreenState();
}

class _OrderDocumentsScreenState extends State<OrderDocumentsScreen> {
  final rows = <Map>[];
  int? next;
  bool loading = false;
  bool converting = false;
  final deleting = <String>{};
  String? error;
  String query = '';
  _Filter filter = _Filter.all;
  late final company = ApiClient.instance.activeCompanyId;

  bool get canConvert => widget.kind != OrderDocumentKind.deliveryNote;

  List<Map> get visible => rows.where((row) {
    final closed = orderDocumentConverted(row);
    if (filter == _Filter.open && closed) return false;
    if (filter == _Filter.closed && !closed) return false;
    final text =
        '${row['customer']} ${row['number']} '
                '${row['invoiceNumber'] ?? ''}'
            .toLowerCase();
    return text.contains(query.trim().toLowerCase());
  }).toList();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<Map> request(
    String suffix, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    final token = AuthController.instance.session?.accessToken;
    if (token == null || company != ApiClient.instance.activeCompanyId) {
      throw StateError('Reopen this page after signing in.');
    }
    final res = await ApiClient.instance.authRequest(
      token,
      method,
      '${widget.kind.endpoint}$suffix',
      body: body,
      companyIdOverride: company,
    );
    if (!res.success || res.data is! Map) throw StateError(res.message);
    return res.data as Map;
  }

  Future<void> load({bool more = false}) async {
    if (loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await request(more ? '?before=$next' : '');
      if (!mounted) return;
      if (!more) rows.clear();
      rows.addAll((data['rows'] as List).cast<Map>());
      next = data['next'] as int?;
    } catch (e) {
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showError(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
  }

  Future<void> _preview(Map saved) => DocumentPreviewScreen.open(
    context,
    reference: '${saved['number']}',
    title: widget.kind.title,
    partyName: '${saved['document']?['customer']?['name'] ?? ''}',
    documentType: switch (widget.kind) {
      OrderDocumentKind.estimate => 'Quotation',
      OrderDocumentKind.salesOrder => 'Sales Order',
      OrderDocumentKind.deliveryNote => 'Delivery Note',
    },
    loadPdf: () => buildOrderDocumentPdf(widget.kind, saved),
  );

  Future<void> open({Map? row}) async {
    try {
      final saved = row == null
          ? await Navigator.push<Map>(
              context,
              MaterialPageRoute(
                builder: (_) => EstimateCreateScreen(kind: widget.kind),
              ),
            )
          : await request('/${row['id']}');
      if (saved == null || !mounted) return;
      await _preview(saved);
      if (mounted) await load();
    } catch (e) {
      showError(e);
    }
  }

  Future<void> _openInvoice(Map row) async {
    try {
      final saved = await request('/${row['id']}');
      final saleId = '${saved['saleId'] ?? ''}';
      if (!mounted) return;
      if (saleId.isEmpty) {
        await _preview(saved);
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SalesScreen(embedded: false, focusInvoice: saleId),
        ),
      );
    } catch (e) {
      showError(e);
    }
  }

  Future<void> edit(Map row) async {
    try {
      final saved = await request('/${row['id']}');
      if (!mounted) return;
      // Converted documents are read-only — open the posted invoice.
      if (orderDocumentConverted(saved)) {
        await _openInvoice(row);
        return;
      }
      final updated = await Navigator.push<Map>(
        context,
        MaterialPageRoute(
          builder: (_) => EstimateCreateScreen(kind: widget.kind, edit: saved),
        ),
      );
      if (updated != null && mounted) await load();
    } catch (e) {
      showError(e);
    }
  }

  Future<void> deleteEstimate(Map row) async {
    final id = row['id'] as String;
    if (!deleting.add(id)) return;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Delete estimate?'),
          content: Text('Delete ${row['number']} for ${row['customer']}?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      await request('/${Uri.encodeComponent(id)}', method: 'DELETE');
      if (!mounted) return;
      setState(() => rows.removeWhere((r) => r['id'] == id));
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Estimate deleted.')));
    } catch (e) {
      showError(e);
      if (mounted) await load();
    } finally {
      deleting.remove(id);
    }
  }

  Future<void> convertRow(Map row) async {
    if (converting) return;
    setState(() => converting = true);
    try {
      final method = await showDialog<String>(
        context: context,
        builder: (c) => SimpleDialog(
          title: const Text('Invoice payment method'),
          children: [
            for (final m in ['Cash', 'Card', 'Credit'])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(c, m),
                child: Text(m),
              ),
          ],
        ),
      );
      if (method == null) return;
      await request(
        '/${row['id']}/convert',
        method: 'POST',
        body: {'paymentMethod': method},
      );
      if (mounted) await load();
    } catch (e) {
      showError(e);
    } finally {
      if (mounted) setState(() => converting = false);
    }
  }

  Widget chip(_Filter value, String label) {
    final selected = filter == value;
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: () => setState(() => filter = value),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFFFDE8EC) : Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: selected ? _red : _line, width: 1.5),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 14, color: selected ? _red : _muted),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = visible;
    final title = widget.kind.title;
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Text(
          '$title Details',
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
        ),
        shape: const Border(bottom: BorderSide(color: Color(0xFFEDEDF2))),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _red,
        foregroundColor: Colors.white,
        shape: const StadiumBorder(),
        onPressed: () => open(),
        icon: const Icon(Icons.add),
        label: Text('Add $title'),
      ),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            height: 60,
            width: double.infinity,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(14, 8, 0, 12),
              children: [
                chip(_Filter.all, 'All'),
                chip(_Filter.open, 'Open $title'),
                chip(_Filter.closed, 'Closed $title'),
              ],
            ),
          ),
          if (loading) const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: RefreshIndicator(
              onRefresh: load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(7, 10, 7, 90),
                children: [
                  TextField(
                    onChanged: (v) => setState(() => query = v),
                    decoration: InputDecoration(
                      hintText: 'Search $title/Quotations',
                      hintStyle: const TextStyle(color: _muted, fontSize: 14),
                      prefixIcon: const Icon(Icons.search, color: _blue),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 18),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 11),
                  if (error != null)
                    ListTile(
                      title: Text(error!),
                      trailing: TextButton(
                        onPressed: load,
                        child: const Text('Retry'),
                      ),
                    ),
                  if (items.isEmpty && !loading && error == null)
                    ListTile(title: Text('No ${title.toLowerCase()}s found')),
                  for (final row in items)
                    _DocumentCard(
                      row: row,
                      onTap: () => orderDocumentConverted(row)
                          ? _openInvoice(row)
                          : edit(row),
                      onPreview: () => open(row: row),
                      onConvert: canConvert && !converting
                          ? () => convertRow(row)
                          : null,
                      showConvert: canConvert,
                      onDelete:
                          widget.kind == OrderDocumentKind.estimate &&
                              !orderDocumentConverted(row)
                          ? () => deleteEstimate(row)
                          : null,
                    ),
                  if (next != null)
                    TextButton(
                      onPressed: loading ? null : () => load(more: true),
                      child: const Text('Load more'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentCard extends StatelessWidget {
  const _DocumentCard({
    required this.row,
    required this.onTap,
    required this.onPreview,
    required this.onConvert,
    required this.showConvert,
    required this.onDelete,
  });
  final Map row;
  final VoidCallback onTap;
  final VoidCallback onPreview;
  final VoidCallback? onConvert;
  final bool showConvert;
  final VoidCallback? onDelete;

  String money(dynamic v) {
    final n = num.tryParse('$v'.replaceAll(',', '')) ?? 0;
    final parts = n.abs().toStringAsFixed(2).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    final currency = row['currency'] == 'PKR' ? 'Rs' : '${row['currency']}';
    return '$currency ${n < 0 ? '-' : ''}$whole.${parts[1]}';
  }

  String get when {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    String two(int v) => v.toString().padLeft(2, '0');
    final d = DateTime.tryParse('${row['date']}');
    var text = d == null
        ? '${row['date']}'
        : '${two(d.day)} ${months[d.month - 1]}, ${two(d.year % 100)}';
    // Time tabhi dikhega jab API createdAt bheje.
    final t = DateTime.tryParse('${row['createdAt']}')?.toLocal();
    if (t != null) {
      final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
      text += '  •  ${two(h)}:${two(t.minute)} ${t.hour < 12 ? 'AM' : 'PM'}';
    }
    return text;
  }

  @override
  Widget build(BuildContext context) {
    final invoice = row['invoiceNumber'];
    final closed = orderDocumentConverted(row);
    const small = TextStyle(color: _muted, fontSize: 12.5);
    return Card(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      '${row['customer']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: closed
                          ? const Color(0xFFD5F5E8)
                          : const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      closed ? 'CLOSED' : 'OPEN',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: closed
                            ? const Color(0xFF12B76A)
                            : const Color(0xFFF59E0B),
                      ),
                    ),
                  ),
                  const Spacer(),
                  const SizedBox(width: 8),
                  Text(
                    '#${row['number']}'.replaceFirst('##', '#'),
                    style: small,
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: onPreview,
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(
                        Icons.visibility_outlined,
                        size: 19,
                        color: _blue,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      money(row['total']),
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(when, style: small),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Balance', style: small),
                        const SizedBox(height: 7),
                        Text(
                          money(row['balance'] ?? row['total']),
                          style: small,
                        ),
                      ],
                    ),
                  ),
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'Delete estimate',
                      icon: const Icon(Icons.delete_outline, color: _red),
                      onPressed: onDelete,
                    ),
                  if (closed || showConvert)
                    TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: _blueSoft,
                        foregroundColor: _blue,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        minimumSize: const Size(0, 40),
                      ),
                      onPressed: closed ? onTap : onConvert,
                      child: Text(closed ? 'See Invoice #$invoice' : 'Convert'),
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

Future<Uint8List> buildOrderDocumentPdf(OrderDocumentKind kind, Map row) async {
  final doc = await salePdfDocument();
  final d = row['document'] as Map;
  final business = d['business'] as Map? ?? {};
  final transport = d['transport'] as Map? ?? {};
  final customer = d['customer'] as Map? ?? {};
  final items = (d['items'] as List?) ?? const [];
  final hasDiscount = items.any(
    (i) => (((i as Map)['discountPct'] as num?) ?? 0) > 0,
  );

  const ink = PdfColor.fromInt(0xff383c4f);
  const muted = PdfColor.fromInt(0xff9497ab);
  const accent = PdfColor.fromInt(0xff1b7ad1);
  const border = PdfColor.fromInt(0xffe3e6ee);

  final currency = '${d['currency'] ?? 'PKR'}' == 'PKR'
      ? 'Rs'
      : '${d['currency'] ?? ''}';
  String money(dynamic v) {
    final n = (v as num?)?.toDouble() ?? 0;
    final parts = n.abs().toStringAsFixed(2).split('.');
    final whole = parts[0].replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$currency ${n < 0 ? '-' : ''}$whole.${parts[1]}';
  }

  String niceDate(dynamic v) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final date = DateTime.tryParse('$v');
    if (date == null) return '$v';
    return '${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]}, ${date.year}';
  }

  Future<pw.ImageProvider?> image(String? src, {bool asset = false}) async {
    try {
      if (asset) {
        return pw.MemoryImage(
          (await rootBundle.load(src!)).buffer.asUint8List(),
        );
      }
      var url = (src ?? '').trim();
      if (url.isEmpty) return null;
      if (!url.startsWith('http')) {
        url = '${AppConfig.resolveApiUrl()}$url';
      }
      final res = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200 || res.bodyBytes.isEmpty) return null;
      return pw.MemoryImage(res.bodyBytes);
    } catch (_) {
      return null;
    }
  }

  final logo = await image('${business['logo'] ?? ''}');
  final brand = await image('assets/images/bisonstechs_logo.png', asset: true);

  pw.Widget cell(String label, String value, {bool end = false}) => pw.Expanded(
    child: pw.Column(
      crossAxisAlignment: end
          ? pw.CrossAxisAlignment.end
          : pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(color: muted, fontSize: 9.5)),
        pw.SizedBox(height: 3),
        pw.Text(value, style: const pw.TextStyle(color: ink, fontSize: 10.5)),
      ],
    ),
  );

  final title = switch (kind) {
    OrderDocumentKind.estimate => 'Quotation',
    OrderDocumentKind.salesOrder => 'Sales Order',
    OrderDocumentKind.deliveryNote => 'Delivery Note',
  };
  final forLabel = switch (kind) {
    OrderDocumentKind.estimate => 'Estimate for:',
    OrderDocumentKind.salesOrder => 'Order for:',
    OrderDocumentKind.deliveryNote => 'Deliver to:',
  };
  final noLabel = switch (kind) {
    OrderDocumentKind.estimate => 'Estimate No.',
    OrderDocumentKind.salesOrder => 'Order No.',
    OrderDocumentKind.deliveryNote => 'Note No.',
  };

  final billing = '${d['billingName'] ?? ''}'.trim();
  final custName = '${customer['name'] ?? ''}'.trim();
  final phone = '${d['billingNumber'] ?? customer['phone'] ?? ''}'.trim();

  doc.addPage(
    pw.MultiPage(
      margin: const pw.EdgeInsets.fromLTRB(28, 24, 28, 28),
      build: (_) => [
        // Brand header: business (left) · generated-on (right)
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (logo != null)
              pw.Padding(
                padding: const pw.EdgeInsets.only(right: 8),
                child: pw.Image(logo, width: 34, height: 34),
              ),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${business['name'] ?? ''}'.toUpperCase(),
                    style: pw.TextStyle(
                      color: ink,
                      fontSize: 12.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if ('${business['phone'] ?? ''}'.isNotEmpty)
                    pw.Text(
                      '${business['phone']}',
                      style: const pw.TextStyle(color: muted, fontSize: 9.5),
                    ),
                  if ('${business['address'] ?? ''}'.isNotEmpty)
                    pw.Text(
                      '${business['address']}',
                      style: const pw.TextStyle(color: muted, fontSize: 9.5),
                    ),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  'GENERATED ON',
                  style: const pw.TextStyle(color: muted, fontSize: 7.5),
                ),
                if (brand != null)
                  pw.Image(brand, height: 26)
                else
                  pw.Text(
                    'BisonsTechs',
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 12,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 14),
        pw.Center(
          child: pw.Text(
            title,
            style: pw.TextStyle(
              color: ink,
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
        pw.SizedBox(height: 12),
        // Party + number row
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    forLabel,
                    style: const pw.TextStyle(color: muted, fontSize: 10),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    custName,
                    style: pw.TextStyle(
                      color: ink,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (billing.isNotEmpty && billing != custName)
                    pw.Text(
                      'Billing name: $billing',
                      style: const pw.TextStyle(color: ink, fontSize: 10.5),
                    ),
                  if (phone.isNotEmpty)
                    pw.Text(
                      phone,
                      style: const pw.TextStyle(color: ink, fontSize: 10.5),
                    ),
                  if ('${customer['address'] ?? ''}'.isNotEmpty)
                    pw.Text(
                      '${customer['address']}',
                      style: const pw.TextStyle(color: muted, fontSize: 9.5),
                    ),
                ],
              ),
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  noLabel,
                  style: const pw.TextStyle(color: muted, fontSize: 10),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  '${row['number']}',
                  style: pw.TextStyle(
                    color: ink,
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  'Date: ${niceDate(d['date'])}',
                  style: const pw.TextStyle(color: ink, fontSize: 10.5),
                ),
                if ('${d['validUntil'] ?? ''}'.isNotEmpty)
                  pw.Text(
                    '${kind == OrderDocumentKind.deliveryNote ? 'Delivery' : 'Valid until'}: ${niceDate(d['validUntil'])}',
                    style: const pw.TextStyle(color: muted, fontSize: 9.5),
                  ),
                if ('${d['reference'] ?? ''}'.isNotEmpty)
                  pw.Text(
                    'Ref: ${d['reference']}',
                    style: const pw.TextStyle(color: muted, fontSize: 9.5),
                  ),
              ],
            ),
          ],
        ),
        if (transport.values.any((v) => '$v'.trim().isNotEmpty)) ...[
          pw.SizedBox(height: 6),
          pw.Text(
            [
              if ('${transport['transportName'] ?? ''}'.isNotEmpty)
                'Transport: ${transport['transportName']}',
              if ('${transport['rider'] ?? ''}'.isNotEmpty)
                'Rider: ${transport['rider']}',
              if ('${transport['location'] ?? ''}'.isNotEmpty)
                'Location: ${transport['location']}',
            ].join('   ·   '),
            style: const pw.TextStyle(color: muted, fontSize: 9.5),
          ),
        ],
        pw.SizedBox(height: 14),
        // Item cards
        for (final raw in items)
          () {
            final i = raw as Map;
            final description = orderItemDescription(i);
            final tax = ((i['taxRate'] as num?) ?? 0);
            return pw.Container(
              margin: const pw.EdgeInsets.only(bottom: 8),
              padding: const pw.EdgeInsets.fromLTRB(12, 9, 12, 10),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: border),
                borderRadius: pw.BorderRadius.circular(9),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${i['productName'] ?? ''}'.toUpperCase() +
                        (((i['count'] as num?) ?? 0) > 0
                            ? ' (Count: ${i['count']})'
                            : ''),
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (description.isNotEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(top: 2),
                      child: pw.Text(
                        description,
                        style: const pw.TextStyle(color: ink, fontSize: 10),
                      ),
                    ),
                  pw.SizedBox(height: 6),
                  pw.Row(
                    children: [
                      cell(
                        'Quantity',
                        '${i['quantity']} ${'${i['unitName'] ?? 'PCS'}'.toUpperCase()}',
                      ),
                      cell('Price/Unit', money(i['unitPrice'])),
                      if (hasDiscount)
                        cell(
                          'Disc',
                          ((i['discountPct'] as num?) ?? 0) > 0
                              ? '${i['discountPct']}%'
                              : '--',
                        ),
                      cell('Tax', tax > 0 ? '$tax%' : '--'),
                      cell('Amount', money(i['lineTotal']), end: true),
                    ],
                  ),
                ],
              ),
            );
          }(),
        // Pricing / Breakup card
        pw.Container(
          margin: const pw.EdgeInsets.only(top: 4),
          padding: const pw.EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: border),
            borderRadius: pw.BorderRadius.circular(9),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Pricing / Breakup',
                style: pw.TextStyle(
                  color: ink,
                  fontSize: 11.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              for (final e in [
                MapEntry('Sub Total', d['subtotal']),
                if (((d['discountTotal'] as num?) ?? 0) != 0)
                  MapEntry('Discount', d['discountTotal']),
                if (((d['taxTotal'] as num?) ?? 0) != 0)
                  MapEntry(
                    d['inclusive'] == true ? 'Tax (included)' : 'Tax',
                    d['taxTotal'],
                  ),
                if (((d['shipping'] as num?) ?? 0) != 0)
                  MapEntry('Shipping', d['shipping']),
                if (((d['packaging'] as num?) ?? 0) != 0)
                  MapEntry('Packaging', d['packaging']),
                if (((d['adjustment'] as num?) ?? 0) != 0)
                  MapEntry('Adjustment', d['adjustment']),
              ])
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        e.key,
                        style: const pw.TextStyle(color: muted, fontSize: 10.5),
                      ),
                      pw.Text(
                        money(e.value),
                        style: const pw.TextStyle(color: ink, fontSize: 10.5),
                      ),
                    ],
                  ),
                ),
              pw.SizedBox(height: 3),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    'Total Amount',
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    money(d['total']),
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        for (final e in {
          'Notes': d['notes'],
          'Terms and conditions': d['terms'],
        }.entries)
          if ('${e.value ?? ''}'.isNotEmpty)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 10),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    e.key,
                    style: pw.TextStyle(
                      color: ink,
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${e.value}',
                    style: const pw.TextStyle(color: muted, fontSize: 9.5),
                  ),
                ],
              ),
            ),
      ],
    ),
  );
  return doc.save();
}
