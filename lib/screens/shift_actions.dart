import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/open_shif_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared Close / Suspend shift actions used from dashboard sidebar + profile.
class ShiftActions {
  ShiftActions._();

  static Future<Map<String, dynamic>?> activeShift() =>
      LocalDb.instance.getActiveShift();

  static Future<void> goToOpenShift(BuildContext context) {
    return Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OpenShiftPage()),
      (_) => false,
    );
  }

  /// Dialog: enter counted drawer cash → close shift → open-shift screen.
  static Future<bool> promptCloseShift(BuildContext context) async {
    final shift = await activeShift();
    if (shift == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No active shift to close')),
        );
      }
      return false;
    }

    final shiftId = (shift['id'] ?? '').toString();
    if (shiftId.isEmpty) return false;

    final opening =
        double.tryParse('${shift['openingCash'] ?? 0}') ?? 0;
    final cashCtrl = TextEditingController(
      text: opening == opening.roundToDouble()
          ? opening.toStringAsFixed(0)
          : opening.toStringAsFixed(2),
    );
    final notesCtrl = TextEditingController();
    var submitting = false;

    if (!context.mounted) {
      cashCtrl.dispose();
      notesCtrl.dispose();
      return false;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: !submitting,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Close shift'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Count the cash in your drawer and enter the total.',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: cashCtrl,
                      enabled: !submitting,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9.]'),
                        ),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Actual cash in drawer',
                        prefixText: 'PKR ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: notesCtrl,
                      enabled: !submitting,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: submitting ? null : () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final raw = cashCtrl.text.trim();
                          final actual = double.tryParse(raw);
                          if (actual == null || actual < 0) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Enter a valid cash amount'),
                              ),
                            );
                            return;
                          }
                          setLocal(() => submitting = true);
                          final res =
                              await PosDataService.instance.closeActiveShift(
                            shiftId,
                            {
                              'actualCash': actual,
                              'notes': notesCtrl.text.trim(),
                            },
                          );
                          if (!ctx.mounted) return;
                          if (!res.success) {
                            setLocal(() => submitting = false);
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  res.message.isNotEmpty
                                      ? res.message
                                      : 'Could not close shift',
                                ),
                              ),
                            );
                            return;
                          }
                          Navigator.pop(ctx, true);
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Close shift'),
                ),
              ],
            );
          },
        );
      },
    );

    cashCtrl.dispose();
    notesCtrl.dispose();

    if (confirmed == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shift closed')),
      );
      await goToOpenShift(context);
      return true;
    }
    return false;
  }

  static Future<bool> promptSuspendShift(BuildContext context) async {
    final shift = await activeShift();
    if (shift == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No active shift to suspend')),
        );
      }
      return false;
    }
    final shiftId = (shift['id'] ?? '').toString();
    if (shiftId.isEmpty) return false;
    if (!context.mounted) return false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suspend shift?'),
        content: const Text(
          'You can resume this shift later from the terminal screen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Suspend'),
          ),
        ],
      ),
    );
    if (ok != true) return false;

    final res = await PosDataService.instance.suspendActiveShift(shiftId);
    if (!context.mounted) return false;
    if (!res.success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            res.message.isNotEmpty ? res.message : 'Could not suspend shift',
          ),
        ),
      );
      return false;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Shift suspended')),
    );
    await goToOpenShift(context);
    return true;
  }
}
