import 'invoice_share_service.dart';
import 'sale_pdf_document.dart';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../controllers/auth_controller.dart';
import '../widgets/pos_image.dart';
import 'pos_data_service.dart';

/// Receipt template matching `accounting-desktop/src/renderer/management-receipt-editor.js`
/// and `/api/pos/receipt-settings`.
class ReceiptTemplate {
  String storeName;
  String storeAddress;
  String phone;
  String email;
  String website;
  String taxId;
  String storeLogo;
  String receiptHeader;
  String copyLabel;
  String receiptFooter;
  String receiptReturnPolicy;
  String receiptNotes;
  String servedByPrefix;
  String poweredBy;
  int thermalPaperWidthMm; // 58 or 80

  bool showLogo;
  bool showAddress;
  bool showPhone;
  bool showEmail;
  bool showWebsite;
  bool showTaxId;
  bool showBarcode;
  bool showSku;
  bool showCashier;
  bool showTerminal;
  bool showLoyalty;

  ReceiptTemplate({
    this.storeName = '',
    this.storeAddress = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.taxId = '',
    this.storeLogo = '',
    this.receiptHeader = 'Thank you for shopping!',
    this.copyLabel = '',
    this.receiptFooter = 'No exchange without receipt.',
    this.receiptReturnPolicy = '',
    this.receiptNotes = '',
    this.servedByPrefix = 'Served by:',
    this.poweredBy = 'Powered by Bisonstechs POS',
    this.thermalPaperWidthMm = 80,
    this.showLogo = true,
    this.showAddress = true,
    this.showPhone = true,
    this.showEmail = false,
    this.showWebsite = false,
    this.showTaxId = false,
    this.showBarcode = true,
    this.showSku = false,
    this.showCashier = true,
    this.showTerminal = true,
    this.showLoyalty = false,
  });

  /// Defaults aligned with accounting-desktop `DEFAULT_RECEIPT_TEMPLATE`.
  factory ReceiptTemplate.defaults() => ReceiptTemplate(
        receiptHeader: 'TAX INVOICE / SALES RECEIPT',
        receiptFooter:
            'Thank you for shopping with us! Please visit again.',
        receiptReturnPolicy:
            'Returns accepted within 7 days with this original receipt. Opened, used or clearance items are non-refundable. Please inspect goods before leaving the store.',
        receiptNotes:
            'This is a computer-generated receipt and is valid without a signature. Please retain this copy for warranty, returns and accounting records.',
        copyLabel: 'ORIGINAL CUSTOMER COPY',
        servedByPrefix: 'You were served by',
        poweredBy: 'Powered by BisonTechs POS',
        showEmail: true,
        showWebsite: true,
        showTaxId: true,
        showSku: true,
        showLoyalty: true,
      );

  factory ReceiptTemplate.fromMap(Map<String, dynamic>? raw) {
    if (raw == null) return ReceiptTemplate.defaults();
    final base = ReceiptTemplate.defaults();
    bool b(String k, bool def) => raw[k] is bool ? raw[k] as bool : def;
    String s(String k, [String def = '']) => (raw[k] ?? def).toString();
    final widthRaw = int.tryParse('${raw['thermalPaperWidthMm'] ?? 80}') ?? 80;

    return ReceiptTemplate(
      storeName: s('storeName'),
      storeAddress: s('storeAddress'),
      phone: s('phone'),
      email: s('email'),
      website: s('website'),
      taxId: s('taxId'),
      storeLogo: s('storeLogo'),
      receiptHeader: s('receiptHeader', base.receiptHeader),
      copyLabel: s('copyLabel', base.copyLabel),
      receiptFooter: s(
        'receiptFooter',
        s('footerText', base.receiptFooter),
      ),
      receiptReturnPolicy:
          s('receiptReturnPolicy', base.receiptReturnPolicy),
      receiptNotes: s('receiptNotes', base.receiptNotes),
      servedByPrefix: s('servedByPrefix', base.servedByPrefix),
      poweredBy: s('poweredBy', base.poweredBy),
      thermalPaperWidthMm: widthRaw == 58 ? 58 : 80,
      showLogo: b('showLogo', base.showLogo),
      showAddress: b('showAddress', base.showAddress),
      showPhone: b('showPhone', base.showPhone),
      showEmail: b('showEmail', base.showEmail),
      showWebsite: b('showWebsite', base.showWebsite),
      showTaxId: b('showTaxId', base.showTaxId),
      showBarcode: b('showBarcode', base.showBarcode),
      showSku: b('showSku', base.showSku),
      showCashier: b('showCashier', base.showCashier),
      showTerminal: b('showTerminal', base.showTerminal),
      showLoyalty: b('showLoyalty', base.showLoyalty),
    );
  }

