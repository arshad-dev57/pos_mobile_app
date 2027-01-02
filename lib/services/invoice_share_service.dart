import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'whatsapp_share_service.dart';

enum InvoiceShareFormat { image, pdf }

class InvoiceShareService {
  static const _channel = MethodChannel('pos/invoice');

  static String partyFilename(String party, {String documentType = 'Sale'}) {
    final cleaned = party
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f\x7f]'), '_')
        .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
    final stem = String.fromCharCodes(cleaned.runes.take(48));
    return '${stem.isEmpty ? 'Customer' : stem} - $documentType.pdf';
  }

  // Writes files under temp/shared-invoices/<kind>-XXXX/ — the Android side
  // only accepts paths nested exactly two levels under that root.
  static Future<List<String>> _stageFiles(
    String kind,
    List<(String, Uint8List)> files,
  ) async {
    final root = Directory(
      '${(await getTemporaryDirectory()).path}/shared-invoices',
    );
    await root.create(recursive: true);
    final cutoff = DateTime.now().subtract(const Duration(days: 1));
    await for (final entry in root.list(followLinks: false)) {
      if (entry is Directory &&
          (await entry.stat()).modified.isBefore(cutoff)) {
        await entry.delete(recursive: true);
      }
    }
    final folder = await root.createTemp(kind);
    final paths = <String>[];
    for (final (name, bytes) in files) {
      final file = await File(
        '${folder.path}/$name',
      ).writeAsBytes(bytes, flush: true);
      paths.add(file.path);
    }
    return paths;
  }

  // Opens WhatsApp straight into the customer's chat with the files attached.
  static Future<bool> _openWhatsApp(
    List<String> paths,
    String phone, {
    String? text,
  }) async {
    final svc = WhatsAppShareService.instance;
    final digits = svc.normalizeNumber(phone);
    final opened = await _channel.invokeMethod<bool>('whatsapp', {
      'paths': paths,
      'phone': svc.isValidNumber(digits) ? digits : '',
      'text': text ?? '',
    });
    return opened == true;
  }

  // Android PDF pages can have transparent paper. Composite before sharing
  // so image viewers always display black text on white paper.
  static Future<Uint8List> _opaquePage(PdfRaster page) async {
    final source = await page.toImage();
    try {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawColor(const ui.Color(0xffffffff), ui.BlendMode.src);
      canvas.drawImage(source, ui.Offset.zero, ui.Paint());
      final picture = recorder.endRecording();
      try {
        final image = await picture.toImage(source.width, source.height);
        try {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          if (data == null) throw StateError('Could not encode document page');
          return data.buffer.asUint8List(
            data.offsetInBytes,
            data.lengthInBytes,
          );
        } finally {
          image.dispose();
        }
      } finally {
        picture.dispose();
      }
    } finally {
      source.dispose();
    }
  }

  static Future<void> share(
    Uint8List bytes,
    String number,
    Rect origin, {
    String? whatsappPhone,
    String? partyName,
    String documentType = 'Sale',
    InvoiceShareFormat format = InvoiceShareFormat.pdf,
    String? text,
  }) async {
    if (format == InvoiceShareFormat.image) {
      final pages = await Printing.raster(
        bytes,
        dpi: 150,
      ).asyncMap(_opaquePage).toList();
      return shareImage(
        pages,
        number,
        origin,
        whatsappPhone: whatsappPhone,
        partyName: partyName,
        documentType: documentType,
        text: text,
      );
    }
    final name = partyFilename(partyName ?? '', documentType: documentType);
    if (whatsappPhone != null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        final paths = await _stageFiles('pdf-', [(name, bytes)]);
        if (await _openWhatsApp(paths, whatsappPhone, text: text)) return;
      } on PlatformException {
        // Fall through to the system chooser with the same invoice attached.
      } on MissingPluginException {
        // A running build may predate the native channel.
      } on FileSystemException {
        // Let the system share plugin handle its own temporary copy.
      }
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'application/pdf', name: name)],
        fileNameOverrides: [name],
        subject: '${partyName ?? 'Customer'} - $documentType',
        text: text,
        sharePositionOrigin: origin,
      ),
    );
  }

  /// Shares the document as PNG images — one file per page.
  static Future<void> shareImage(
    List<Uint8List> pngPages,
    String number,
    Rect origin, {
    String? whatsappPhone,
    String? partyName,
    String documentType = 'Sale',
    String? text,
  }) async {
    if (pngPages.isEmpty) throw StateError('Nothing to share');
    final docBase = partyFilename(
      partyName ?? '',
      documentType: documentType,
    ).replaceFirst(RegExp(r'\.pdf$'), '');
    final files = <(String, Uint8List)>[
      for (var i = 0; i < pngPages.length; i++)
        (
          pngPages.length == 1 ? '$docBase.png' : '$docBase-${i + 1}.png',
          pngPages[i],
        ),
    ];
    if (whatsappPhone != null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        final paths = await _stageFiles('img-', files);
        if (await _openWhatsApp(paths, whatsappPhone, text: text)) return;
      } on PlatformException {
        // Fall through to the system chooser with the images attached.
      } on MissingPluginException {
        // A running build may predate the native channel.
      } on FileSystemException {
        // Let the system share plugin handle its own temporary copies.
      }
    }
    await SharePlus.instance.share(
      ShareParams(
        files: [
          for (final (name, bytes) in files)
            XFile.fromData(bytes, mimeType: 'image/png', name: name),
        ],
        fileNameOverrides: [for (final (name, _) in files) name],
        subject: '${partyName ?? 'Customer'} - $documentType',
        text: text,
        sharePositionOrigin: origin,
      ),
    );
  }
}
