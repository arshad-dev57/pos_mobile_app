import 'dart:io';
import 'package:bisonstechs_pos_mobile/services/payment_reminder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:bisonstechs_pos_mobile/services/party_statement.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = {
    'kind': 'customer',
    'company': 'Example Stationery',
    'currency': 'PKR',
    'opening': 500,
    'party': {'name': 'Example Customer', 'phone': '0300 0000000'},
    'checked': '2026-12-28T10:00:00',
    'rows': [
      {
        'date': '2026-12-01T10:00:00',
        'debit': 12000,
        'credit': 0,
        'label': 'POS invoice',
        'reference': 'INV-1',
      },
      {
        'date': '2026-12-02T23:59:00',
        'debit': 0,
        'credit': 2000,
        'label': 'Receipt',
        'reference': 'INV-1',
      },
      {
        'date': '2026-12-03T10:00:00',
        'debit': 0,
        'credit': 1000,
        'label': 'Sales return',
        'reference': 'RET-1',
      },
    ],
  };
  test('Opening rolls forward and end day includes evening receipts', () {
    final s = PartyStatement(
      data,
      start: DateTime(2026, 12, 2),
      end: DateTime(2026, 12, 2),
    );
    expect(s.opening, 12500);
    expect(s.rows.single['balance'], 10500);
    expect(s.closing, 10500);
  });
  test(
    'Reminder card renders and optional template fields stay optional',
    () async {
      final reminder = PaymentReminder.fromSettings({
        'paymentReminder': {
          'bankName': 'Example Bank',
          'message': '{party} owes {amount}.\n{paymentDetails}\n{note}',
        },
      });
      expect(
        reminder.message(
          amount: 'Rs 100',
          businessName: 'Shop',
          party: 'Example Customer',
        ),
        'Example Customer owes Rs 100.\nBank: Example Bank',
      );
      final bytes = await buildPaymentReminderPdf(
        businessName: 'UNICS PRODUCTS',
        businessEmail: 'info@unicsproducts.com',
        partyName: 'Sample Customer',
        amount: 1250000,
        date: DateTime(2027, 1, 2),
      );
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
      const file = String.fromEnvironment('REMINDER_PDF_OUTPUT');
      if (file.isNotEmpty) await File(file).writeAsBytes(bytes);
    },
  );

  test('Supplier credits increase payable and debits reduce it', () {
    final s = PartyStatement({
      ...data,
      'kind': 'supplier',
      'opening': 0,
      'rows': [
        {'date': '2026-12-01', 'debit': 0, 'credit': 9000},
        {'date': '2026-12-02', 'debit': 1500, 'credit': 0},
      ],
    });
    expect(s.closing, 7500);
  });
  test('Long statement paginates as a PDF', () async {
    final rows = [for (var i = 0; i < 45; i++) ...(data['rows'] as List)];
    final bytes = await PartyStatement({...data, 'rows': rows}).pdf();
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(5000));
  });
}
