import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/open_shif_screen.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/shift_summary_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared Close / Suspend shift actions used from dashboard sidebar + profile.
class ShiftActions {
  ShiftActions._();

  static const _ink = Color(0xFF111111);
  static const _muted = Color(0xFF8E8E93);
  static const _line = Color(0xFFEAEAEE);
  static const _bg = Color(0xFFF7F7F8);
  static const _green = Color(0xFF22C55E);
  static const _red = Color(0xFFEF4444);

  static Future<Map<String, dynamic>?> activeShift() =>
      LocalDb.instance.getActiveShift();

  static Future<void> goToOpenShift(BuildContext context) {
    return Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OpenShiftPage()),
      (_) => false,
    );
  }

  static String _money(double v) {
    final neg = v < 0;
    final abs = v.abs();
    final fixed = abs.toStringAsFixed(abs == abs.roundToDouble() ? 0 : 2);
    final parts = fixed.split('.');
    final buf = StringBuffer();
    final intPart = parts[0];
    for (var i = 0; i < intPart.length; i++) {
      if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
      buf.write(intPart[i]);
    }
    return '${neg ? '-' : ''}PKR $buf${parts.length > 1 ? '.${parts[1]}' : ''}';
  }

  static String _shortTime(DateTime d) {
    final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final mm = d.minute.toString().padLeft(2, '0');
    final ap = d.hour < 12 ? 'AM' : 'PM';
    return '$hh:$mm $ap';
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

    final shiftId = (shift['id'] ?? shift['_id'] ?? '').toString();
    if (shiftId.isEmpty) return false;

    ShiftSummary? summary;
    try {
      summary = await ShiftSummaryService.instance.buildFromShiftMap(shift);
    } catch (_) {
      summary = null;
    }

    final expected = summary?.expectedCash ??
        (double.tryParse('${shift['openingCash'] ?? 0}') ?? 0);
    final cashCtrl = TextEditingController(
      text: expected == expected.roundToDouble()
          ? expected.toStringAsFixed(0)
          : expected.toStringAsFixed(2),
    );
    final notesCtrl = TextEditingController();
    var submitting = false;
    var exporting = false;

    if (!context.mounted) {
      cashCtrl.dispose();
      notesCtrl.dispose();
      return false;
    }

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final actual = double.tryParse(cashCtrl.text.trim());
            final live = summary?.copyWith(
              actualCash: actual,
              status: 'Closing',
            );
            final media = MediaQuery.of(ctx);
            final sheetH = media.size.height * 0.92;

            Future<void> downloadPdf() async {
              if (exporting) return;
              setLocal(() => exporting = true);
              try {
                final base = summary ??
                    await ShiftSummaryService.instance
                        .buildFromShiftMap(shift);
                final withActual = base.copyWith(
                  actualCash: actual,
                  closedAt: DateTime.now(),
                  status: 'Closing',
                );
                final res =
                    await ShiftSummaryService.instance.exportPdf(withActual);
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(
                    content: Text(
                      res.shared
                          ? 'Shift summary PDF ready'
                          : 'Saved PDF: ${res.filePath}',
                    ),
                  ),
                );
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(
                  SnackBar(content: Text('PDF failed: $e')),
                );
              } finally {
                if (ctx.mounted) setLocal(() => exporting = false);
              }
            }

            Widget kpi({
              required String label,
              required String value,
              Color? tint,
              Color? valueColor,
            }) {
              return Expanded(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                  decoration: BoxDecoration(
                    color: tint ?? _bg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: _muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: valueColor ?? _ink,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return SizedBox(
              height: sheetH,
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Close shift',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: _ink,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Opening → sales → expected cash',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: _muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: submitting
                              ? null
                              : () => Navigator.pop(ctx, false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  if (live != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(
                        '${live.cashier} · ${live.terminal}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _muted,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: ListView(
                      padding: EdgeInsets.fromLTRB(
                        20,
                        0,
                        20,
                        16 + media.viewInsets.bottom,
                      ),
                      children: [
                        if (live != null) ...[
                          Row(
                            children: [
                              kpi(
                                label: 'Started with',
                                value: _money(live.openingCash),
                                tint: const Color(0xFFFDF196),
                              ),
                              const SizedBox(width: 10),
                              kpi(
                                label: 'Sales',
                                value:
                                    '${live.salesCount} · ${_money(live.salesTotal)}',
                                tint: const Color(0xFFBCE3F7),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              kpi(
                                label: 'Cash sales',
                                value: _money(live.cashSales),
                                tint: const Color(0xFFC9F2A8),
                              ),
                              const SizedBox(width: 10),
                              kpi(
                                label: 'Expected in drawer',
                                value: _money(live.expectedCash),
                                tint: const Color(0xFFC5B9F5),
                              ),
                            ],
                          ),
                          if (actual != null) ...[
                            const SizedBox(height: 10),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: (actual - live.expectedCash).abs() < 0.01
                                    ? const Color(0xFFE8F9EE)
                                    : const Color(0xFFFDECEC),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color:
                                      (actual - live.expectedCash).abs() < 0.01
                                          ? _green.withValues(alpha: 0.35)
                                          : _red.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Difference',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _muted,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _money(actual - live.expectedCash),
                                          style: TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: (actual - live.expectedCash)
                                                        .abs() <
                                                    0.01
                                                ? _green
                                                : _red,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'Opening ${_money(live.openingCash)}\n'
                                    '+ Cash sales ${_money(live.cashSales)}',
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      height: 1.35,
                                      color: _muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  'Sales this shift',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: _ink,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: submitting || exporting
                                    ? null
                                    : downloadPdf,
                                icon: exporting
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.picture_as_pdf_outlined,
                                        size: 18,
                                      ),
                                label: Text(
                                  exporting ? 'PDF…' : 'Download PDF',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _line),
                            ),
                            child: live.sales.isEmpty
                                ? const Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text(
                                      'No sales found after this shift started.',
                                      style: TextStyle(color: _muted),
                                    ),
                                  )
                                : Column(
                                    children: [
                                      for (var i = 0;
                                          i < live.sales.length;
                                          i++) ...[
                                        if (i > 0)
                                          const Divider(
                                            height: 1,
                                            color: _line,
                                          ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 12,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      live.sales[i].invoice,
                                                      style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        fontSize: 13.5,
                                                        color: _ink,
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      '${_shortTime(live.sales[i].at)} · ${live.sales[i].method}'
                                                      '${live.sales[i].customer.isEmpty ? '' : ' · ${live.sales[i].customer}'}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        color: _muted,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                _money(live.sales[i].amount),
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 13.5,
                                                  color: _ink,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                          ),
                          const SizedBox(height: 18),
                        ] else
                          const Padding(
                            padding: EdgeInsets.only(bottom: 16),
                            child: Text(
                              'Could not load shift summary. You can still enter closing cash.',
                              style: TextStyle(color: _muted),
                            ),
                          ),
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
                          onChanged: (_) => setLocal(() {}),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: InputDecoration(
                            labelText: 'Actual cash in drawer',
                            prefixText: 'PKR ',
                            filled: true,
                            fillColor: _bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _line),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _line),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: _ink,
                                width: 1.4,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: notesCtrl,
                          enabled: !submitting,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'Notes (optional)',
                            filled: true,
                            fillColor: _bg,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _line),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(color: _line),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: submitting
                                  ? null
                                  : () => Navigator.pop(ctx, false),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                foregroundColor: _ink,
                                side: const BorderSide(color: _line),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: FilledButton(
                              onPressed: submitting
                                  ? null
                                  : () async {
                                      final raw = cashCtrl.text.trim();
                                      final parsed = double.tryParse(raw);
                                      if (parsed == null || parsed < 0) {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Enter a valid cash amount',
                                            ),
                                          ),
                                        );
                                        return;
                                      }
                                      setLocal(() => submitting = true);
                                      final res = await PosDataService.instance
                                          .closeActiveShift(
                                        shiftId,
                                        {
                                          'actualCash': parsed,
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
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                                backgroundColor: _ink,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              child: submitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Close shift',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
