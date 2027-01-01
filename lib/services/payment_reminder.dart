import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Editable payment-reminder details saved per company (Settings → WhatsApp).
/// The ledger's "Send Reminder" builds the WhatsApp message + card from these.
class PaymentReminder {
  const PaymentReminder({
    this.bankName = '',
    this.accountNo = '',
    this.accountHolder = '',
    this.easypaisa = '',
    this.extraNote = '',
  });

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
      bankName: v('bankName'),
      accountNo: v('accountNo'),
      accountHolder: v('accountHolder'),
      easypaisa: v('easypaisa'),
      extraNote: v('extraNote'),
    );
  }

  Map<String, String> toJson() => {
    'bankName': bankName,
    'accountNo': accountNo,
    'accountHolder': accountHolder,
    'easypaisa': easypaisa,
    'extraNote': extraNote,
  };

  /// WhatsApp text — Vyapar-style reminder; empty lines are skipped.
  String message({required String amount, required String businessName}) {
    final lines = <String>[
      'Hi,',
      "It's a friendly reminder to you for paying $amount to me.",
    ];
    if (bankName.isNotEmpty) lines.add('BANK NAME: $bankName');
    if (accountNo.isNotEmpty) lines.add('Bank Account No: $accountNo');
    if (accountHolder.isNotEmpty) {
      lines.add("Account Holder's Name: $accountHolder");
    }
    if (easypaisa.isNotEmpty) lines.add('\nEasyPaisa Account: $easypaisa');
    lines.add('Thank you,');
    lines.add(businessName);
    if (extraNote.isNotEmpty) lines.add('\n$extraNote');
    return lines.join('\n');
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
    'January', 'February', 'March', 'April', 'May', 'June', 'July',
    'August', 'September', 'October', 'November', 'December',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

/// Vyapar-style payment-reminder card — business logo + name on a dark teal
/// header, big due amount, "Sent via BisonsTechs" at the bottom-right.
Future<Uint8List> buildPaymentReminderPdf({
  required String businessName,
  required String businessEmail,
  required num amount,
  pw.MemoryImage? logo,
  DateTime? date,
}) async {
  final theme = pw.ThemeData.withFont(
    base: pw.Font.ttf(
      await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
    ),
    bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Roboto-Bold.ttf')),
  );
  final doc = pw.Document(theme: theme, title: 'Payment reminder');

  pw.MemoryImage? bisonsLogo;
  try {
    bisonsLogo = pw.MemoryImage(
      (await rootBundle.load('assets/images/bisonstechs_logo.png'))
          .buffer
          .asUint8List(),
    );
  } catch (_) {}

  const teal = PdfColor.fromInt(0xFF0F6E63);
  const lightBlue = PdfColor.fromInt(0xFFE9F5FB);
  const blue = PdfColor.fromInt(0xFF1565C0);
  const orange = PdfColor.fromInt(0xFFE8862E);
  const muted = PdfColor.fromInt(0xFF5B6B78);

  doc.addPage(
    pw.Page(
      pageFormat: const PdfPageFormat(640, 400, marginAll: 0),
      build: (context) => pw.Container(
        width: 640,
        height: 400,
        color: lightBlue,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Container(
              color: teal,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 28,
                vertical: 14,
              ),
              child: pw.Row(
                children: [
                  pw.Container(
                    width: 46,
                    height: 46,
                    decoration: pw.BoxDecoration(
                      color: PdfColors.white,
                      shape: pw.BoxShape.circle,
                    ),
                    alignment: pw.Alignment.center,
                    child: logo != null
                        ? pw.ClipOval(
                            child: pw.Image(
                              logo,
                              width: 40,
                              height: 40,
                              fit: pw.BoxFit.contain,
                            ),
                          )
                        : pw.Text(
                            businessName.isEmpty
                                ? 'B'
                                : businessName[0].toUpperCase(),
                            style: pw.TextStyle(
                              fontSize: 20,
                              fontWeight: pw.FontWeight.bold,
                              color: teal,
                            ),
                          ),
                  ),
                  pw.SizedBox(width: 14),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          businessName.toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 17,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.white,
                          ),
                        ),
                        if (businessEmail.isNotEmpty) ...[
                          pw.SizedBox(height: 2),
                          pw.Text(
                            businessEmail,
                            style: const pw.TextStyle(
                              fontSize: 9.5,
                              color: PdfColor.fromInt(0xFFD7EAE6),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.Expanded(
              child: pw.Padding(
                padding: const pw.EdgeInsets.fromLTRB(32, 20, 32, 14),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Payment Reminder',
                      style: pw.TextStyle(
                        fontSize: 21,
                        fontWeight: pw.FontWeight.bold,
                        color: blue,
                      ),
                    ),
                    pw.SizedBox(height: 14),
                    pw.Text(
                      _money(amount),
                      style: pw.TextStyle(
                        fontSize: 28,
                        fontWeight: pw.FontWeight.bold,
                        color: orange,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Text(
                      'as of ${_date(date ?? DateTime.now())}',
                      style: const pw.TextStyle(fontSize: 11, color: muted),
                    ),
                  ],
                ),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(32, 0, 20, 12),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.end,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        'Sent via',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: muted,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      if (bisonsLogo != null)
                        pw.Image(
                          bisonsLogo,
                          height: 38,
                          fit: pw.BoxFit.contain,
                        )
                      else
                        pw.Text(
                          'BisonsTechs',
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: blue,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  return doc.save();
}
