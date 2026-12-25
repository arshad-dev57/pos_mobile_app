import 'sale_pdf_document.dart';
import 'classic_sale_invoice.dart';
import 'dart:typed_data';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/receipt_service.dart';
import 'package:bisonstechs_pos_mobile/services/whatsapp_share_service.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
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
    ('sales_tax', 'Sales Tax Invoice', 'Existing tax invoice format'),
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

  Future<Uint8List> buildNewSaleInvoice(ReceiptSaleData sale) async {
    final document = await salePdfDocument();
    document.addPage(classicSaleInvoice(sale));
    return document.save();
  }

  Future<Uint8List> buildInvoices(List<ReceiptSaleData> sales) async {
    final layout = await salesLayout();
    final company = WhatsAppShareService.instance.companyName();
    final doc = await salePdfDocument();
    for (final sale in sales) {
      doc.addPage(
        layout == 'classic_sale'
            ? classicSaleInvoice(sale)
            : _a4Page(sale, company, layout),
      );
    }
    return doc.save();
  }

  Future<void> printA4Reports(List<Map<String, dynamic>> sales) async {
    final invoices = sales.map(saleFromMap).toList();
    final bytes = await buildInvoices(invoices);
    await printInvoicePdf(
      bytes,
      invoices.length == 1
          ? 'Invoice-${invoices.first.invoiceNumber}.pdf'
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

  Future<List<Uint8List>> invoicePreview(Future<Uint8List> pdf) async {
    return Printing.raster(
      await pdf,
      dpi: 100,
    ).asyncMap((page) => page.toPng()).toList();
  }

  pw.MultiPage _a4Page(ReceiptSaleData sale, String company, String layout) {
    final ink = layout == 'confirmation'
        ? PdfColor.fromInt(0xFF102F55)
        : PdfColors.grey900;
    final shade = layout == 'confirmation'
        ? PdfColor.fromInt(0xFFCDDFEE)
        : PdfColors.grey300;
    final bordered = layout == 'grid' || layout == 'sales_tax';
    return pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      build: (context) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  company,
                  style: pw.TextStyle(
                    fontSize: layout == 'procurement' ? 22 : 18,
                    fontWeight: pw.FontWeight.bold,
                    color: ink,
                  ),
                ),
                pw.Text(
                  layout == 'sales_tax' ? 'SALES TAX INVOICE' : 'SALES INVOICE',
                  style: pw.TextStyle(
                    fontSize: 11,
                    color: ink,
                    letterSpacing: layout == 'sales_tax' ? 1 : 0,
                  ),
                ),
              ],
            ),
            pw.Text(
              sale.invoiceNumber,
              style: pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
                color: ink,
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: ink, thickness: 1.4),
        pw.SizedBox(height: 10),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Customer: ${sale.customerName}'),
            pw.Text(sale.createdAt.toLocal().toString().substring(0, 16)),
          ],
        ),
        pw.SizedBox(height: 4),
        pw.Text('Cashier: ${sale.cashierName} · ${sale.paymentMethod}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: const ['Item', 'SKU', 'Qty', 'Price', 'Total'],
          data: [
            for (final item in sale.items)
              [
                item.name,
                item.sku.isEmpty ? '—' : item.sku,
                item.qty.toStringAsFixed(item.qty % 1 == 0 ? 0 : 2),
                item.unitPrice.toStringAsFixed(2),
                item.total.toStringAsFixed(2),
              ],
          ],
          headerStyle: pw.TextStyle(
            fontWeight: pw.FontWeight.bold,
            fontSize: 10,
            color: layout == 'procurement' ? ink : PdfColors.white,
          ),
          headerDecoration: pw.BoxDecoration(
            color: layout == 'procurement' ? PdfColors.white : shade,
            border: bordered ? pw.Border.all(color: ink, width: 0.6) : null,
          ),
          cellStyle: const pw.TextStyle(fontSize: 10),
          border: bordered ? pw.TableBorder.all(color: ink, width: 0.5) : null,
        ),
        pw.SizedBox(height: 14),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.SizedBox(
            width: 220,
            child: pw.Column(
              children: [
                _totalRow('Subtotal', sale.subtotal),
                if (sale.discount > 0) _totalRow('Discount', sale.discount),
                if (sale.tax > 0) _totalRow('Tax', sale.tax),
                for (final charge in sale.charges.entries)
                  _totalRow(
                    charge.key[0].toUpperCase() + charge.key.substring(1),
                    charge.value,
                  ),
                pw.Divider(),
                _totalRow('Total', sale.total, bold: true),
                _totalRow('Received', sale.amountPaid),
                _totalRow(
                  'Balance due',
                  (sale.total - sale.amountPaid).clamp(0.0, double.infinity),
                ),
              ],
            ),
          ),
        ),
        if (sale.note.isNotEmpty) pw.Text(sale.note),
        pw.SizedBox(height: 20),
        pw.Center(
          child: pw.Text(
            'Thank you',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ),
      ],
    );
  }

  pw.Widget _totalRow(String label, double value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            'PKR ${value.toStringAsFixed(2)}',
            style: pw.TextStyle(
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  double _num(dynamic v, [double fallback = 0]) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}') ?? fallback;
  }
}
