import 'sale_branding.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'receipt_service.dart';

String invoiceAmountWords(double value) {
  const units = [
    'Zero',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];
  String words(int n) {
    if (n < 20) return units[n];
    if (n < 100) {
      return [tens[n ~/ 10], if (n % 10 != 0) units[n % 10]].join(' ');
    }
    for (final scale in const {
      1000000000000: 'Trillion',
      1000000000: 'Billion',
      1000000: 'Million',
      1000: 'Thousand',
      100: 'Hundred',
    }.entries) {
      if (n >= scale.key) {
        return [
          words(n ~/ scale.key),
          scale.value,
          if (n % scale.key != 0) words(n % scale.key),
        ].join(' ');
      }
    }
    throw RangeError.value(n);
  }

  final paisa = (value.abs() * 100).round();
  return [
    if (value < 0) 'Minus',
    words(paisa ~/ 100),
    paisa ~/ 100 == 1 ? 'Rupee' : 'Rupees',
    if (paisa % 100 != 0) 'and ${words(paisa % 100)} Paisa',
    'only',
  ].join(' ');
}

String _money(num value) => value
    .toStringAsFixed(2)
    .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+\.)'), (m) => '${m[1]},');
String _qty(double n) =>
    n.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
String _two(int n) => n.toString().padLeft(2, '0');

