import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'sale_branding.dart';

typedef StatementRow = Map<String, dynamic>;
final _amount = NumberFormat('#,##0.00', 'en_US');
String ledgerMoney(int cents) => _amount.format(cents / 100);
String ledgerDate(String iso) =>
    DateFormat('dd MMM yyyy', 'en_US').format(DateTime.parse(iso).toLocal());

class PartyStatement {
  final StatementRow data;
  final List<StatementRow> rows = [];
  int opening = 0, debit = 0, credit = 0;
  bool get customer => data['kind'] == 'customer';
  int get closing => opening + (customer ? 1 : -1) * (debit - credit);
  String get due => customer ? 'Receivable' : 'Payable';
  String get title => customer ? 'Customer ledger' : 'Supplier ledger';
  String get name => data['party']['name'];
  String get currency => data['currency'];
  String get contact => [
    data['party']['phone'],
    data['party']['email'],
  ].where((x) => x != null && x != '').join('  ·  ');
  String get warning => [
    if (data['offline'] == true) 'Saved copy',
    if ((data['rows'] as List).any((r) => r['pending'] == true))
      'Includes unconfirmed payments',
  ].join(' · ');
  final DateTime? start, end;
  String get period => start == null
      ? 'All dates'
      : start == end
      ? ledgerDate(start!.toIso8601String())
      : '${ledgerDate(start!.toIso8601String())} – ${ledgerDate(end!.toIso8601String())}';

  PartyStatement(this.data, {this.start, this.end}) {
    if (data['pagination'] != null) {
      final summary = data['summary'];
      opening = summary['opening'];
      debit = summary['debit'];
      credit = summary['credit'];
      rows.addAll(List<StatementRow>.from(data['rows']));
      return;
    }
    opening = data['opening'];
    final allocated = <String, int>{};
    for (final row in data['rows']) {
      final id = row['saleEntryId'];
      if (id is String)
        allocated.update(
          id,
          (n) => n + (row['credit'] as int),
          ifAbsent: () => row['credit'] as int,
        );
    }
    for (final row in data['rows']) {
      final date = DateTime.parse(row['date']).toLocal();
      final int d = row['debit'], c = row['credit'];
      if (start != null && date.isBefore(start!)) {
        opening += (customer ? 1 : -1) * (d - c);
        continue;
      }
      if (end != null &&
          !date.isBefore(DateTime(end!.year, end!.month, end!.day + 1))) {
        continue;
      }
      debit += d;
      credit += c;
      final due = row['outstanding'];
      rows.add({
        ...Map<String, dynamic>.from(row),
        'balance': closing,
        if (due is int)
          'outstanding': (due - (allocated[row['id']] ?? 0)).clamp(0, due),
      });
    }
  }

  Future<Uint8List> pdf() async {
    final branding = await SaleBranding.load();
    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(
        await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
      ),
      bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
    );
    final doc = pw.Document(theme: theme, title: '$title · $name');
    final navy = PdfColor.fromHex('#14344B'),
        teal = PdfColor.fromHex('#08786A'),
        muted = PdfColor.fromHex('#52687B'),
        light = PdfColor.fromHex('#EFF4F7');
    pw.Widget text(
      String label, {
      double size = 9,
      bool bold = false,
      PdfColor? color,
    }) => pw.Text(
      label,
      style: pw.TextStyle(
        fontSize: size,
        color: color ?? navy,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    );
    pw.Widget metric(String label, int value, {bool accent = false}) =>
        pw.Expanded(
          child: pw.Container(
            padding: const pw.EdgeInsets.all(10),
            color: accent ? navy : light,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                text(label, size: 8, color: accent ? PdfColors.white : muted),
                pw.SizedBox(height: 5),
                pw.FittedBox(
                  fit: pw.BoxFit.scaleDown,
                  child: text(
                    ledgerMoney(value),
                    size: 13,
                    bold: true,
                    color: accent ? PdfColors.white : navy,
                  ),
                ),
              ],
            ),
          ),
        );
    pw.TableRow line(
      List<String> values, {
      bool header = false,
      bool total = false,
    }) => pw.TableRow(
      repeat: header,
      decoration: pw.BoxDecoration(
        color: header
            ? navy
            : total
            ? light
            : PdfColors.white,
      ),
      children: [
        for (var i = 0; i < values.length; i++)
          pw.Container(
            alignment: i < 2
                ? pw.Alignment.centerLeft
                : pw.Alignment.centerRight,
            padding: const pw.EdgeInsets.symmetric(vertical: 7, horizontal: 5),
            child: text(
              values[i],
              size: 8.5,
              bold: header || total || i == 4,
              color: header ? PdfColors.white : navy,
            ),
          ),
      ],
    );
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(34),
        maxPages: 1000,
        header: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(bottom: 14),
          padding: const pw.EdgeInsets.only(bottom: 9),
          decoration: pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(width: 2, color: teal)),
          ),
          child: pw.Row(
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    text(title.toUpperCase(), color: teal, bold: true),
                    text(data['company'], size: 17, bold: true),
                    for (final line in branding.detailLines)
                      text(line, size: 8, color: muted),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  text('Account statement · $currency', bold: true),
                  text(period, color: muted),
                ],
              ),
            ],
          ),
        ),
        footer: (ctx) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              text(
                'As of ${ledgerDate(data['checked'])} · $currency',
                color: muted,
                size: 8,
              ),
              text(
                'Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                color: muted,
                size: 8,
              ),
            ],
          ),
        ),
        build: (ctx) => [
          text(name, bold: true, size: 15),
          if (contact.isNotEmpty) text(contact, color: muted),
          if (warning.isNotEmpty) text(warning, color: PdfColors.orange900),
          pw.SizedBox(height: 14),
          pw.Row(
            children: [
              metric('Opening', opening),
              metric('Debits', debit),
              metric('Credits', credit),
              metric(due, closing, accent: true),
            ],
          ),
          pw.SizedBox(height: 15),
          pw.Table(
            columnWidths: {
              0: const pw.FlexColumnWidth(1.1),
              1: const pw.FlexColumnWidth(2.5),
              2: const pw.FlexColumnWidth(1.1),
              3: const pw.FlexColumnWidth(1.1),
              4: const pw.FlexColumnWidth(1.2),
            },
            border: pw.TableBorder(
              horizontalInside: pw.BorderSide(
                color: PdfColors.grey300,
                width: .5,
              ),
            ),
            children: [
              line([
                'Date',
                'Transaction / reference',
                'Debit',
                'Credit',
                'Balance',
              ], header: true),
              for (final r in rows)
                line([
                  ledgerDate(r['date']),
                  '${r['label']}\n${r['reference'] ?? ''}',
                  r['debit'] == 0 ? '—' : ledgerMoney(r['debit']),
                  r['credit'] == 0 ? '—' : ledgerMoney(r['credit']),
                  ledgerMoney(r['balance']),
                ]),
              line([
                '',
                'Closing balance',
                ledgerMoney(debit),
                ledgerMoney(credit),
                ledgerMoney(closing),
              ], total: true),
            ],
          ),
          pw.SizedBox(height: 14),
          text(
            customer
                ? 'Positive balances are due from the customer.'
                : 'Positive balances are due to the supplier.',
            color: muted,
          ),
        ],
      ),
    );
    return doc.save();
  }
}
