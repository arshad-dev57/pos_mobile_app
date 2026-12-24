import 'package:bisonstechs_pos_mobile/services/whatsapp_share_service.dart';
import 'package:flutter/material.dart';

Future<void> showWhatsAppShareSheet({
  required BuildContext context,
  required String title,
  required String message,
  String phone = '',
  String note = 'WhatsApp chat will open with this message.',
  Future<void> Function()? beforeSend,
}) async {
  final enabled = await WhatsAppShareService.instance.isEnabled();
  if (!context.mounted) return;
  if (!enabled) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Enable WhatsApp in Settings first'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  final phoneCtrl = TextEditingController(text: phone);
  final msgCtrl = TextEditingController(text: message);
  var sending = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          return Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE5EAF3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'WhatsApp number',
                      hintText: '03XXXXXXXXX',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: msgCtrl,
                    minLines: 5,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'Message',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: sending ? null : () => Navigator.pop(ctx),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF128C7E),
                          ),
                          onPressed: sending
                              ? null
                              : () async {
                                  setLocal(() => sending = true);
                                  try {
                                    if (beforeSend != null) await beforeSend();
                                    await WhatsAppShareService.instance.openChat(
                                      phone: phoneCtrl.text,
                                      message: msgCtrl.text,
                                    );
                                    if (ctx.mounted) Navigator.pop(ctx);
                                  } catch (err) {
                                    if (ctx.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('$err'),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  } finally {
                                    if (ctx.mounted) {
                                      setLocal(() => sending = false);
                                    }
                                  }
                                },
                          child: Text(sending ? 'Opening…' : 'Open WhatsApp'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  phoneCtrl.dispose();
  msgCtrl.dispose();
}
