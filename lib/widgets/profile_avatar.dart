import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../controllers/auth_controller.dart';
import 'pos_image.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.fallback,
    required this.size,
    this.editable = false,
  });
  final Widget fallback;
  final double size;
  final bool editable;
  static final _revision = ValueNotifier(0);

  static Future<File?> _read(String key) async {
    final name = (await SharedPreferences.getInstance()).getString(key);
    if (name == null) return null;
    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      p.join(dir.path, 'bisonstechs_pos', 'media', p.basename(name)),
    );
    return await file.exists() ? file : null;
  }

  Future<void> _change(BuildContext context, String key, File? previous) async {
    final path = await PosImageHelper.pickImageWithSheet(
      context,
      hasExisting: previous != null,
    );
    if (path == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await (path.isEmpty
          ? prefs.remove(key)
          : prefs.setString(key, p.basename(path)));
      if (!saved) throw StateError('Photo preference failed');
      _revision.value++;
      if (previous != null && previous.path != path) {
        try {
          await previous.delete();
        } on FileSystemException {
          /* Already removed. */
        }
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save profile photo')),
        );
      }
    }
  }

  Widget? _companyLogoWidget(String logo) {
    final v = logo.trim();
    if (v.isEmpty) return null;
    if (v.startsWith('data:image/') && v.contains(',')) {
      try {
        final bytes = base64Decode(v.split(',').last);
        return ClipOval(
          child: Image.memory(
            bytes,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          ),
        );
      } catch (_) {
        return null;
      }
    }
    if (v.startsWith('http://') || v.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          v,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthController.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([auth, _revision]),
      builder: (context, _) {
        final user = auth.currentUser;
        final company = user?['company'] is Map ? user!['company'] as Map : const {};
        final companyLogo = (company['logo'] ?? '').toString();
        final cloudAvatar = _companyLogoWidget(companyLogo);
        if (cloudAvatar != null && !editable) return cloudAvatar;

        final key = auth.profilePhotoKey;
        if (key == null || !auth.canOpenProfile) return cloudAvatar ?? fallback;
        return FutureBuilder<File?>(
          key: ValueKey(key),
          future: _read(key),
          builder: (context, snapshot) {
            final file = snapshot.data;
            final avatar = cloudAvatar ?? (file == null
                ? fallback
                : ClipOval(
                    child: Image.file(
                      file,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => fallback,
                    ),
                  ));
            if (!editable) return avatar;
            return Tooltip(
              message: 'Change profile photo',
              child: InkWell(
                onTap: snapshot.connectionState != ConnectionState.done
                    ? null
                    : () => _change(context, key, file),
                child: Stack(
                  children: [
                    avatar,
                    const Positioned(
                      right: 0,
                      bottom: 0,
                      child: CircleAvatar(
                        radius: 12,
                        backgroundColor: Colors.white,
                        child: Icon(Icons.camera_alt, size: 18),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
