import 'package:flutter/material.dart';
import '../controllers/auth_controller.dart';
import '../services/pos_data_service.dart';
import '../services/print_preference_service.dart';

Future<Map<String, bool>?> openChargeSettings(BuildContext context) async {
  final settings = await PosDataService.instance.getPosSettings();
  if (!context.mounted) return null;
  return Navigator.push<Map<String, bool>>(
    context,
    MaterialPageRoute(
      builder: (_) => AdditionalChargesScreen(
        initial: PrintPreferenceService.flags(settings),
        save: (values) => PrintPreferenceService.instance.saveCharges(
          AuthController.instance.session?.accessToken ?? '',
          values,
        ),
      ),
    ),
  );
}

class AdditionalChargesScreen extends StatefulWidget {
  const AdditionalChargesScreen({
    super.key,
    required this.initial,
    required this.save,
  });
  final Map<String, bool> initial;
  final Future<void> Function(Map<String, bool>) save;
  @override
  State<AdditionalChargesScreen> createState() =>
      _AdditionalChargesScreenState();
}

class _AdditionalChargesScreenState extends State<AdditionalChargesScreen> {
  late final values = {...widget.initial};
  bool saving = false;
  Future<void> save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await widget.save(values);
      if (mounted) Navigator.pop(context, values);
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is StateError ? e.message : 'Could not save. Please try again.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xff0075ce);
    const icons = {
      'shipping': Icons.local_shipping_outlined,
      'packaging': Icons.inventory_2_outlined,
      'adjustment': Icons.add_circle_outline,
    };
    return PopScope(
      canPop: !saving,
      child: Scaffold(
        backgroundColor: const Color(0xfff5f7fa),
        appBar: AppBar(
          backgroundColor: Colors.white,
          title: const Text('Additional Charges'),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Choose which amounts you can enter at invoice checkout. These settings apply to your company.',
              style: TextStyle(color: Color(0xff475569), height: 1.5),
            ),
            const SizedBox(height: 18),
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final entry in PrintPreferenceService.labels.entries)
                    SwitchListTile(
                      secondary: Icon(icons[entry.key], color: blue),
                      activeThumbColor: blue,
                      title: Text(entry.value),
                      subtitle: entry.key == 'adjustment'
                          ? const Text('Add or subtract an amount')
                          : null,
                      value: values[entry.key] == true,
                      onChanged: saving
                          ? null
                          : (on) => setState(() => values[entry.key] = on),
                    ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: blue,
                minimumSize: const Size.fromHeight(50),
              ),
              onPressed:
                  saving ||
                      !values.keys.any((k) => values[k] != widget.initial[k])
                  ? null
                  : save,
              child: Text(saving ? 'Saving…' : 'Save changes'),
            ),
          ),
        ),
      ),
    );
  }
}
