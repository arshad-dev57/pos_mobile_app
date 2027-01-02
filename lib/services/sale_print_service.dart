import '../core/database/local_db.dart';
import 'sale_pdf_document.dart';
import 'invoice_share_service.dart';
import 'classic_sale_invoice.dart';
import 'dart:typed_data';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/receipt_service.dart';
import 'sale_branding.dart';
import 'package:pdf/pdf.dart';

import 'package:printing/printing.dart';

class SalePrintService {
  SalePrintService._();
  static final SalePrintService instance = SalePrintService._();

  static const layouts = <(String, String, String)>[
    (
      'classic_sale',
      'Classic Sale Invoice',
      'Bill To, transportation, UOM, amount in words and balances',
    ),
    ('sales_tax', 'Sales Tax Invoice', 'Tax heading and bordered items table'),
    ('procurement', 'Procurement', 'Monochrome letterhead and document number'),
    ('confirmation', 'Confirmation', 'Navy letterhead with a blue items table'),
    ('grid', 'Grid Report', 'Shaded headings and bordered sections'),
  ];

  Future<String> salePrintMode() async {
    final pos = await PosDataService.instance.getPosSettings();
    return pos['salePrintMode'] == 'report' ? 'report' : 'receipt';
  }

  Future<String> salesLayout() async {
    final pos = await PosDataService.instance.getPosSettings();
    final raw = (pos['salesPrintLayout'] ?? 'classic_sale').toString();
    return layouts.any((l) => l.$1 == raw) ? raw : 'classic_sale';
  }

  ReceiptSaleData saleFromMap(Map<String, dynamic> sale) {
    final itemsRaw = sale['items'] is List ? sale['items'] as List : const [];
    final items = itemsRaw.whereType<Map>().map((i) {
      final qty = _num(i['quantity'] ?? i['qty'], 1);
      final price = _num(i['unitPrice'] ?? i['price']);
      final total = _num(i['lineTotal'] ?? i['total'], qty * price);
      return ReceiptLineItem(
        description:(i['description'] ?? i['notes'] ?? '').toString(),
        name: (i['productName'] ?? i['name'] ?? 'Item').toString(),
        sku: (i['sku'] ?? '').toString(),
        unitName: (i['unitName'] ?? i['salesUnit'] ?? 'Pcs').toString(),
        qty: qty,
        unitPrice: price,
        total: total,
        categoryId: (i['categoryId'] ?? '').toString(),
        categoryName: (i['categoryName'] ?? '').toString(),
      );
    }).toList();
    final total = _num(
      sale['totalAmount'] ?? sale['grandTotal'] ?? sale['total'],
    );
    final subtotal = _num(sale['subtotal'], total);
    final details = ReceiptSaleData.detailsFrom(sale);
    final customer = sale['customer'];
    final phone = (sale['customerPhone'] ?? '').toString().trim();
    final contact = customer is Map ? customer['phone'] : null;
    return ReceiptSaleData(
      invoiceDetails: details,
      customerPhone: phone.isNotEmpty
          ? phone
          : (contact ?? '').toString().trim(),
      invoiceNumber:
          (sale['invoiceNumber'] ?? sale['orderNumber'] ?? sale['id'] ?? 'INV')
              .toString(),
      createdAt:
          DateTime.tryParse('${sale['createdAt'] ?? sale['date'] ?? ''}') ??
          DateTime.now(),
      customerName: (sale['customerName'] ?? 'Walk-in Customer').toString(),
      cashierName: (sale['cashierName'] ?? 'Cashier').toString(),
      paymentMethod:
          (sale['paymentMethod'] ?? details['paymentMethod'] ?? 'Cash')
              .toString(),
      subtotal: subtotal,
      charges: ReceiptSaleData.chargesFrom(sale),
      note: (sale['notes'] ?? '').toString(),
      discount: _num(
        sale['discountAmount'] ?? sale['discountTotal'] ?? sale['discount'],
      ),
      tax: _num(sale['taxAmount'] ?? sale['taxTotal'] ?? sale['tax']),
      total: total,
      amountPaid: _num(sale['amountPaid'] ?? sale['paidAmount'], total),
      change: _num(sale['changeAmount'] ?? sale['change']),
      items: items,
    );
  }

  Future<void> printSale(Map<String, dynamic> sale) async {
    final mode = await salePrintMode();
    final data = saleFromMap(sale);
    if (mode == 'receipt') {
      await ReceiptService.instance.printThermalReceipt(sale: data);
      return;
    }
    await printA4Reports([sale]);
  }

  Future<void> printSales(List<Map<String, dynamic>> sales) async {
    if (sales.isEmpty) return;
    final mode = await salePrintMode();
    if (mode == 'receipt') {
      for (final sale in sales) {
        await ReceiptService.instance.printThermalReceipt(
          sale: saleFromMap(sale),
        );
      }
      return;
    }
    await printA4Reports(sales);
  }

  Future<Uint8List> buildNewSaleInvoice(ReceiptSaleData sale) =>
      buildInvoices([sale]);

  Future<Uint8List> buildInvoices(List<ReceiptSaleData> sales) async {
    final layout = await salesLayout();
    final pos = await PosDataService.instance.getPosSettings();
    final fields = pos['reportFields'];
    final paperSize = '${pos['reportPaperSize'] ?? 'A4'}' == 'A5' ? 'A5' : 'A4';
    final template = ReceiptTemplate.fromMap(await LocalDb.instance.getReceiptSettings());
    final branding = await SaleBranding.load();
    final doc = await salePdfDocument();
    for (final sale in sales) {
      doc.addPage(classicSaleInvoice(sale, branding: branding, layout: layout,showLoyalty: template.showLoyalty,reportFields:fields is Map?fields:const {},paperSize:paperSize));
    }
    return doc.save();
  }

  Future<void> printA4Reports(List<Map<String, dynamic>> sales) async {
    final invoices = sales.map(saleFromMap).toList();
    final bytes = await buildInvoices(invoices);
    await printInvoicePdf(
      bytes,
      invoices.length == 1
          ? InvoiceShareService.partyFilename(invoices.first.customerName)
          : 'Sales-Report.pdf',
    );
  }

  Future<void> printInvoicePdf(Uint8List bytes, String name) async {
    await Printing.layoutPdf(
      name: name,
      format: PdfPageFormat.a4,
      onLayout: (_) async => bytes,
    );
  }

  Future<List<Uint8List>> invoicePreview(
    Future<Uint8List> pdf, {
    double dpi = 100,
  }) async {
    return Printing.raster(
      await pdf,
      dpi: dpi,
    ).asyncMap((page) => page.toPng()).toList();
  }

  double _num(dynamic v, [double fallback = 0]) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}') ?? fallback;
  }
}
