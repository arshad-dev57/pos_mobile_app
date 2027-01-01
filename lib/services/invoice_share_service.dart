import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'whatsapp_share_service.dart';

enum InvoiceShareFormat { image, pdf }

class InvoiceShareService {
  static const _channel = MethodChannel('pos/invoice');

  static String filename(String number) =>
      'Invoice-${number.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_")}.pdf';

  static String partyFilename(String party) {
    final cleaned = party
        .trim()
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f\x7f]'), '_')
        .replaceAll(RegExp(r'^[. ]+|[. ]+$'), '');
    final stem = String.fromCharCodes(cleaned.runes.take(48));
    return '${stem.isEmpty ? 'Customer' : stem}.pdf';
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

  static Future<void> share(
    Uint8List bytes,
    String number,
    Rect origin, {
    String? whatsappPhone,
    String? partyName,
    bool ledger = false,
    InvoiceShareFormat format = InvoiceShareFormat.pdf,
    String? text,
  }) async {
    if (format == InvoiceShareFormat.image) {
      final pages = await Printing.raster(
        bytes,
        dpi: 150,
      ).asyncMap((page) => page.toPng()).toList();
      return shareImage(
        pages,
        number,
        origin,
        whatsappPhone: whatsappPhone,
        partyName: partyName,
        ledger: ledger,
        text: text,
      );
    }
    final name = partyName != null
        ? partyFilename(partyName)
        : ledger
        ? filename(number).replaceFirst('Invoice-', 'Ledger-')
        : filename(number);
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
        subject:
            partyName ??
            (ledger ? 'Account statement · $number' : 'Sale invoice $number'),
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
    bool ledger = false,
    String? text,
  }) async {
    if (pngPages.isEmpty) throw StateError('Nothing to share');
    final base = filename(number).replaceFirst('.pdf', '');
    final docBase = partyName != null
        ? partyFilename(partyName).replaceFirst(RegExp(r'\.pdf$'), '')
        : ledger
        ? base.replaceFirst('Invoice-', 'Ledger-')
        : base;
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
        subject:
            partyName ??
            (ledger ? 'Account statement · $number' : 'Sale invoice $number'),
        text: text,
        sharePositionOrigin: origin,
      ),
    );
  }
}
