import 'package:flutter/material.dart';
import '../core/utils/party_search.dart';

typedef SupplierChoice = Map<String, String>;
typedef CreateSupplier =
    Future<SupplierChoice> Function(String name, String phone);

Future<SupplierChoice?> pickSupplier(
  BuildContext context,
  List<SupplierChoice> suppliers,
  String selectedId, {
  required CreateSupplier create,
  Future<List<SupplierChoice>>? loading,
}) => showModalBottomSheet<SupplierChoice>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _SupplierPicker(
    suppliers: suppliers,
    selectedId: selectedId,
    create: create,
    loading: loading,
  ),
);

class _SupplierPicker extends StatefulWidget {
  const _SupplierPicker({
    required this.suppliers,
    required this.selectedId,
    required this.create,
    this.loading,
  });
  final List<SupplierChoice> suppliers;
  final String selectedId;
  final CreateSupplier create;
  final Future<List<SupplierChoice>>? loading;

  @override
  State<_SupplierPicker> createState() => _SupplierPickerState();
}

class _SupplierPickerState extends State<_SupplierPicker> {
  final search = TextEditingController();
  final name = TextEditingController();
  final phone = TextEditingController();
  List<SupplierChoice> available = [];
  List<SupplierChoice> results = [];
  bool adding = false;
  bool saving = false;
  bool loading = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _setSuppliers(widget.suppliers);
    if (widget.loading != null && available.isEmpty) {
      loading = true;
      _loadSuppliers();
    }
  }

  Future<void> _loadSuppliers() async {
    try {
      final rows = await widget.loading!;
      if (mounted) setState(() => _setSuppliers(rows));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _setSuppliers(List<SupplierChoice> rows) {
    available = [...rows]
      ..sort(
        (a, b) => a['name']!.toLowerCase().compareTo(b['name']!.toLowerCase()),
      );
    _filter();
  }

  void _filter() {
    final searchTerms = PartySearch(search.text);
    results = available
        .where(
          (s) => searchTerms.matches(
            [s['name'], s['code'], s['email']],
            phones: [s['phone']],
          ),
        )
        .toList();
  }

  Future<void> _save() async {
    if (saving) return;
    if (name.text.trim().isEmpty) {
      setState(() => error = 'Enter a supplier name.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final choice = await widget.create(name.text.trim(), phone.text.trim());
      if (mounted) Navigator.pop(context, choice);
    } catch (failure) {
      if (mounted) {
        setState(() {
          saving = false;
          error = failure.toString();
        });
      }
    }
  }

  @override
  void dispose() {
    search.dispose();
    name.dispose();
    phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return PopScope(
      canPop: !saving,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, keyboard + 12),
        child: SizedBox(
          height: (MediaQuery.sizeOf(context).height * .66 - keyboard / 2)
              .clamp(245.0, 560.0)
              .toDouble(),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      adding ? 'Add supplier' : 'Select supplier',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (!adding)
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('New supplier'),
                      onPressed: () => setState(() {
                        adding = true;
                        name.text = search.text.trim();
                      }),
                    ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (adding)
                Expanded(
                  child: ListView(
                    children: [
                      TextField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Supplier name',
                          errorText: error,
                        ),
                      ),
                      TextField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: saving ? null : _save,
                        child: Text(saving ? 'Saving…' : 'Save and select'),
                      ),
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() {
                                adding = false;
                                error = null;
                              }),
                        child: const Text('Back to suppliers'),
                      ),
                    ],
                  ),
                )
              else ...[
                TextField(
                  controller: search,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search by name, phone or code',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(_filter),
                ),
                if (loading) const LinearProgressIndicator(),
                Expanded(
                  child: ListView.builder(
                    itemCount: results.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return ListTile(
                          leading: const Icon(Icons.remove_circle_outline),
                          title: const Text('No supplier'),
                          onTap: () =>
                              Navigator.pop(context, <String, String>{}),
                        );
                      }
                      final supplier = results[index - 1];
                      return ListTile(
                        leading: const Icon(Icons.local_shipping_outlined),
                        title: Text(supplier['name']!),
                        subtitle: supplier['phone']?.isNotEmpty == true
                            ? Text(supplier['phone']!)
                            : null,
                        trailing: supplier['id'] == widget.selectedId
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => Navigator.pop(context, supplier),
                      );
                    },
                  ),
                ),
                if (!loading && results.isEmpty)
                  const Text('No matching suppliers'),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
