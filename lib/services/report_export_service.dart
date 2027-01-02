import 'dart:io';
import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'sale_branding.dart';

class ReportExportData {
  final String title;
  final String periodLabel;
  final String fileSlug;
  final List<(String, String)> summaryRows;
  final List<String> headers;
  final List<List<String>> rows;

  const ReportExportData({
    required this.title,
    required this.periodLabel,
    required this.fileSlug,
    this.summaryRows = const [],
    required this.headers,
    required this.rows,
  });
}

class ReportExportResult {
  final String filePath;
  final bool shared;
  const ReportExportResult({required this.filePath, required this.shared});
}

class ReportExportService {
  ReportExportService._();
  static final ReportExportService instance = ReportExportService._();

  Future<ReportExportResult> exportPdf(ReportExportData data) async {
    final doc = pw.Document();
    final branding = await SaleBranding.load();
    final now = DateTime.now();
    final stamp =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} '
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (branding.logo != null) ...[
                pw.Image(
                  branding.logo!,
                  width: 42,
                  height: 34,
                  fit: pw.BoxFit.contain,
                ),
                pw.SizedBox(width: 10),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      branding.name,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.grey900,
                      ),
                    ),
                    for (final line in branding.detailLines)
                      pw.Text(
                        line,
                        style: const pw.TextStyle(
                          fontSize: 8.5,
                          color: PdfColors.grey700,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            data.title,
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.grey900,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Period: ${data.periodLabel}   |   Generated: $stamp',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Divider(color: PdfColors.grey300),
          if (data.summaryRows.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            pw.Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                for (final s in data.summaryRows)
                  pw.Container(
                    width: 165,
                    padding: const pw.EdgeInsets.all(8),
                    decoration: pw.BoxDecoration(
                      color: PdfColors.grey100,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: PdfColors.grey300),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          s.$1,
                          style: const pw.TextStyle(
                            fontSize: 9,
                            color: PdfColors.grey700,
                          ),
                        ),
                        pw.SizedBox(height: 3),
                        pw.Text(
                          s.$2,
                          style: pw.TextStyle(
                            fontSize: 12,
                            fontWeight: pw.FontWeight.bold,
                            color: PdfColors.grey900,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            pw.SizedBox(height: 16),
          ],
          if (data.rows.isNotEmpty)
            pw.TableHelper.fromTextArray(
              headers: data.headers,
              data: data.rows,
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9.5,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColor.fromInt(0xFF111111),
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              oddRowDecoration: const pw.BoxDecoration(
                color: PdfColors.grey100,
              ),
            )
          else
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 20),
              child: pw.Text(
                'No records in this period.',
                style: const pw.TextStyle(
                  fontSize: 11,
                  color: PdfColors.grey600,
                ),
              ),
            ),
        ],
      ),
    );

    final bytes = await doc.save();
    return _saveAndShare(
      bytes: bytes,
      fileName: '${data.fileSlug}_${now.millisecondsSinceEpoch}.pdf',
      title: data.title,
    );
  }

  Future<ReportExportResult> exportExcel(ReportExportData data) async {
    final workbook = xl.Excel.createExcel();
    const sheetName = 'Report';
    final defaultSheet = workbook.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetName) {
      workbook.rename(defaultSheet, sheetName);
    }
    final sheet = workbook[sheetName];

    sheet.appendRow([xl.TextCellValue(data.title)]);
    sheet.appendRow([xl.TextCellValue('Period: ${data.periodLabel}')]);
    sheet.appendRow([xl.TextCellValue('')]);

    if (data.summaryRows.isNotEmpty) {
      sheet.appendRow([xl.TextCellValue('Metric'), xl.TextCellValue('Value')]);
      for (final s in data.summaryRows) {
        sheet.appendRow([xl.TextCellValue(s.$1), xl.TextCellValue(s.$2)]);
      }
      sheet.appendRow([xl.TextCellValue('')]);
    }

    sheet.appendRow([for (final h in data.headers) xl.TextCellValue(h)]);
    for (final row in data.rows) {
      sheet.appendRow([for (final cell in row) xl.TextCellValue(cell)]);
    }

    final encoded = workbook.encode();
    if (encoded == null) {
      throw StateError('Failed to encode Excel workbook');
    }
    final now = DateTime.now();
    return _saveAndShare(
      bytes: encoded,
      fileName: '${data.fileSlug}_${now.millisecondsSinceEpoch}.xlsx',
      title: data.title,
    );
  }

  Future<ReportExportResult> _saveAndShare({
    required List<int> bytes,
    required String fileName,
    required String title,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(bytes, flush: true);

    bool shared = false;
    try {
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], subject: title, text: title),
      );
      shared = true;
    } catch (_) {
      shared = false;
    }
    return ReportExportResult(filePath: file.path, shared: shared);
  }
}