  Map<String, dynamic> toMap() => {
        'storeName': storeName,
        'storeAddress': storeAddress,
        'phone': phone,
        'email': email,
        'website': website,
        'taxId': taxId,
        'storeLogo': storeLogo,
        'receiptHeader': receiptHeader,
        'copyLabel': copyLabel,
        'receiptFooter': receiptFooter,
        'receiptReturnPolicy': receiptReturnPolicy,
        'receiptNotes': receiptNotes,
        'servedByPrefix': servedByPrefix,
        'poweredBy': poweredBy,
        'thermalPaperWidthMm': thermalPaperWidthMm == 58 ? 58 : 80,
        'showLogo': showLogo,
        'showAddress': showAddress,
        'showPhone': showPhone,
        'showEmail': showEmail,
        'showWebsite': showWebsite,
        'showTaxId': showTaxId,
        'showBarcode': showBarcode,
        'showSku': showSku,
        'showCashier': showCashier,
        'showTerminal': showTerminal,
        'showLoyalty': showLoyalty,
      };

  ReceiptTemplate resolvedWithCompany([Map<String, dynamic>? user]) {
    final u = user ?? AuthController.instance.currentUser;
    final comp =
        u?['company'] is Map ? Map<String, dynamic>.from(u!['company'] as Map) : const <String, dynamic>{};
    final biz = u?['businessDetails'] is Map
        ? Map<String, dynamic>.from(u!['businessDetails'] as Map)
        : const <String, dynamic>{};

    String pick(String val, List<dynamic> fallbacks) {
      if (val.trim().isNotEmpty) return val.trim();
      for (final f in fallbacks) {
        final str = (f ?? '').toString().trim();
        if (str.isNotEmpty) return str;
      }
      return '';
    }

    return ReceiptTemplate(
      storeName: pick(storeName, [
        comp['name'],
        u?['organizationName'],
        biz['companyName'],
        'Bisonstechs Store',
      ]),
      storeAddress: pick(storeAddress, [comp['address'], biz['address']]),
      phone: pick(phone, [comp['phone'], biz['phone']]),
      email: pick(email, [comp['email'], biz['email']]),
      website: pick(website, [comp['website'], biz['website']]),
      taxId: pick(taxId, [comp['ntn'], comp['taxId'], biz['ntn']]),
      storeLogo: pick(storeLogo, [comp['logo'], biz['logo']]),
      receiptHeader: receiptHeader,
      copyLabel: copyLabel,
      receiptFooter: receiptFooter,
      receiptReturnPolicy: receiptReturnPolicy,
      receiptNotes: receiptNotes,
      servedByPrefix: servedByPrefix,
      poweredBy: poweredBy,
      thermalPaperWidthMm: thermalPaperWidthMm,
      showLogo: showLogo,
      showAddress: showAddress,
      showPhone: showPhone,
      showEmail: showEmail,
      showWebsite: showWebsite,
      showTaxId: showTaxId,
      showBarcode: showBarcode,
      showSku: showSku,
      showCashier: showCashier,
      showTerminal: showTerminal,
      showLoyalty: showLoyalty,
    );
  }
}

class ReceiptLineItem {
  final String description;
  String get printLabel => description.trim().isEmpty ? name : '$name\n${description.trim()}';
  final String unitName;
  final String name;
  final String sku;
  final double qty;
  final double unitPrice;
  final double total;
  final String categoryId;
  final String categoryName;

  const ReceiptLineItem({
    this.description='',
    this.unitName='Pcs',
    required this.name,
    this.sku = '',
    required this.qty,
    required this.unitPrice,
    required this.total,
    this.categoryId = '',
    this.categoryName = '',
  });
}

