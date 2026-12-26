import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../controllers/auth_controller.dart';
import '../core/database/local_db.dart';
import '../widgets/pos_image.dart';

class SaleBranding {
  const SaleBranding(this.name, this.logo);
  final String name;
  final pw.MemoryImage? logo;

  // Resolve once per document, including combined sales.
  static Future<SaleBranding> load() async {
    final user = AuthController.instance.currentUser ?? const {};
    final company = user['company'] is Map ? user['company'] as Map : const {};
    final business = user['businessDetails'] is Map
        ? user['businessDetails'] as Map
        : const {};
    final settings = await LocalDb.instance.getReceiptSettings();
    final name = [
      company['name'],
      user['organizationName'],
      user['companyName'],
      business['companyName'],
      settings?['storeName'],
      'Bisonstechs POS',
    ].map((v) => (v ?? '').toString().trim()).firstWhere((s) => s.isNotEmpty);
    for (final raw in {
      company['logo'],
      user['companyLogo'],
      business['logo'],
      settings?['storeLogo'],
    }) {
      try {
        final source = PosImageHelper.resolveSource((raw ?? '').toString());
        if (source.isEmpty) continue;
        final bytes = source.startsWith('data:image/')
            ? PosImageHelper.decodeDataUri(source)
            : source.startsWith('https://') || source.startsWith('http://')
            ? await http
                  .readBytes(Uri.parse(source))
                  .timeout(const Duration(seconds: 5))
            : await File(source).readAsBytes();
        if (bytes != null && bytes.isNotEmpty) {
          return SaleBranding(name, pw.MemoryImage(bytes));
        }
      } catch (_) {
        // Try the next company source if the logo is offline or invalid.
      }
    }
    return SaleBranding(name, null);
  }

  pw.Widget header({
    PdfColor ink = PdfColors.black,
    bool procurement = false,
    String? number,
  }) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Row(
      children: [
        if (logo != null) ...[
          pw.Image(logo!, width: 60, height: 40, fit: pw.BoxFit.contain),
          pw.SizedBox(width: 12),
        ],
        pw.Expanded(
          flex: 3,
          child: pw.Text(
            name,
            style: pw.TextStyle(
              fontSize: procurement ? 21 : 17,
              fontWeight: pw.FontWeight.bold,
              color: ink,
            ),
          ),
        ),
        if (number != null)
          pw.Expanded(
            flex: 2,
            child: pw.Text(
              number,
              textAlign: pw.TextAlign.right,
              style: pw.TextStyle(
                fontSize: 12,
                color: ink,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
      ],
    ),
  );
}
