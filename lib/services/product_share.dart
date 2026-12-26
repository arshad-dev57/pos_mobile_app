import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import '../widgets/pos_image.dart';

Future<XFile?> _attachment(String raw) async {
  final source = PosImageHelper.resolveSource(raw);
  if (source.isEmpty) return null;
  final bytes = source.startsWith('data:')
      ? PosImageHelper.decodeDataUri(source)
      : source.startsWith('https://') || source.startsWith('http://')
      ? await http
            .readBytes(Uri.parse(source))
            .timeout(const Duration(seconds: 12))
      : await File(source).readAsBytes();
  if (bytes == null) return null;
  // Normalize camera and server formats to a portable PNG.
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: 1200,
    allowUpscaling: false,
  );
  try {
    final frame = await codec.getNextFrame();
    try {
      final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) return null;
      return XFile.fromData(
        png.buffer.asUint8List(),
        mimeType: 'image/png',
        name: 'item.png',
      );
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

Future<void> shareProduct(
  BuildContext context,
  String name,
  String price,
  String image,
) async {
  XFile? file;
  try {
    file = await _attachment(image);
  } catch (_) {
    /* Offer text sharing below. */
  }
  if (!context.mounted) return;
  if (file == null && image.isNotEmpty) {
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Photo unavailable'),
        content: const Text(
          'Share the item name and selling price without the photo?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Share'),
          ),
        ],
      ),
    );
    if (proceed != true || !context.mounted) return;
  }
  final box = context.findRenderObject() as RenderBox;
  try {
    await SharePlus.instance.share(
      ShareParams(
        subject: name,
        text:
            '$name\nSelling price: $price\n\nMessage us to order or ask for details.',
        files: file == null ? null : [file],
        fileNameOverrides: file == null ? null : ['item.png'],
        sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not share item. Please try again.'),
        ),
      );
    }
  }
}
