import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'whatsapp_share_service.dart';

class InvoiceShareService {
  static const _channel = MethodChannel('pos/invoice');

  static String filename(String number) =>
      'Invoice-${number.replaceAll(RegExp(r"[^A-Za-z0-9_-]"), "_")}.pdf';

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
      final file = await File('${folder.path}/$name').writeAsBytes(
        bytes,
        flush: true,
      );
      paths.add(file.path);
    }
    return paths;
  }

  // Opens WhatsApp straight into the customer's chat with the files attached.
  static Future<bool> _openWhatsApp(
    List<String> paths,
    String phone,
  ) async {
    final svc = WhatsAppShareService.instance;
    final digits = svc.normalizeNumber(phone);
    final opened = await _channel.invokeMethod<bool>('whatsapp', {
      'paths': paths,
      'phone': svc.isValidNumber(digits) ? digits : '',
    });
    return opened == true;
  }

  static Future<void> share(
    Uint8List bytes,
    String number,
    Rect origin, {
    String? whatsappPhone,
    bool ledger = false,
  }) async {
    final name = ledger
        ? filename(number).replaceFirst('Invoice-', 'Ledger-')
        : filename(number);
    if (whatsappPhone != null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.android) {
      try {
        final paths = await _stageFiles('pdf-', [(name, bytes)]);
        if (await _openWhatsApp(paths, whatsappPhone)) return;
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
        subject: ledger ? 'Account statement · $number' : 'Sale invoice $number',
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
    bool ledger = false,
  }) async {
    if (pngPages.isEmpty) throw StateError('Nothing to share');
    final base = filename(number).replaceFirst('.pdf', '');
    final docBase = ledger ? base.replaceFirst('Invoice-', 'Ledger-') : base;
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
        if (await _openWhatsApp(paths, whatsappPhone)) return;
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
        subject: ledger ? 'Account statement · $number' : 'Sale invoice $number',
        sharePositionOrigin: origin,
      ),
    );
  }
}
