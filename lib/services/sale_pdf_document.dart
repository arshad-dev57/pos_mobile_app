import 'package:flutter/services.dart';
import 'package:pdf/widgets.dart' as pw;

/// Keep font data offline and create fresh PDF font objects per document.
Future<pw.Document> salePdfDocument() async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/Roboto-Bold.ttf'),
  );
  return pw.Document(
    theme: pw.ThemeData.withFont(
      base: regular,
      bold: bold,
      italic: regular,
      boldItalic: bold,
    ),
  );
}