class ReceiptSaleData {
  final String customerPhone;
  final Map<String,dynamic> invoiceDetails;
  static Map<String,dynamic> detailsFrom(Map sale){
    final device=sale['deviceInfo'];
    final raw=sale['invoiceDetails']??(device is Map?device['invoiceDetails']:null);
    return raw is Map?Map<String,dynamic>.from(raw):{};
  }
  // Only meaningful rows: a disabled rule or a zeroed wallet must not print
  // "Points earned: 0 / Points balance: 0" on every customer invoice.
  Map<String, num> get loyaltySummary {
    final earned = invoiceDetails['earnedPoints'];
    final balance = invoiceDetails['availablePoints'];
    return {
      if (earned is num && earned > 0) 'Points earned': earned,
      if (balance is num && (balance > 0 || (earned is num && earned > 0)))
        'Points balance': balance,
    };
  }

  final String invoiceNumber;
  final DateTime createdAt;
  final String customerName;
  final String cashierName;
  final String terminalName;
  final String paymentMethod;
  final Map<String,double> charges;
  final String note;
  static Map<String,double> chargesFrom(Map sale) {
    final info=sale['deviceInfo'];
    final raw=sale['additionalCharges']??(info is Map?info['additionalCharges']:null);
    if(raw is! Map)return {};
    return {
      for(final key in ['shipping','packaging','adjustment'])
        if(raw[key] is num) key:(raw[key] as num).toDouble(),
    };
  }
  final double subtotal;
  final double discount;
  final double tax;
  final double total;
  final double amountPaid;
  final double change;
  final int loyaltyPoints;
  final List<ReceiptLineItem> items;

  const ReceiptSaleData({
    this.customerPhone='',
    this.invoiceDetails=const {},
    required this.invoiceNumber,
    required this.createdAt,
    this.customerName = 'Walk-in Customer',
    this.cashierName = 'Cashier',
    this.terminalName = 'Main Counter',
    this.paymentMethod = 'Cash',
    required this.subtotal,
    this.charges=const {},
    this.note='',
    this.discount = 0,
    this.tax = 0,
    required this.total,
    required this.amountPaid,
    this.change = 0,
    this.loyaltyPoints = 0,
    required this.items,
  });

  factory ReceiptSaleData.sample() => ReceiptSaleData(
        invoiceNumber: 'INV-2041',
        createdAt: DateTime.now(),
        customerName: 'Walk-in Customer',
        cashierName: 'Arshad Nasir',
        terminalName: 'Main Counter',
        paymentMethod: 'Cash',
        subtotal: 1930,
        discount: 0,
        tax: 347.40,
        total: 2277.40,
        amountPaid: 2500,
        change: 222.60,
        loyaltyPoints: 22,
        invoiceDetails: const {'earnedPoints': 2, 'availablePoints': 22},
        items: const [
          ReceiptLineItem(
            name: 'Tapal Danedar 900g',
            sku: 'SKU-101',
            qty: 1,
            unitPrice: 1450,
            total: 1450,
          ),
          ReceiptLineItem(
            name: 'Coca-Cola 1.5L',
            sku: 'SKU-205',
            qty: 2,
            unitPrice: 190,
            total: 380,
          ),
          ReceiptLineItem(
            name: 'Lays Classic 60g',
            sku: 'SKU-312',
            qty: 1,
            unitPrice: 100,
            total: 100,
          ),
        ],
      );
}

/// Live preview / thermal receipt paper widget used in POS Admin & Checkout.
class PosReceiptPaper extends StatelessWidget {
  final ReceiptTemplate template;
  final ReceiptSaleData sale;

  const PosReceiptPaper({
    super.key,
    required this.template,
    required this.sale,
  });

