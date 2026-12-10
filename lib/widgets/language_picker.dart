import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:flutter/material.dart';

/// Compact EN / اردو toggle for top bars.
class LanguagePicker extends StatelessWidget {
  final bool compact;
  final Color? foreground;
  final Color? background;

  const LanguagePicker({
    super.key,
    this.compact = false,
    this.foreground,
    this.background,
  });

  @override
  Widget build(BuildContext context) {
    final locale = LocaleController.instance;
    return ListenableBuilder(
      listenable: locale,
      builder: (context, _) {
        final fg = foreground ?? const Color(0xFF111111);
        final bg = background ?? const Color(0xFFF1F1F4);
        return Material(
          color: bg,
          borderRadius: BorderRadius.circular(22),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => showLanguageSheet(context),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: compact ? 7 : 8,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.translate_rounded, size: compact ? 15 : 16, color: fg),
                  SizedBox(width: compact ? 5 : 7),
                  Text(
                    locale.isUrdu ? 'اردو' : 'EN',
                    style: TextStyle(
                      fontSize: compact ? 12 : 12.5,
                      fontWeight: FontWeight.w800,
                      color: fg,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.expand_more_rounded, size: 16, color: fg.withValues(alpha: 0.55)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Full language sheet (English / Urdu).
Future<void> showLanguageSheet(BuildContext context) async {
  final locale = LocaleController.instance;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                ctx.t('Language'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _langTile(
                ctx,
                label: 'English',
                selected: locale.isEnglish,
                onTap: () async {
                  await locale.setLanguage(AppLanguage.english);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
              _langTile(
                ctx,
                label: 'اردو',
                selected: locale.isUrdu,
                onTap: () async {
                  await locale.setLanguage(AppLanguage.urdu);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Widget _langTile(
  BuildContext context, {
  required String label,
  required bool selected,
  required VoidCallback onTap,
}) {
  return ListTile(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    selected: selected,
    selectedTileColor: const Color(0xFFF1F1F4),
    title: Text(
      label,
      style: TextStyle(
        fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
      ),
    ),
    trailing: selected
        ? const Icon(Icons.check_circle_rounded, color: Color(0xFF111111))
        : null,
    onTap: onTap,
  );
}
