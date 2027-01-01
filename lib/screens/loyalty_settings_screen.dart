import 'package:flutter/material.dart';
import '../core/database/local_db.dart';
import '../services/pos_data_service.dart';
import '../widgets/customer_input_decoration.dart';
import '../widgets/pos_section_page.dart';

class LoyaltySettingsScreen extends StatefulWidget {
  const LoyaltySettingsScreen({super.key});

  @override
  State<LoyaltySettingsScreen> createState() => _LoyaltySettingsScreenState();
}

class _LoyaltySettingsScreenState extends State<LoyaltySettingsScreen> {
  final form = GlobalKey<FormState>();
  final spend = TextEditingController();
  final points = TextEditingController();
  final minimum = TextEditingController();
  final example = TextEditingController(text: '1000');
  late final String company = LocalDb.instance.activeCompanyId;
  bool enabled = true, loaded = false, saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final settings = await LocalDb.instance.getPosSettings();
    if (!mounted) return;
    final rule = settings['loyaltyRule'] as Map? ?? const {};
    spend.text = '${rule['spendAmount'] ?? 1}';
    points.text = '${rule['points'] ?? 1}';
    minimum.text = '${rule['minimumSale'] ?? 0}';
    setState(() {
      enabled = rule['enabled'] != false;
      loaded = true;
    });
  }

  @override
  void dispose() {
    for (final controller in [spend, points, minimum, example]) {
      controller.dispose();
    }
    super.dispose();
  }

  int? cents(String raw) {
    if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(raw.trim())) return null;
    final n = double.parse(raw.trim());
    return n <= 1000000000 ? (n * 100).round() : null;
  }

  int? get award {
    if (!enabled) return 0;
    final block = cents(spend.text),
        threshold = cents(minimum.text),
        total = cents(example.text);
    final rate = int.tryParse(points.text.trim());
    if (block == null ||
        block == 0 ||
        threshold == null ||
        total == null ||
        rate == null ||
        rate < 1 ||
        rate > 1000000)
      return null;
    return total < threshold ? 0 : (total ~/ block) * rate;
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (company != LocalDb.instance.activeCompanyId)
        throw StateError('Reopen settings for the active company.');
      await PosDataService.instance.saveCompanySettings({
        'loyaltyRule': {
          'enabled': enabled,
          'spendAmount': cents(spend.text)! / 100,
          'points': int.parse(points.text.trim()),
          'minimumSale': cents(minimum.text)! / 100,
        },
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Loyalty rule saved for this company')),
      );
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget field(
    String label,
    TextEditingController controller, {
    bool whole = false,
    bool zero = false,
    bool preview = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        enabled: !saving,
        keyboardType: TextInputType.numberWithOptions(decimal: !whole),
        decoration: customerInputDecoration().copyWith(labelText: label),
        onChanged: (_) => setState(() {}),
        validator: preview
            ? null
            : (raw) {
                if (whole) {
                  final n = int.tryParse(raw?.trim() ?? '');
                  return n == null || n < 1 || n > 1000000
                      ? 'Enter 1 to 1,000,000 whole points.'
                      : null;
                }
                final value = cents(raw ?? '');
                return value == null || (!zero && value == 0)
                    ? 'Enter a ${zero ? "non-negative" : "positive"} amount with up to two decimal places.'
                    : null;
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => PosSectionPage(
    title: 'Loyalty points',
    child: !loaded
        ? const Center(child: CircularProgressIndicator())
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 580),
                  child: Container(
                    decoration: PosSectionPage.panel,
                    padding: const EdgeInsets.all(18),
                    child: Form(
                      key: form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile.adaptive(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Earn loyalty points',
                              style: TextStyle(
                                color: PosSectionPage.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: const Text(
                              'Award points when a sale is completed for a customer.',
                            ),
                            value: enabled,
                            onChanged: saving
                                ? null
                                : (v) => setState(() => enabled = v),
                          ),
                          const Divider(height: 28),
                          field('For every amount spent', spend),
                          field('Points awarded', points, whole: true),
                          field('Minimum invoice total', minimum, zero: true),
                          const Text(
                            'Each invoice earns points for whole spending blocks. Use 0 for no minimum.',
                          ),
                          const Divider(height: 32),
                          field(
                            'Example invoice total',
                            example,
                            preview: true,
                          ),
                          Text(
                            award == null
                                ? 'Enter valid amounts to preview the award.'
                                : 'Points earned on this invoice: $award',
                            style: const TextStyle(
                              color: PosSectionPage.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 14),
                              child: Text(
                                error!,
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const SizedBox(height: 20),
                          FilledButton(
                            onPressed: saving ? null : save,
                            child: Text(
                              saving ? 'Saving…' : 'Save earning rule',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
  );
}
