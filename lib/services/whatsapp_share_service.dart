import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:url_launcher/url_launcher.dart';

class WhatsAppShareService {
  WhatsAppShareService._();
  static final WhatsAppShareService instance = WhatsAppShareService._();

  Future<bool> isEnabled() async {
    final pos = await PosDataService.instance.getPosSettings();
    return pos['enableWhatsApp'] == true;
  }

  Future<void> setEnabled(bool enabled) async {
    await PosDataService.instance.saveCompanySettings({'enableWhatsApp': enabled});
  }

  String companyName() {
    final user = AuthController.instance.currentUser ?? const {};
    final name = (user['organizationName'] ??
            user['companyName'] ??
            (user['company'] is Map ? (user['company'] as Map)['name'] : null) ??
            '')
        .toString()
        .trim();
    return name.isEmpty ? 'Bisonstechs POS' : name;
  }

  String normalizeNumber(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('00')) digits = digits.substring(2);
    if (digits.startsWith('0') && digits.length >= 10) {
      digits = '92${digits.substring(1)}';
    }
    return digits;
  }

  bool isValidNumber(String digits) =>
      RegExp(r'^[1-9]\d{6,14}$').hasMatch(digits);

  Future<void> openChat({
    required String phone,
    required String message,
  }) async {
    final digits = normalizeNumber(phone);
    if (phone.trim().isEmpty) {
      throw StateError('Enter a WhatsApp number');
    }
    if (!isValidNumber(digits)) {
      throw StateError('Enter a valid WhatsApp number');
    }
    if (message.trim().isEmpty) {
      throw StateError('WhatsApp message is empty');
    }
    final encoded = Uri.encodeComponent(message.trim());
    final appUri = Uri.parse('whatsapp://send?phone=$digits&text=$encoded');
    final webUri = Uri.parse('https://wa.me/$digits?text=$encoded');
    if (await canLaunchUrl(appUri)) {
      final ok = await launchUrl(appUri, mode: LaunchMode.externalApplication);
      if (ok) return;
    }
    final ok = await launchUrl(webUri, mode: LaunchMode.externalApplication);
    if (!ok) {
      throw StateError('Could not open WhatsApp');
    }
  }

  String saleMessage(List<Map<String, dynamic>> sales) {
    final company = companyName();
    if (sales.isEmpty) return '';
    if (sales.length == 1) {
      final sale = sales.first;
      final invoice =
          (sale['invoiceNumber'] ?? sale['orderNumber'] ?? sale['id'] ?? '')
              .toString();
      final customer =
          (sale['customerName'] ?? 'Customer').toString().trim().isEmpty
              ? 'Customer'
              : (sale['customerName'] ?? 'Customer').toString();
      final total = _num(sale['totalAmount'] ?? sale['grandTotal'] ?? sale['total'])
          .toStringAsFixed(2);
      final items = (sale['items'] is List ? sale['items'] as List : const [])
          .whereType<Map>()
          .map((item) {
            final name =
                (item['productName'] ?? item['name'] ?? 'Item').toString();
            final qty = _num(item['quantity'] ?? item['qty'] ?? 1);
            final price = _num(item['unitPrice'] ?? item['price']).toStringAsFixed(2);
            return '- $name x${qty.toStringAsFixed(qty % 1 == 0 ? 0 : 2)} @ PKR $price';
          })
          .join('\n');
      return 'Dear $customer,\nInvoice $invoice from $company.\n'
          '${items.isEmpty ? '' : '$items\n'}'
          'Total: PKR $total\nThank you.';
    }
    final lines = sales.map((sale) {
      final invoice =
          (sale['invoiceNumber'] ?? sale['orderNumber'] ?? sale['id'] ?? '')
              .toString();
      final customer =
          (sale['customerName'] ?? 'Walk-in').toString().trim().isEmpty
              ? 'Walk-in'
              : (sale['customerName'] ?? 'Walk-in').toString();
      final total = _num(sale['totalAmount'] ?? sale['grandTotal'] ?? sale['total'])
          .toStringAsFixed(2);
      return '$invoice · $customer · PKR $total';
    }).join('\n');
    final sum = sales.fold<double>(
      0,
      (n, sale) =>
          n + _num(sale['totalAmount'] ?? sale['grandTotal'] ?? sale['total']),
    );
    return '$company sales\n$lines\nTotal: PKR ${sum.toStringAsFixed(2)}';
  }

  double _num(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}') ?? 0;
  }
}