  String _num(double v) => v.toStringAsFixed(2);
  String _qty(double v) =>
      v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final t = template.resolvedWithCompany();
    final paperWidth = t.thermalPaperWidthMm == 58 ? 250.0 : 310.0;
    final dt = sale.createdAt;
    final dateStr =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    return Center(
      child: Container(
        width: paperWidth,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t.showLogo) ...[
              if (t.storeLogo.isNotEmpty)
                SizedBox(
                  height: 48,
                  width: 120,
                  child: PosImageView(
                    source: t.storeLogo,
                    fit: BoxFit.contain,
                    fallback: const Icon(Icons.store_rounded, size: 32),
                  ),
                )
              else
                const Icon(Icons.store_rounded, size: 32),
              const SizedBox(height: 6),
            ],
            if (t.copyLabel.trim().isNotEmpty) ...[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  t.copyLabel.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              const SizedBox(height: 4),
            ],
            Text(
              t.storeName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
            ),
            if (t.showAddress && t.storeAddress.isNotEmpty)
              Text(
                t.storeAddress,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
              ),
            if (t.showPhone && t.phone.isNotEmpty)
              Text(
                'Tel: ${t.phone}',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
              ),
            if (t.showEmail && t.email.isNotEmpty)
              Text(
                t.email,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
              ),
            if (t.showWebsite && t.website.isNotEmpty)
              Text(
                t.website,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
              ),
            if (t.showTaxId && t.taxId.isNotEmpty)
              Text(
                'Tax ID: ${t.taxId}',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF6B7280)),
              ),
            if (t.receiptHeader.trim().isNotEmpty) ...[
              const Divider(height: 16),
              Text(
                t.receiptHeader,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const Divider(height: 16),
            _metaRow('Invoice', '#${sale.invoiceNumber}'),
            _metaRow('Date', dateStr),
            _metaRow('Customer', '${sale.invoiceDetails['billingName'] ?? sale.customerName}'),
            if('${sale.invoiceDetails['billingNumber'] ?? ''}'.isNotEmpty) _metaRow('Phone','${sale.invoiceDetails['billingNumber']}'),
            const Divider(height: 14),
            for (final item in sale.items) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item.printLabel} x${_qty(item.qty)} ${item.unitName}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (t.showSku && item.sku.isNotEmpty)
                          Text(
                            item.sku,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: Color(0xFF6B7280),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _num(item.total),
                    style: const TextStyle(fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 3),
            ],
            const Divider(height: 14),
            _metaRow('Subtotal', _num(sale.subtotal)),
            if (sale.discount > 0)
              _metaRow('Discount', '-${_num(sale.discount)}'),
            if (sale.tax > 0) _metaRow('Tax', _num(sale.tax)),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'TOTAL',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
                Text(
                  'PKR ${_num(sale.total)}',
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _metaRow('Paid (${sale.paymentMethod})', _num(sale.amountPaid)),
            if (t.showLoyalty)
              for (final e in sale.loyaltySummary.entries) _metaRow(e.key, e.value.toString()),
            if (sale.change > 0) _metaRow('Change', _num(sale.change)),
            if (t.showCashier || t.showTerminal) ...[
              const Divider(height: 16),
              if (t.showCashier)
                Text(
                  '${t.servedByPrefix} ${sale.cashierName}'.trim(),
                  style:
                      const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
                ),
              if (t.showTerminal)
                Text(
                  'Terminal: ${sale.terminalName}',
                  style:
                      const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
                ),
            ],
            if (t.showBarcode) ...[
              const SizedBox(height: 8),
              Container(
                height: 22,
                width: 130,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '#${sale.invoiceNumber}',
                style: const TextStyle(fontSize: 9.5, fontFamily: 'monospace'),
              ),
            ],
            if (t.receiptFooter.trim().isNotEmpty) ...[
              const Divider(height: 16),
              Text(
                t.receiptFooter,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 10.5, color: Color(0xFF4B5563)),
              ),
            ],
            if (t.receiptReturnPolicy.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                t.receiptReturnPolicy,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9.5, color: Color(0xFF6B7280)),
              ),
            ],
            if (t.receiptNotes.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                t.receiptNotes,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9.5, color: Color(0xFF6B7280)),
              ),
            ],
            if (t.poweredBy.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                t.poweredBy,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 9, color: Color(0xFF9CA3AF)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _metaRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style:
                  const TextStyle(fontSize: 10.5, color: Color(0xFF4B5563))),
          Text(value, style: const TextStyle(fontSize: 10.5)),
        ],
      ),
    );
  }
}

class ReceiptService {
  ReceiptService._();
  static final ReceiptService instance = ReceiptService._();

  /// Loads the saved POS Admin template (local-first). Use [forceRefresh]
  /// only when syncing from cloud.
  Future<ReceiptTemplate> loadTemplate({bool forceRefresh = false}) async {
    final map = await PosDataService.instance.getReceiptSettings(
      forceRefresh: forceRefresh,
    );
    return ReceiptTemplate.fromMap(map).resolvedWithCompany();
  }

