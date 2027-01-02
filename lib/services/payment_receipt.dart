import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../services/party_statement.dart';
import 'classic_sale_invoice.dart';

/// The customizable text shared together with the payment-receipt image.
/// `paymentReceiptMessage` is the company's template (Settings → WhatsApp);
/// `{amount}`, `{party}` and `{business}` are substituted.
String paymentReceiptMessage(
  Map settings, {
  required bool received,
  required String amount,
  required String partyName,
  required String businessName,
}) {
  final custom = (settings['paymentReceiptMessage'] ?? '').toString().trim();
  final template = custom.isNotEmpty
      ? custom
      : received
      ? 'Payment received {amount} from {party} — {business}'
      : 'Payment of {amount} to {party} — {business}';
  return template
      .replaceAll('{amount}', amount)
      .replaceAll('{party}', partyName)
      .replaceAll('{business}', businessName);
}

/// Professional payment voucher: branded company header with contact lines,
/// party block with contact details, payment detail grid, cheque-style amount
/// strip with amount in words, invoice allocation table and signature row.
///
/// Layout rules (the pdf package silently drops overflowing content):
/// single-line clipped text everywhere except the note, generous fixed page
/// height, and an Expanded+Spacer pair absorbing any slack above the footer.
Future<Uint8List> buildPaymentReceiptPdf({
  required bool received,
  required String businessName,
  required String partyName,
  required String voucher,
  required String method,
  required int amountCents,
  required DateTime date,
  int? balanceCents,
  String note = '',
  pw.MemoryImage? logo,
  String companyAddress = '',
  String companyPhone = '',
  String companyEmail = '',
  String partyContact = '',
  int discountCents = 0,
  List<Map<String, dynamic>> allocations = const [],
}) async {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Regular.ttf')),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );
  final doc = pw.Document(
    theme: theme,
    title: received ? 'Payment In receipt' : 'Payment Out receipt',
  );

  const teal = PdfColor.fromInt(0xFF0F6E63);
  const red = PdfColor.fromInt(0xFFC0392B);
  const ink = PdfColor.fromInt(0xFF1D2B36);
  const muted = PdfColor.fromInt(0xFF5B6B78);
  const line = PdfColor.fromInt(0xFFDDE5EC);
  const soft = PdfColor.fromInt(0xFFF4F7FA);
  final accentColor = received ? teal : red;
  final tintColor = PdfColor.fromInt(received ? 0xFFE8F4F2 : 0xFFFAEDEB);

  String dateText() {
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  pw.Text txt(
    String value,
    double size,
    PdfColor color, {
    bool bold = false,
    double spacing = 0,
    bool wrap = false,
  }) => pw.Text(
    value,
    maxLines: wrap ? 3 : 1,
    softWrap: wrap,
    overflow: wrap ? null : pw.TextOverflow.clip,
    style: pw.TextStyle(
      fontSize: size,
      color: color,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      letterSpacing: spacing == 0 ? null : spacing,
    ),
  );

  pw.Widget meta(String label, String value) => pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      txt(label.toUpperCase(), 7.5, muted, bold: true, spacing: .8),
      pw.SizedBox(height: 2),
      txt(value, 11, ink, bold: true),
    ],
  );

  final companyContact = [
    companyAddress,
    [companyPhone, companyEmail].where((x) => x.isNotEmpty).join('  ·  '),
  ].where((x) => x.isNotEmpty).toList();

  final shown = allocations.take(8).toList();
  final extraAllocations = allocations.length - shown.length;
  final linkedTotal = allocations.fold<double>(
    0,
    (s, a) => s + (a['amount'] as num).toDouble(),
  );

  // Fixed deterministic height; the Spacer above the footer absorbs slack.
  final height =
      445.0 +
      companyContact.length * 12.0 +
      (partyContact.isEmpty ? 0 : 12.0) +
      (discountCents > 0 || balanceCents != null ? 30.0 : 0) +
      (shown.isEmpty ? 0 : 32.0 + shown.length * 16.0) +
      (note.trim().isEmpty ? 0 : 40.0);

  doc.addPage(
    pw.Page(
      pageFormat: PdfPageFormat(480, height, marginAll: 0),
      build: (_) => pw.Container(
        color: PdfColors.white,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(height: 5, color: accentColor),

            // ── Company header band ──
            pw.Container(
              color: ink,
              padding: const pw.EdgeInsets.fromLTRB(26, 15, 26, 15),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Row(
                    children: [
                      if (logo != null) ...[
                        pw.Container(
                          width: 40,
                          height: 40,
                          decoration: const pw.BoxDecoration(
                            color: PdfColors.white,
                            shape: pw.BoxShape.circle,
                          ),
                          alignment: pw.Alignment.center,
                          child: pw.ClipOval(
                            child: pw.Image(
                              logo,
                              width: 34,
                              height: 34,
                              fit: pw.BoxFit.contain,
                            ),
                          ),
                        ),
                        pw.SizedBox(width: 11),
                      ],
                      pw.Expanded(
                        child: txt(
                          businessName.toUpperCase(),
                          16,
                          PdfColors.white,
                          bold: true,
                          spacing: .3,
                        ),
                      ),
                      pw.SizedBox(width: 10),
                      txt(
                        received ? 'PAYMENT RECEIPT' : 'PAYMENT VOUCHER',
                        9.5,
                        const PdfColor.fromInt(0xFFB9C7D2),
                        bold: true,
                        spacing: 1.3,
                      ),
                    ],
                  ),
                  if (companyContact.isNotEmpty) ...[
                    pw.SizedBox(height: 5),
                    for (final line in companyContact)
                      txt(line, 9, const PdfColor.fromInt(0xFF9FB1BE)),
                  ],
                ],
              ),
            ),

            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(26, 16, 26, 0),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    // ── Title row ──
                    pw.Row(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              txt(
                                received ? 'Payment In' : 'Payment Out',
                                20,
                                ink,
                                bold: true,
                              ),
                              pw.SizedBox(height: 3),
                              txt(
                                'Voucher $voucher  ·  ${dateText()}',
                                10.5,
                                muted,
                              ),
                            ],
                          ),
                        ),
                        pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: pw.BoxDecoration(
                            color: accentColor,
                            borderRadius: pw.BorderRadius.circular(9),
                          ),
                          child: txt(
                            received ? 'RECEIVED' : 'PAID',
                            9,
                            PdfColors.white,
                            bold: true,
                            spacing: 1.2,
                          ),
                        ),
                      ],
                    ),

                    // ── Party block ──
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 14),
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: pw.BoxDecoration(
                        color: soft,
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Row(
                        children: [
                          pw.Container(
                            width: 34,
                            height: 34,
                            decoration: pw.BoxDecoration(
                              color: PdfColors.white,
                              shape: pw.BoxShape.circle,
                              border: pw.Border.all(color: line),
                            ),
                            alignment: pw.Alignment.center,
                            child: txt(
                              partyName.isEmpty
                                  ? 'P'
                                  : partyName[0].toUpperCase(),
                              14,
                              accentColor,
                              bold: true,
                            ),
                          ),
                          pw.SizedBox(width: 10),
                          pw.Expanded(
                            child: pw.Column(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                txt(
                                  received ? 'RECEIVED FROM' : 'PAID TO',
                                  7.5,
                                  muted,
                                  bold: true,
                                  spacing: .8,
                                ),
                                pw.SizedBox(height: 2),
                                txt(partyName, 13, ink, bold: true),
                                if (partyContact.isNotEmpty) ...[
                                  pw.SizedBox(height: 1),
                                  txt(partyContact, 9.5, muted),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Payment detail grid ──
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 10),
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: line),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Row(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              pw.Expanded(child: meta('Voucher no', voucher)),
                              pw.Expanded(child: meta('Date', dateText())),
                              pw.Expanded(child: meta('Method', method)),
                            ],
                          ),
                          if (discountCents > 0 || balanceCents != null) ...[
                            pw.SizedBox(height: 9),
                            pw.Row(
                              crossAxisAlignment: pw.CrossAxisAlignment.start,
                              children: [
                                pw.Expanded(
                                  child: discountCents > 0
                                      ? meta(
                                          'Discount',
                                          'Rs ${ledgerMoney(discountCents)}',
                                        )
                                      : pw.SizedBox(),
                                ),
                                pw.Expanded(
                                  child: balanceCents != null
                                      ? meta(
                                          received
                                              ? 'Balance receivable'
                                              : 'Balance payable',
                                          'Rs ${ledgerMoney(balanceCents.abs())}',
                                        )
                                      : pw.SizedBox(),
                                ),
                                pw.Expanded(child: pw.SizedBox()),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ── Amount strip (cheque style) ──
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 10),
                      decoration: pw.BoxDecoration(
                        border: pw.Border.all(color: accentColor, width: 1.2),
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        children: [
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: pw.BoxDecoration(
                              color: tintColor,
                              borderRadius: const pw.BorderRadius.vertical(
                                top: pw.Radius.circular(7),
                              ),
                            ),
                            child: pw.Row(
                              children: [
                                pw.Expanded(
                                  child: txt(
                                    received
                                        ? 'AMOUNT RECEIVED'
                                        : 'AMOUNT PAID',
                                    8.5,
                                    accentColor,
                                    bold: true,
                                    spacing: 1,
                                  ),
                                ),
                                txt(
                                  'Rs ${ledgerMoney(amountCents)}',
                                  19,
                                  accentColor,
                                  bold: true,
                                ),
                              ],
                            ),
                          ),
                          pw.Container(
                            width: double.infinity,
                            padding: const pw.EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: txt(
                              'IN WORDS  ·  ${invoiceAmountWords(amountCents / 100)}',
                              9.5,
                              muted,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // ── Invoice allocations ──
                    if (shown.isNotEmpty) ...[
                      pw.SizedBox(height: 12),
                      txt(
                        'APPLIED TO INVOICES',
                        8,
                        muted,
                        bold: true,
                        spacing: 1,
                      ),
                      pw.SizedBox(height: 5),
                      pw.Container(
                        decoration: pw.BoxDecoration(
                          border: pw.Border.all(color: line),
                          borderRadius: pw.BorderRadius.circular(8),
                        ),
                        child: pw.Column(
                          children: [
                            for (var i = 0; i < shown.length; i++)
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                decoration: pw.BoxDecoration(
                                  border:
                                      i < shown.length - 1 ||
                                          allocations.length > 1
                                      ? pw.Border(
                                          bottom: pw.BorderSide(
                                            color: line,
                                            width: .6,
                                          ),
                                        )
                                      : null,
                                ),
                                child: pw.Row(
                                  children: [
                                    pw.Expanded(
                                      child: txt(
                                        '${shown[i]['invoiceNumber'] ?? shown[i]['saleId'] ?? ''}',
                                        10,
                                        ink,
                                      ),
                                    ),
                                    txt(
                                      'Rs ${ledgerMoney(((shown[i]['amount'] as num) * 100).round())}',
                                      10,
                                      ink,
                                      bold: true,
                                    ),
                                  ],
                                ),
                              ),
                            if (allocations.length > 1)
                              pw.Container(
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                color: soft,
                                child: pw.Row(
                                  children: [
                                    pw.Expanded(
                                      child: txt(
                                        extraAllocations > 0
                                            ? 'Total applied (+$extraAllocations more)'
                                            : 'Total applied',
                                        9.5,
                                        muted,
                                        bold: true,
                                      ),
                                    ),
                                    txt(
                                      'Rs ${ledgerMoney((linkedTotal * 100).round())}',
                                      9.5,
                                      ink,
                                      bold: true,
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],

                    // ── Note ──
                    if (note.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 10),
                      pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          txt('NOTE', 7.5, muted, bold: true, spacing: .8),
                          pw.SizedBox(width: 8),
                          pw.Expanded(
                            child: txt(note.trim(), 10, ink, wrap: true),
                          ),
                        ],
                      ),
                    ],

                    // ── Signatures ──
                    pw.SizedBox(height: 26),
                    pw.Row(
                      children: [
                        pw.Expanded(
                          child: pw.Column(
                            children: [
                              pw.Container(height: .8, color: line),
                              pw.SizedBox(height: 3),
                              txt(
                                received ? 'Received by' : 'Paid by',
                                8.5,
                                muted,
                              ),
                            ],
                          ),
                        ),
                        pw.SizedBox(width: 60),
                        pw.Expanded(
                          child: pw.Column(
                            children: [
                              pw.Container(height: .8, color: line),
                              pw.SizedBox(height: 3),
                              txt('Authorized signature', 8.5, muted),
                            ],
                          ),
                        ),
                      ],
                    ),

                    pw.Spacer(),

                    // ── Footer ──
                    pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 8),
                      child: pw.Row(
                        children: [
                          pw.Expanded(
                            child: txt(
                              received
                                  ? 'Thank you for your payment.'
                                  : 'Payment recorded successfully.',
                              9.5,
                              muted,
                            ),
                          ),
                          if (companyPhone.isNotEmpty)
                            txt(companyPhone, 9.5, ink, bold: true),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            pw.Container(height: 5, color: accentColor),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}