pw.MultiPage classicSaleInvoice(
  ReceiptSaleData sale, {
  SaleBranding? branding,
  String layout = 'classic_sale',
  Map reportFields=const {},
  bool showLoyalty = true,
  String paperSize = 'A4',
}) {
  final a5 = paperSize == 'A5';
  final fs = a5 ? .72 : 1.0;
  final confirmation = layout == 'confirmation';
  final procurement = layout == 'procurement';
  final grid = layout == 'grid';
  final tax = layout == 'sales_tax';
  final ink = confirmation ? PdfColor.fromInt(0xff102f55) : PdfColors.black;
  final headerFill = confirmation
      ? PdfColor.fromInt(0xff185b99)
      : grid
      ? PdfColors.grey300
      : tax
      ? PdfColors.grey800
      : null;
  final date = sale.createdAt.toLocal();
  final details = sale.invoiceDetails;
  final transport = details['transport'];
  final previous = double.tryParse('${details['previousBalance']}') ?? 0.0;
  final due = (sale.total - sale.amountPaid).clamp(0.0, double.infinity);
  final qty = sale.items.fold<double>(0, (sum, item) => sum + item.qty);
  const rule = pw.BorderSide(width: .65);
  pw.Widget text(
    String value, {
    bool bold = false,
    double size = 11,
    PdfColor? color,
    bool right = false,
  }) => pw.Text(
    value,
    textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
    style: pw.TextStyle(
      color: color ?? ink,
      fontSize: size * fs,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      lineSpacing: 1.5,
    ),
  );
  pw.Widget block(
    String title,
    List<String> rows, {
    bool right = false,
    bool boldFirst = false,
  }) => pw.Column(
    crossAxisAlignment: right
        ? pw.CrossAxisAlignment.end
        : pw.CrossAxisAlignment.start,
    children: [
      text(title, bold: true, size: 11.5),
      for (final (index, line) in rows.indexed) ...[
        pw.SizedBox(height: 8),
        text(line, right: right, bold: boldFirst && index == 0),
      ],
    ],
  );
  const widths = {
    0: pw.FlexColumnWidth(.42),
    1: pw.FlexColumnWidth(3.18),
    2: pw.FlexColumnWidth(.8),
    3: pw.FlexColumnWidth(.9),
    4: pw.FlexColumnWidth(1.32),
    5: pw.FlexColumnWidth(1.17),
    6: pw.FlexColumnWidth(1.67),
  };
  pw.TableRow row(
    List<String> cells, {
    bool header = false,
    bool bold = false,
  }) => pw.TableRow(
    repeat: header,
    decoration: header && headerFill != null
        ? pw.BoxDecoration(color: headerFill)
        : null,
    verticalAlignment: pw.TableCellVerticalAlignment.middle,
    children: [
      for (final (index, cell) in cells.indexed)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          child: text(
            cell,
            bold: bold || header || index == 1,
            right: index >= 2,
            color: header && (confirmation || tax) ? PdfColors.white : null,
            size: 10.7,
          ),
        ),
    ],
  );
  pw.Widget amount(
    String label,
    num? value, {
    bool bold = false,
    bool points = false,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4.5),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(child: text(label, bold: bold)),
        text(
          '${points ? '' : 'Rs '}${_money(value ?? 0)}',
          bold: bold,
          right: true,
        ),
        if (points) ...[
          pw.SizedBox(width: 4),
          pw.SvgImage(
            width: 11,
            height: 11,
            svg:
                '<svg viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg"><circle cx="10" cy="10" r="10" fill="#383838"/><path fill="white" d="M10 4 L12 8 L16 8 L13 11 L14 15 L10 13 L6 15 L7 11 L4 8 L8 8 Z"/></svg>',
          ),
        ],
      ],
    ),
  );
  return pw.MultiPage(
    pageFormat: a5 ? PdfPageFormat.a5 : PdfPageFormat.a4,
    margin: a5
        ? const pw.EdgeInsets.fromLTRB(34, 28, 34, 22)
        : const pw.EdgeInsets.fromLTRB(55, 45, 55, 36),
    header: (_) =>
        branding?.header(
          ink: ink,
          procurement: procurement,
          number: layout == 'classic_sale' ? null : sale.invoiceNumber,
        ) ??
        pw.SizedBox(),
    build: (_) => [
      pw.Container(height: procurement ? 3 : 1.7, color: ink),
      pw.SizedBox(height: 7),
      pw.Center(
        child: text(
          tax
              ? 'SALES TAX INVOICE'
              : procurement
              ? 'SALES INVOICE'
              : 'Sale Invoice',
          bold: true,
          size: 15,
        ),
      ),
      pw.SizedBox(height: 20),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 36,
            child: block('Bill To', [
              '${details['billingName'] ?? sale.customerName}'.toUpperCase(),
              if(reportFields['contact']!=false) "Contact No. : ${details['billingNumber'] ?? sale.customerPhone}",
            ], boldFirst: true),
          ),
          pw.SizedBox(width: 12),
          if(reportFields['transport']!=false) pw.Expanded(
            flex: 38,
            child: block('Transportation Details', [
              for (final key in [
                'Transport Name',
                'Rider Name',
                'Delivery Date',
                'Delivery Location',
                'Contact Number',
              ])
                "${key == 'Rider Name' || key == 'Contact Number' ? key.toUpperCase() : key}: ${transport is Map ? transport[key] ?? '' : ''}",
            ]),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            flex: 26,
            child: block('Invoice Details', [
              'Invoice No. :\n${sale.invoiceNumber}',
              'Date : ${_two(date.day)}-${_two(date.month)}-${date.year}',
              "Time : ${_two(date.hour % 12 == 0 ? 12 : date.hour % 12)}:${_two(date.minute)} ${date.hour < 12 ? 'AM' : 'PM'}",
            ], right: true),
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Table(
        columnWidths: widths,
        border: grid || tax
            ? pw.TableBorder.all(width: .6)
            : const pw.TableBorder(
                top: rule,
                bottom: rule,
                horizontalInside: rule,
              ),
        children: [
          row([
            '#',
            'Item Name',
            'Qty',
            'UOM',
            'UNIT\nPRICE',
            'Net Rate',
            'Amount',
          ], header: true),
          for (final (i, item) in sale.items.indexed)
            row([
              '${i + 1}',
              [item.name.toUpperCase(),if(reportFields['description']!=false && item.description.trim().isNotEmpty) item.description.trim()].join('\n'),
              _qty(item.qty),
              item.unitName.toUpperCase(),
              'Rs ${_money(item.unitPrice)}',
              _money(item.qty == 0 ? 0 : item.total / item.qty),
              'Rs ${_money(item.total)}',
            ]),
          // Keep totals directly under the final item, even on short invoices.
          row([
            '',
            'Total',
            _qty(qty),
            '',
            '',
            '',
            'Rs ${_money(sale.subtotal)}',
          ], bold: true),
        ],
      ),
      pw.Container(
        child: pw.Column(
          children: [
            pw.SizedBox(height: 6),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  flex: 52,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if(reportFields['amountWords']!=false)...[text('Invoice Amount In Words', bold: true, size: 11.5),
                      pw.SizedBox(height: 8),
                      text(invoiceAmountWords(sale.total), size: 10.4)],
                      pw.SizedBox(height: 16),
                      block('Payment mode', [sale.paymentMethod]),
                    ],
                  ),
                ),
                pw.SizedBox(width: 18),
                pw.Expanded(
                  flex: 48,
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      text('Amounts', bold: true, size: 12),
                      pw.SizedBox(height: 6),
                      amount('Sub Total', sale.subtotal),
                      if (sale.discount > 0) amount('Discount', -sale.discount),
                      if (sale.tax > 0) amount('Tax', sale.tax),
                      for (final entry in sale.charges.entries.where(
                        (e) => e.value != 0,
                      ))
                        amount(
                          entry.key[0].toUpperCase() + entry.key.substring(1),
                          entry.value,
                        ),
                      pw.Divider(height: 3),
                      amount('Total', sale.total, bold: true),
                      amount('Received', sale.amountPaid),
                      if (sale.change > 0) amount('Change', sale.change),
                      pw.Divider(height: 3),
                      amount('Balance', due),
                      pw.Divider(height: 3),
                      pw.SizedBox(height: 8),
                      amount('Previous Balance', previous),
                      amount('Current Balance', previous + due),
                      if (showLoyalty)
                        for (final entry in sale.loyaltySummary.entries)
                          amount(entry.key, entry.value, points:true),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      if (sale.note.isNotEmpty) text('Note: ${sale.note}'),
    ],
  );
}
