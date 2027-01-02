import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PaymentReminder {
  const PaymentReminder({
    this.bankName = '',
    this.accountNo = '',
    this.accountHolder = '',
    this.easypaisa = '',
    this.extraNote = '',
    this.template = defaultTemplate,
  });

  static const defaultTemplate =
      'Hi {party},\nPlease arrange payment of {amount}.\n{paymentDetails}\n'
      'Thank you,\n{business}\n{note}';
  final String template;
  final String bankName;
  final String accountNo;
  final String accountHolder;
  final String easypaisa;
  final String extraNote;

  factory PaymentReminder.fromSettings(Map settings) {
    final raw = settings['paymentReminder'];
    if (raw is! Map) return const PaymentReminder();
    String v(String k) => (raw[k] ?? '').toString().trim();
    return PaymentReminder(
      template: v('message').isEmpty ? defaultTemplate : v('message'),
      bankName: v('bankName'),
      accountNo: v('accountNo'),
      accountHolder: v('accountHolder'),
      easypaisa: v('easypaisa'),
      extraNote: v('extraNote'),
    );
  }

  Map<String, String> toJson() => {
    'message': template,
    'bankName': bankName,
    'accountNo': accountNo,
    'accountHolder': accountHolder,
    'easypaisa': easypaisa,
    'extraNote': extraNote,
  };

  /// Labelled payment rows, in card + message order.
  List<(String, String)> get paymentDetails => [
    if (bankName.isNotEmpty) ('Bank', bankName),
    if (accountNo.isNotEmpty) ('Account number', accountNo),
    if (accountHolder.isNotEmpty) ('Account holder', accountHolder),
    if (easypaisa.isNotEmpty) ('EasyPaisa', easypaisa),
  ];

  String message({
    required String amount,
    required String businessName,
    required String party,
  }) {
    final values = {
      'amount': amount,
      'business': businessName,
      'party': party,
      'note': extraNote,
      'paymentDetails': paymentDetails
          .map((row) => '${row.$1}: ${row.$2}')
          .join('\n'),
    };
    return template
        .split('\n')
        .where(
          (line) => !values.entries.any(
            (e) => e.value.isEmpty && line.trim() == '{${e.key}}',
          ),
        )
        .map(
          (line) => line.replaceAllMapped(
            RegExp(r'\{(amount|business|party|note|paymentDetails)\}'),
            (match) => values[match[1]]!,
          ),
        )
        .join('\n');
  }
}

/// [cents] is the ledger's minor-unit amount (same as `ledgerMoney`).
String _money(num cents) {
  final value = cents / 100;
  final negative = value < 0;
  final parts = value.abs().toStringAsFixed(2).split('.');
  final grouped = parts[0].replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  return '${negative ? '-' : ''}Rs $grouped.${parts[1]}';
}

String _date(DateTime d) {
  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Branded reminder card shared as an image on WhatsApp. Deliberately
/// logo-free: the coloured band carries the business identity instead.
Future<Uint8List> buildPaymentReminderPdf({
  required String businessName,
  required String businessEmail,
  required String partyName,
  required num amount,
  PaymentReminder? details,
  DateTime? date,
}) async {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf')),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );
  final doc = pw.Document(theme: theme, title: 'Payment reminder');

  const ink = PdfColor.fromInt(0xff14303c);
  const navy = PdfColor.fromInt(0xff10405a);
  const teal = PdfColor.fromInt(0xff0e7c6d);
  const tint = PdfColor.fromInt(0xffeaf4f1);
  const muted = PdfColor.fromInt(0xff5d7378);
  final rows = details?.paymentDetails ?? const <(String, String)>[];

  pw.Text label(
    String value,
    double size,
    PdfColor color, {
    bool bold = false,
    double spacing = 0,
  }) => pw.Text(
    value,
    maxLines: 1,
    softWrap: false,
    overflow: pw.TextOverflow.clip,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      letterSpacing: spacing == 0 ? null : spacing,
    ),
  );

  final height =
      360.0 + (rows.isEmpty ? 0 : 33.0 + ((rows.length + 1) ~/ 2) * 46.0);
  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(540, height, marginAll: 0),
      build: (_) => pw.Container(
        color: PdfColors.white,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.fromLTRB(30, 22, 30, 24),
              decoration: const pw.BoxDecoration(
                gradient: pw.LinearGradient(
                  colors: [navy, teal],
                  begin: pw.Alignment.centerLeft,
                  end: pw.Alignment.centerRight,
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      pw.Container(
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: pw.BoxDecoration(
                          borderRadius: pw.BorderRadius.circular(9),
                          border: pw.Border.all(
                            color: const PdfColor.fromInt(0xffa8cfd2),
                            width: .8,
                          ),
                        ),
                        child: label(
                          'PAYMENT REMINDER',
                          8.5,
                          PdfColors.white,
                          bold: true,
                          spacing: 1.4,
                        ),
                      ),
                      pw.Spacer(),
                      label(
                        _date(date ?? DateTime.now()),
                        10.5,
                        const PdfColor.fromInt(0xffcfe4e6),
                      ),
                    ],
                  ),
                  pw.SizedBox(height: 14),
                  label(businessName, 21, PdfColors.white, bold: true),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(30, 20, 30, 22),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    label('Amount due from', 10.5, muted, spacing: .4),
                    pw.SizedBox(height: 4),
                    label(partyName, 16.5, ink, bold: true),
                    pw.SizedBox(height: 13),
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                      decoration: pw.BoxDecoration(
                        color: tint,
                        borderRadius: pw.BorderRadius.circular(10),
                        border: pw.Border.all(
                          color: const PdfColor.fromInt(0xffc4ddd6),
                          width: 1,
                        ),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Row(
                            children: [
                              pw.Container(
                                width: 8,
                                height: 8,
                                decoration: const pw.BoxDecoration(
                                  color: teal,
                                  shape: pw.BoxShape.circle,
                                ),
                              ),
                              pw.SizedBox(width: 7),
                              label(
                                'TOTAL OUTSTANDING',
                                9.5,
                                teal,
                                bold: true,
                                spacing: 1.1,
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 7),
                          label(_money(amount), 30, ink, bold: true),
                        ],
                      ),
                    ),
                    if (rows.isNotEmpty) ...[
                      pw.SizedBox(height: 14),
                      label(
                        'PAYMENT DETAILS',
                        9,
                        muted,
                        bold: true,
                        spacing: 1.1,
                      ),
                      pw.SizedBox(height: 7),
                      pw.Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          for (final row in rows)
                            pw.Container(
                              width: 225,
                              padding: const pw.EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: pw.BoxDecoration(
                                color: const PdfColor.fromInt(0xfff4f8f7),
                                borderRadius: pw.BorderRadius.circular(7),
                                border: pw.Border.all(
                                  color: const PdfColor.fromInt(0xffdbe7e4),
                                  width: .7,
                                ),
                              ),
                              child: pw.Column(
                                crossAxisAlignment: pw.CrossAxisAlignment.start,
                                children: [
                                  label(row.$1, 8.5, muted),
                                  pw.SizedBox(height: 2),
                                  label(row.$2, 11.5, ink, bold: true),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                    pw.Spacer(),
                    pw.Divider(color: tint, thickness: 1.2),
                    pw.SizedBox(height: 9),
                    pw.Row(
                      children: [
                        label(
                          'Kindly arrange payment at your earliest.',
                          10,
                          muted,
                        ),
                        pw.Spacer(),
                        if (businessEmail.isNotEmpty)
                          label(businessEmail, 10, teal, bold: true),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}
