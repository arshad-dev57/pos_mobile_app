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

/// Professional payment voucher: business header band, voucher meta, party
/// block, detail grid, cheque-style amount strip with amount in words.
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
}) async {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    ),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );
  final doc = pw.Document(
    theme: theme,
    title: received ? 'Payment In receipt' : 'Payment Out receipt',
  );

  pw.MemoryImage? bisonsLogo;
  try {
    bisonsLogo = pw.MemoryImage(
      (await rootBundle.load('assets/images/bisonstechs_logo.png'))
          .buffer
          .asUint8List(),
    );
  } catch (_) {}

  const teal = PdfColor.fromInt(0xFF0F6E63);
  const red = PdfColor.fromInt(0xFFC0392B);
  const ink = PdfColor.fromInt(0xFF1D2B36);
  const muted = PdfColor.fromInt(0xFF5B6B78);
  const line = PdfColor.fromInt(0xFFDDE5EC);
  const soft = PdfColor.fromInt(0xFFF4F7FA);
  const accent = PdfColor.fromInt(0xFF146BB5);
  final accentColor = received ? teal : red;

  String dateText() {
    const months = [
      'January', 'February', 'March', 'April', 'May', 'June', 'July',
      'August', 'September', 'October', 'November', 'December',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  pw.Widget meta(String label, String value) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            label.toUpperCase(),
            style: pw.TextStyle(
              fontSize: 7.5,
              letterSpacing: 0.8,
              fontWeight: pw.FontWeight.bold,
              color: muted,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: ink,
            ),
          ),
        ],
      );

  pw.Widget badge() => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: pw.BoxDecoration(
          color: accentColor,
          borderRadius: pw.BorderRadius.circular(20),
        ),
        child: pw.Text(
          received ? 'RECEIVED' : 'PAID',
          style: pw.TextStyle(
            fontSize: 9,
            letterSpacing: 1.2,
            fontWeight: pw.FontWeight.bold,
            color: PdfColors.white,
          ),
        ),
      );

  doc.addPage(
    pw.Page(
      pageFormat: const PdfPageFormat(480, 500, marginAll: 0),
      build: (context) => pw.Container(
        width: 480,
        color: PdfColors.white,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            // ── Header band ──
            pw.Container(
              color: ink,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 26,
                vertical: 16,
              ),
              child: pw.Row(
                children: [
                  pw.Container(
                    width: 44,
                    height: 44,
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.white,
                      shape: pw.BoxShape.circle,
                    ),
                    alignment: pw.Alignment.center,
                    child: logo != null
                        ? pw.ClipOval(
                            child: pw.Image(
                              logo,
                              width: 38,
                              height: 38,
                              fit: pw.BoxFit.contain,
                            ),
                          )
                        : pw.Text(
                            businessName.isEmpty
                                ? 'B'
                                : businessName[0].toUpperCase(),
                            style: pw.TextStyle(
                              fontSize: 18,
                              fontWeight: pw.FontWeight.bold,
                              color: accent,
                            ),
                          ),
                  ),
                  pw.SizedBox(width: 12),
                  pw.Expanded(
                    child: pw.Text(
                      businessName.toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 15.5,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.white,
                      ),
                    ),
                  ),
                  pw.Text(
                    received ? 'PAYMENT RECEIPT' : 'PAYMENT VOUCHER',
                    style: pw.TextStyle(
                      fontSize: 10.5,
                      letterSpacing: 1.4,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFFB9C7D2),
                    ),
                  ),
                ],
              ),
            ),

            // ── Title row: voucher no + status ──
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(26, 18, 26, 0),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          received ? 'Payment In' : 'Payment Out',
                          style: pw.TextStyle(
                            fontSize: 20,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          'Voucher $voucher  ·  ${dateText()}',
                          style: const pw.TextStyle(
                            fontSize: 10.5,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  badge(),
                ],
              ),
            ),

            // ── Party block ──
            pw.Container(
              margin: const pw.EdgeInsets.fromLTRB(26, 16, 26, 0),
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
                    width: 30,
                    height: 30,
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      shape: pw.BoxShape.circle,
                      border: pw.Border.all(color: line),
                    ),
                    alignment: pw.Alignment.center,
                    child: pw.Text(
                      partyName.isEmpty ? 'P' : partyName[0].toUpperCase(),
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 10),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          received ? 'RECEIVED FROM' : 'PAID TO',
                          style: pw.TextStyle(
                            fontSize: 7.5,
                            letterSpacing: 0.8,
                            fontWeight: pw.FontWeight.bold,
                            color: muted,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          partyName,
                          style: pw.TextStyle(
                            fontSize: 13,
                            fontWeight: pw.FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ── Detail grid ──
            pw.Container(
              margin: const pw.EdgeInsets.fromLTRB(26, 12, 26, 0),
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: line),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Expanded(child: meta('Reference', voucher)),
                  pw.Expanded(child: meta('Payment method', method)),
                  pw.Expanded(
                    child: meta(
                      balanceCents != null
                          ? (received
                              ? 'Balance receivable'
                              : 'Balance payable')
                          : 'Date',
                      balanceCents != null
                          ? 'Rs ${ledgerMoney(balanceCents.abs())}'
                          : dateText(),
                    ),
                  ),
                ],
              ),
            ),

            // ── Amount strip (cheque style) ──
            pw.Container(
              margin: const pw.EdgeInsets.fromLTRB(26, 12, 26, 0),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: accentColor, width: 1.2),
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromInt(
                        received ? 0xFFE8F4F2 : 0xFFFAEDEB,
                      ),
                      borderRadius: const pw.BorderRadius.vertical(
                        top: pw.Radius.circular(7),
                      ),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Expanded(
                          child: pw.Text(
                            received ? 'AMOUNT RECEIVED' : 'AMOUNT PAID',
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              letterSpacing: 1,
                              fontWeight: pw.FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                        ),
                        pw.Text(
                          'Rs ${ledgerMoney(amountCents)}',
                          style: pw.TextStyle(
                            fontSize: 19,
                            fontWeight: pw.FontWeight.bold,
                            color: accentColor,
                          ),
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
                    child: pw.Text(
                      'IN WORDS  ·  ${invoiceAmountWords(amountCents / 100)}',
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: muted,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (note.trim().isNotEmpty)
              pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(26, 10, 26, 0),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'NOTE',
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        letterSpacing: 0.8,
                        fontWeight: pw.FontWeight.bold,
                        color: muted,
                      ),
                    ),
                    pw.SizedBox(width: 8),
                    pw.Expanded(
                      child: pw.Text(
                        note.trim(),
                        style: const pw.TextStyle(
                          fontSize: 10,
                          color: ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            pw.Spacer(),

            // ── Footer ──
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(26, 0, 26, 8),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      received
                          ? 'Thank you for your payment.'
                          : 'Payment recorded successfully.',
                      style: const pw.TextStyle(
                        fontSize: 9.5,
                        color: muted,
                      ),
                    ),
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        'SENT VIA',
                        style: pw.TextStyle(
                          fontSize: 7,
                          letterSpacing: 0.8,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      if (bisonsLogo != null)
                        pw.Image(bisonsLogo, height: 20, fit: pw.BoxFit.contain)
                      else
                        pw.Text(
                          'BisonsTechs',
                          style: pw.TextStyle(
                            fontSize: 10,
                            fontWeight: pw.FontWeight.bold,
                            color: accent,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            pw.Container(height: 6, color: accentColor),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}
