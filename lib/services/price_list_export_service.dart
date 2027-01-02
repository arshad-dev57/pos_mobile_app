import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'sale_branding.dart';

class PriceListItem {
  final String id;
  final String name;
  final String sku;
  final String barcode;
  final String category;
  final String categoryId;
  final String subcategoryId;
  final String unit;
  final double sellingPrice;

  const PriceListItem({
    required this.id,
    required this.name,
    required this.sku,
    required this.barcode,
    required this.category,
    this.categoryId = '',
    this.subcategoryId = '',
    required this.unit,
    required this.sellingPrice,
  });
}

class PriceListExportService {
  PriceListExportService._();
  static final PriceListExportService instance = PriceListExportService._();

  Future<void> printA4({
    required String companyName,
    required List<PriceListItem> items,
  }) async {
    final bytes = await buildPdfBytes(companyName: companyName, items: items);
    await Printing.layoutPdf(
      name: 'Price-List.pdf',
      format: PdfPageFormat.a4,
      onLayout: (_) async => bytes,
    );
  }

  Future<String> exportExcel({
    required List<PriceListItem> items,
    bool share = true,
  }) async {
    final workbook = xl.Excel.createExcel();
    const sheetName = 'Price List';
    final defaultSheet = workbook.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetName) {
      workbook.rename(defaultSheet, sheetName);
    }
    final sheet = workbook[sheetName];
    sheet.appendRow([
      xl.TextCellValue('Item'),
      xl.TextCellValue('SKU'),
      xl.TextCellValue('Barcode'),
      xl.TextCellValue('Category'),
      xl.TextCellValue('Unit'),
      xl.TextCellValue('Selling price'),
    ]);
    for (final item in items) {
      sheet.appendRow([
        xl.TextCellValue(item.name),
        xl.TextCellValue(item.sku),
        xl.TextCellValue(item.barcode),
        xl.TextCellValue(item.category),
        xl.TextCellValue(item.unit),
        xl.DoubleCellValue(item.sellingPrice),
      ]);
    }
    final encoded = workbook.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook');
    }
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final file = File('${dir.path}/price-list-$stamp.xlsx');
    await file.writeAsBytes(encoded, flush: true);
    if (share) {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: 'Price list',
          text: 'Price list',
        ),
      );
    }
    return file.path;
  }

  Future<Uint8List> buildPdfBytes({
    required String companyName,
    required List<PriceListItem> items,
  }) async {
    final brandingDetails = (await SaleBranding.load()).detailLines;
    final grouped = <String, List<PriceListItem>>{};
    for (final item in items) {
      grouped.putIfAbsent(item.category, () => []).add(item);
    }
    final cats = grouped.keys.toList()..sort();
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            companyName,
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
          for (final line in brandingDetails)
            pw.Text(
              line,
              style: const pw.TextStyle(
                fontSize: 9.5,
                color: PdfColors.grey700,
              ),
            ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Price list · ${items.length} item(s) · ${DateTime.now()}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),
          for (final cat in cats) ...[
            pw.Text(
              cat,
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headers: const ['#', 'Item', 'SKU', 'Unit', 'Selling price'],
              data: [
                for (var i = 0; i < grouped[cat]!.length; i++)
                  [
                    '${i + 1}',
                    grouped[cat]![i].name,
                    grouped[cat]![i].sku.isEmpty ? '—' : grouped[cat]![i].sku,
                    grouped[cat]![i].unit,
                    'PKR ${grouped[cat]![i].sellingPrice.toStringAsFixed(2)}',
                  ],
              ],
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF111111),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellAlignments: {4: pw.Alignment.centerRight},
            ),
            pw.SizedBox(height: 12),
          ],
        ],
      ),
    );
    return doc.save();
  }
}
