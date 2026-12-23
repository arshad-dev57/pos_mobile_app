import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/screens/login_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

enum _SignOutChoice { cancel, signOut, pushThenSignOut }

/// Sign-out asks first: optional Push to Cloud, then logout.
Future<void> confirmAndSignOut(BuildContext context) async {
  var pending = 0;
  try {
    pending = await PosDataService.instance.getPendingSyncCount();
  } catch (_) {
    pending = 0;
  }
  if (!context.mounted) return;

  final choice = await showDialog<_SignOutChoice>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(ctx.t('Sign out?')),
      content: Text(
        pending > 0
            ? ctx.t(
                'You have unsynced records on this device. Push to Cloud is optional, then you will be signed out.',
              )
            : ctx.t(
                'Push to Cloud is optional. After that you will be signed out.',
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, _SignOutChoice.cancel),
          child: Text(ctx.t('Cancel')),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, _SignOutChoice.signOut),
          child: Text(ctx.t('Sign out')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, _SignOutChoice.pushThenSignOut),
          child: Text(ctx.t('Push to Cloud')),
        ),
      ],
    ),
  );

  if (choice == null || choice == _SignOutChoice.cancel) return;
  if (!context.mounted) return;

  if (choice == _SignOutChoice.pushThenSignOut) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Row(
          children: [
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2.4),
            ),
            const SizedBox(width: 14),
            Expanded(child: Text(ctx.t('Pushing to cloud…'))),
          ],
        ),
      ),
    );
    try {
      final online = await PosDataService.instance.checkOnline();
      if (online) {
        await PosDataService.instance.syncAllPending();
      }
    } catch (_) {
      // Local queues stay on device; logout still continues.
    }
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  await AuthController.instance.logout();
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const SignInPage()),
    (_) => false,
  );
}
