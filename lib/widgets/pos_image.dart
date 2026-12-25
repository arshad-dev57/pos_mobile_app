import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/config/app_config.dart';

/// Shared image picker, local persistence, and rendering helpers for
/// categories, subcategories, products, and the New Sale grid.
class PosImageHelper {
  PosImageHelper._();

  static final ImagePicker _picker = ImagePicker();

  /// Opens a modal bottom sheet allowing the user to pick an image from
  /// Camera or Gallery, or remove the existing image.
  /// Returns:
  /// - non-empty saved file path if picked
  /// - `''` if the user chose "Remove Photo"
  /// - `null` if cancelled
  static Future<String?> pickImageWithSheet(
    BuildContext context, {
    bool hasExisting = false,
  }) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_rounded),
                title: const Text('Take Photo (Camera)'),
                onTap: () => Navigator.pop(ctx, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.pop(ctx, 'gallery'),
              ),
              if (hasExisting)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded,
                      color: Colors.red),
                  title: const Text('Remove Photo',
                      style: TextStyle(color: Colors.red)),
                  onTap: () => Navigator.pop(ctx, 'remove'),
                ),
            ],
          ),
        ),
      ),
    );

    if (choice == null) return null;
    if (choice == 'remove') return '';

    return pickFromSource(
      choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
    );
  }

  /// Picks an image from [source] and copies it into persistent app storage
  /// under `<Documents>/bisonstechs_pos/media/`.
  static Future<String?> pickFromSource(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null) return null;

      final docDir = await getApplicationDocumentsDirectory();
      final mediaDir = Directory(p.join(docDir.path, 'bisonstechs_pos', 'media'));
      if (!await mediaDir.exists()) {
        await mediaDir.create(recursive: true);
      }

      final ext = p.extension(picked.path).isNotEmpty
          ? p.extension(picked.path)
          : '.jpg';
      final fileName = 'img_${DateTime.now().microsecondsSinceEpoch}$ext';
      final dest = File(p.join(mediaDir.path, fileName));
      await File(picked.path).copy(dest.path);
      return dest.path;
    } catch (_) {
      return null;
    }
  }

  /// Resolves relative server paths (e.g. `/uploads/...`) against the active API URL.
  static String resolveSource(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return '';
    if (s.startsWith('http://') ||
        s.startsWith('https://') ||
        s.startsWith('data:image/') ||
        s.startsWith('/') && File(s).existsSync()) {
      return s;
    }
    if (s.contains('/bisonstechs_pos/media/')) return '';
    if (s.startsWith('/')) {
      final base = AppConfig.resolveApiUrl();
      if (base.isNotEmpty) return '$base$s';
    }
    return s;
  }

  static Uint8List? decodeDataUri(String uri) {
    final idx = uri.indexOf('base64,');
    if (idx < 0) return null;
    try {
      return base64Decode(uri.substring(idx + 7));
    } catch (_) {
      return null;
    }
  }
}

/// Renders a local file, base64 data URI, or network image, falling back to
/// [fallback] when empty or if loading fails.
class PosImageView extends StatelessWidget {
  final String source;
  final Widget fallback;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  const PosImageView({
    super.key,
    required this.source,
    required this.fallback,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final resolved = PosImageHelper.resolveSource(source);
    if (resolved.isEmpty) return fallback;

    Widget img;
    if (resolved.startsWith('data:image/')) {
      final bytes = PosImageHelper.decodeDataUri(resolved);
      if (bytes == null) return fallback;
      img = Image.memory(
        bytes,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    } else if (resolved.startsWith('http://') || resolved.startsWith('https://')) {
      img = Image.network(
        resolved,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    } else {
      final file = File(resolved);
      if (!file.existsSync()) return fallback;
      img = Image.file(
        file,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => fallback,
      );
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: img);
    }
    return img;
  }
}

