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
        final folder = await root.createTemp('pdf-');
        final file = await File(
          '${folder.path}/$name',
        ).writeAsBytes(bytes, flush: true);
        final svc = WhatsAppShareService.instance;
        final digits = svc.normalizeNumber(whatsappPhone);
        final opened = await _channel.invokeMethod<bool>('whatsapp', {
          'path': file.path,
          'phone': svc.isValidNumber(digits) ? digits : '',
        });
        if (opened == true) return;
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
}