  Future<Uint8List> buildThermalPdfBytes({
    required ReceiptSaleData sale,
    required ReceiptTemplate template,
  }) async {
    final t = template.resolvedWithCompany();
    final widthMm = t.thermalPaperWidthMm == 58 ? 58.0 : 80.0;
    final pageFormat = PdfPageFormat(
      widthMm * PdfPageFormat.mm,
      double.infinity,
      marginAll: 4 * PdfPageFormat.mm,
    );

    pw.MemoryImage? logoImg;
    if (t.showLogo && t.storeLogo.isNotEmpty) {
      try {
        final resolved = PosImageHelper.resolveSource(t.storeLogo);
        if (resolved.startsWith('data:image/')) {
          final bytes = PosImageHelper.decodeDataUri(resolved);
          if (bytes != null) logoImg = pw.MemoryImage(bytes);
        } else if (!resolved.startsWith('http') && File(resolved).existsSync()) {
          logoImg = pw.MemoryImage(await File(resolved).readAsBytes());
        }
      } catch (_) {
        // ignore logo decode failure
      }
    }

    String numStr(double v) => v.toStringAsFixed(2);
    String qtyStr(double v) =>
        v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    final dt = sale.createdAt;
    final dateStr =
        '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

    pw.Widget kv(String k, String v, {bool bold = false, double size = 8}) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 1),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                k,
                style: pw.TextStyle(
                  fontSize: size,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
              pw.Text(
                v,
                style: pw.TextStyle(
                  fontSize: size,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                ),
              ),
            ],
          ),
        );

    final doc = await salePdfDocument();
    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            if (logoImg != null) ...[
              pw.Image(logoImg, height: 32, fit: pw.BoxFit.contain),
              pw.SizedBox(height: 4),
            ],
            if (t.copyLabel.trim().isNotEmpty)
              pw.Text(
                t.copyLabel.toUpperCase(),
                style:
                    pw.TextStyle(fontSize: 7.5, fontWeight: pw.FontWeight.bold),
              ),
            pw.Text(
              t.storeName,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 10.5, fontWeight: pw.FontWeight.bold),
            ),
            if (t.showAddress && t.storeAddress.isNotEmpty)
              pw.Text(t.storeAddress,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7.5)),
            if (t.showPhone && t.phone.isNotEmpty)
              pw.Text('Tel: ${t.phone}',
                  style: const pw.TextStyle(fontSize: 7.5)),
            if (t.showEmail && t.email.isNotEmpty)
              pw.Text(t.email, style: const pw.TextStyle(fontSize: 7.5)),
            if (t.showWebsite && t.website.isNotEmpty)
              pw.Text(t.website, style: const pw.TextStyle(fontSize: 7.5)),
            if (t.showTaxId && t.taxId.isNotEmpty)
              pw.Text('Tax ID: ${t.taxId}',
                  style: const pw.TextStyle(fontSize: 7.5)),
            if (t.receiptHeader.trim().isNotEmpty) ...[
              pw.Divider(thickness: 0.5),
              pw.Text(
                t.receiptHeader,
                textAlign: pw.TextAlign.center,
                style:
                    pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
              ),
            ],
            pw.Divider(thickness: 0.5),
            kv('Invoice', '#${sale.invoiceNumber}'),
            kv('Date', dateStr),
            kv('Customer', '${sale.invoiceDetails['billingName'] ?? sale.customerName}'),
            if('${sale.invoiceDetails['billingNumber'] ?? ''}'.isNotEmpty) kv('Phone','${sale.invoiceDetails['billingNumber']}'),
            pw.Divider(thickness: 0.5),
            for (final item in sale.items) ...[
              pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          '${item.printLabel} x${qtyStr(item.qty)} ${item.unitName}',
                          style: const pw.TextStyle(fontSize: 8),
                        ),
                        if (t.showSku && item.sku.isNotEmpty)
                          pw.Text(item.sku,
                              style: const pw.TextStyle(fontSize: 6.5)),
                      ],
                    ),
                  ),
                  pw.SizedBox(width: 4),
                  pw.Text(numStr(item.total),
                      style: const pw.TextStyle(fontSize: 8)),
                ],
              ),
              pw.SizedBox(height: 2),
            ],
            pw.Divider(thickness: 0.5),
            kv('Subtotal', numStr(sale.subtotal)),
            if (sale.discount > 0) kv('Discount', '-${numStr(sale.discount)}'),
            if (sale.tax > 0) kv('Tax', numStr(sale.tax)),
            kv('TOTAL', 'PKR ${numStr(sale.total)}', bold: true, size: 9.5),
            kv('Paid (${sale.paymentMethod})', numStr(sale.amountPaid)),
            if (t.showLoyalty)
              for (final e in sale.loyaltySummary.entries) kv(e.key, e.value.toString()),
            if (sale.change > 0) kv('Change', numStr(sale.change)),
            if (t.showCashier || t.showTerminal) ...[
              pw.Divider(thickness: 0.5),
              if (t.showCashier)
                pw.Text('${t.servedByPrefix} ${sale.cashierName}'.trim(),
                    style: const pw.TextStyle(fontSize: 7.5)),
              if (t.showTerminal)
                pw.Text('Terminal: ${sale.terminalName}',
                    style: const pw.TextStyle(fontSize: 7.5)),
            ],
            if (t.showBarcode) ...[
              pw.SizedBox(height: 5),
              pw.BarcodeWidget(
                barcode: pw.Barcode.code128(),
                data: sale.invoiceNumber,
                width: 110,
                height: 24,
                drawText: true,
                textStyle: const pw.TextStyle(fontSize: 7),
              ),
            ],
            if (t.receiptFooter.trim().isNotEmpty) ...[
              pw.Divider(thickness: 0.5),
              pw.Text(t.receiptFooter,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7.5)),
            ],
            if (t.receiptReturnPolicy.trim().isNotEmpty)
              pw.Text(t.receiptReturnPolicy,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7)),
            if (t.receiptNotes.trim().isNotEmpty)
              pw.Text(t.receiptNotes,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7)),
            if (t.poweredBy.trim().isNotEmpty) ...[
              pw.SizedBox(height: 4),
              pw.Text(t.poweredBy,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 6.5)),
            ],
          ],
        ),
      ),
    );
    return doc.save();
  }

  /// Opens the OS thermal / AirPrint / PDF print dialog for the receipt.
  Future<void> printThermalReceipt({
    required ReceiptSaleData sale,
    ReceiptTemplate? template,
  }) async {
    final t = template ?? await loadTemplate();
    final bytes = await buildThermalPdfBytes(sale: sale, template: t);
    final widthMm = t.thermalPaperWidthMm == 58 ? 58.0 : 80.0;
    await Printing.layoutPdf(
      name: InvoiceShareService.partyFilename(sale.customerName),
      format: PdfPageFormat(
        widthMm * PdfPageFormat.mm,
        double.infinity,
        marginAll: 4 * PdfPageFormat.mm,
      ),
      onLayout: (_) async => bytes,
    );
  }

  Future<void> shareThermalPdf({
    required ReceiptSaleData sale,
    ReceiptTemplate? template,
  }) async {
    final t = template ?? await loadTemplate();
    final bytes = await buildThermalPdfBytes(sale: sale, template: t);
    await Printing.sharePdf(
      bytes: bytes,
      filename: InvoiceShareService.partyFilename(sale.customerName),
    );
  }

  Future<Uint8List> buildThermalTokenPdfBytes({
    required String tokenNumber,
    required ReceiptSaleData sale,
    required Map<String, dynamic> tokenSettings,
    ReceiptTemplate? template,
    bool kitchenCopy = false,
    String categoryLabel = '',
  }) async {
    final t = (template ?? await loadTemplate()).resolvedWithCompany();
    final paperMm =
        int.tryParse('${tokenSettings['paperWidthMm'] ?? t.thermalPaperWidthMm}') ??
            t.thermalPaperWidthMm;
    final widthMm = paperMm == 58 ? 58.0 : 80.0;
    final pageFormat = PdfPageFormat(
      widthMm * PdfPageFormat.mm,
      double.infinity,
      marginAll: 3 * PdfPageFormat.mm,
    );

    final header = kitchenCopy
        ? (tokenSettings['headerKitchen'] ?? 'KITCHEN TOKEN / KOT').toString()
        : (tokenSettings['headerCustomer'] ?? 'TOKEN').toString();
    final footer =
        (tokenSettings['footerText'] ?? '').toString().trim();
    final cat = categoryLabel.trim();

    final dt = sale.createdAt;
    final dateStr =
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    String qtyStr(double v) =>
        v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
    String money(double v) => v.toStringAsFixed(0);
    final groupTotal = sale.items.fold<double>(0, (s, i) => s + i.total);

    final doc = await salePdfDocument();
    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: [
            pw.Text(
              t.storeName,
              textAlign: pw.TextAlign.center,
              style:
                  pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              header.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style:
                  pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
            ),
            if (cat.isNotEmpty) ...[
              pw.SizedBox(height: 2),
              pw.Text(
                cat.toUpperCase(),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                    fontSize: 10, fontWeight: pw.FontWeight.bold),
              ),
            ],
            pw.SizedBox(height: 4),
            pw.Text(
              tokenNumber,
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                  fontSize: 26, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              dateStr,
              textAlign: pw.TextAlign.center,
              style: const pw.TextStyle(fontSize: 7),
            ),
            pw.Divider(thickness: 0.6),
            // Short item lines: name · qty · price
            pw.Row(
              children: [
                pw.Expanded(
                  flex: 5,
                  child: pw.Text('Item',
                      style: pw.TextStyle(
                          fontSize: 7, fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(
                  width: 28,
                  child: pw.Text('Qty',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          fontSize: 7, fontWeight: pw.FontWeight.bold)),
                ),
                pw.SizedBox(
                  width: 42,
                  child: pw.Text('Price',
                      textAlign: pw.TextAlign.right,
                      style: pw.TextStyle(
                          fontSize: 7, fontWeight: pw.FontWeight.bold)),
                ),
              ],
            ),
            pw.SizedBox(height: 2),
            for (final item in sale.items)
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      flex: 5,
                      child: pw.Text(
                        item.printLabel,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.SizedBox(
                      width: 28,
                      child: pw.Text(
                        qtyStr(item.qty),
                        textAlign: pw.TextAlign.center,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                    pw.SizedBox(
                      width: 42,
                      child: pw.Text(
                        money(item.total),
                        textAlign: pw.TextAlign.right,
                        style: const pw.TextStyle(fontSize: 8),
                      ),
                    ),
                  ],
                ),
              ),
            pw.Divider(thickness: 0.6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('TOTAL',
                    style: pw.TextStyle(
                        fontSize: 9, fontWeight: pw.FontWeight.bold)),
                pw.Text(
                  money(groupTotal > 0 ? groupTotal : sale.total),
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
            if (footer.isNotEmpty) ...[
              pw.SizedBox(height: 4),
              pw.Text(footer,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 7)),
            ],
          ],
        ),
      ),
    );
    return doc.save();
  }

  /// Prefer silent direct print. When [forceDialog] is false, never opens the
  /// system print preview — throws if no printer is available.
  Future<void> _printPdfBytes({
    required Uint8List bytes,
    required String name,
    required double widthMm,
    bool forceDialog = false,
  }) async {
    final format = PdfPageFormat(
      widthMm * PdfPageFormat.mm,
      double.infinity,
      marginAll: 4 * PdfPageFormat.mm,
    );

    if (!forceDialog) {
      final printers = await Printing.listPrinters();
      Printer? target;
      for (final p in printers) {
        if (p.isAvailable) {
          target = p;
          break;
        }
      }
      target ??= printers.isNotEmpty ? printers.first : null;
      if (target == null) {
        throw StateError('No printer available for direct print');
      }
      await Printing.directPrintPdf(
        printer: target,
        name: name,
        format: format,
        onLayout: (_) async => bytes,
      );
      return;
    }

    await Printing.layoutPdf(
      name: name,
      format: format,
      onLayout: (_) async => bytes,
    );
  }

  Future<void> printThermalToken({
    required String tokenNumber,
    required ReceiptSaleData sale,
    Map<String, dynamic>? tokenSettings,
    ReceiptTemplate? template,
    bool kitchenCopy = false,
    String categoryLabel = '',
    bool silent = true,
  }) async {
    final cfg = tokenSettings ??
        await PosDataService.instance.getRestaurantTokenSettings();
    final t = template ?? await loadTemplate();
    final bytes = await buildThermalTokenPdfBytes(
      tokenNumber: tokenNumber,
      sale: sale,
      tokenSettings: cfg,
      template: t,
      kitchenCopy: kitchenCopy,
      categoryLabel: categoryLabel,
    );
    final paperMm =
        int.tryParse('${cfg['paperWidthMm'] ?? t.thermalPaperWidthMm}') ??
            t.thermalPaperWidthMm;
    final widthMm = paperMm == 58 ? 58.0 : 80.0;
    final label = kitchenCopy ? 'Kitchen' : 'Token';
    final cat = categoryLabel.trim();
    final jobName = cat.isEmpty
        ? '$label-$tokenNumber.pdf'
        : '$label-$tokenNumber-$cat.pdf';
    await _printPdfBytes(
      bytes: bytes,
      name: jobName,
      widthMm: widthMm,
      forceDialog: !silent,
    );
  }
}
