import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';

class CartCustomerSearch extends StatefulWidget {
  const CartCustomerSearch({
    super.key,
    required this.controller,
    required this.decoration,
    required this.search,
    required this.onSelected,
    this.createCustomer,
    this.onBalance,
    this.onRecord,
  });

  final Future<Map<String, dynamic>> Function(String name, String phone)?
  createCustomer;
  final ValueChanged<double?>? onBalance;
  final ValueChanged<Map<String, dynamic>>? onRecord;
  final TextEditingController controller;
  final InputDecoration decoration;
  final Future<List<Map<String, dynamic>>> Function(String) search;
  final void Function(String name, String? id) onSelected;

  @override
  State<CartCustomerSearch> createState() => _CartCustomerSearchState();
}

class _CartCustomerSearchState extends State<CartCustomerSearch> {
  Timer? debounce;
  String query = '';
  List<Map<String, dynamic>>? results;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(changed);
    changed();
  }

  @override
  void dispose() {
    debounce?.cancel();
    widget.controller.removeListener(changed);
    super.dispose();
  }

  void changed() {
    final text = widget.controller.text.trim();
    if (text == query) return;
    debounce?.cancel();
    setState(() {
      query = text;
      results = null;
      failed = false;
    });
    if (text.isEmpty) return;
    debounce = Timer(const Duration(milliseconds: 180), () async {
      try {
        final rows = await widget.search(text);
        if (mounted && query == text) setState(() => results = rows);
      } catch (_) {
        if (mounted && query == text) setState(() => failed = true);
      }
    });
  }

  void select(Map<String, dynamic> row) {
    final id = (row['id'] ?? row['_id'] ?? '').toString().trim();
    final name = (row['name'] ?? '').toString().trim();
    FocusScope.of(context).unfocus();
    widget.controller.clear();
    widget.onRecord?.call(row);
    widget.onBalance?.call(
      double.tryParse(
        '${row['accountBalance'] ?? row['outstandingBalance'] ?? row['receivableAmount'] ?? row['openingReceivable'] ?? ''}',
      ),
    );
    widget.onSelected(name.isEmpty ? 'Customer' : name, id.isEmpty ? null : id);
  }

  Future<void> addCustomer() async {
    FocusScope.of(context).unfocus();
    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      enableDrag: false,
      isDismissible: false,
      backgroundColor: Colors.white,
      builder: (_) =>
          _CustomerSheet(query: query, create: widget.createCustomer!),
    );
    if (mounted && saved != null) select(saved);
  }

  @override
  Widget build(BuildContext context) {
    final rows = results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: widget.controller,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) {
                  if (rows?.length == 1) select(rows!.single);
                },
                decoration: widget.decoration.copyWith(
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: widget.controller.clear,
                        ),
                ),
              ),
            ),
            if (widget.createCustomer != null) ...[
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: addCustomer,
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0075CE),
                  backgroundColor: const Color(0xFFE4F3FF),
                  side: const BorderSide(color: Color(0xFF0075CE)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  minimumSize: const Size(0, 48),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.person_add_alt_1_outlined, size: 18),
                    Text(
                      'Add Customer',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        if (query.isNotEmpty)
          if (failed)
            const Text('Unable to load customers. Try searching again.')
          else if (rows == null)
            const LinearProgressIndicator(minHeight: 2)
          else if (rows.isEmpty)
            Row(
              children: [
                const Expanded(child: Text('No matching customers')),
                TextButton(
                  onPressed: () => select({'name': query}),
                  child: const Text('Use name only'),
                ),
              ],
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 190),
              child: Material(
                color: Colors.white,
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  primary: false,
                  shrinkWrap: true,
                  itemCount: rows.length,
                  itemBuilder: (_, index) {
                    final row = rows[index];
                    final details =
                        [row['phone'], row['email'], row['customerNumber']]
                            .where(
                              (v) =>
                                  v != null && v.toString().trim().isNotEmpty,
                            )
                            .join(' · ');
                    return ListTile(
                      dense: true,
                      leading: const Icon(
                        Icons.person_outline,
                        color: Color(0xFF0075CE),
                      ),
                      title: Text(
                        '${row['name'] ?? 'Customer'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: details.isEmpty
                          ? null
                          : Text(
                              details,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      onTap: () => select(row),
                    );
                  },
                ),
              ),
            ),
      ],
    );
  }
}

class _CustomerSheet extends StatefulWidget {
  const _CustomerSheet({required this.query, required this.create});
  final String query;
  final Future<Map<String, dynamic>> Function(String, String) create;
  @override
  State<_CustomerSheet> createState() => _CustomerSheetState();
}

class _CustomerSheetState extends State<_CustomerSheet> {
  final form = GlobalKey<FormState>();
  static const blue = Color(0xFF0075CE);
  final nameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  String name = '', phone = '';
  String? error;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    final number = RegExp(r'^\+?[\d ()-]+$').hasMatch(widget.query);
    nameCtrl.text = number || widget.query.contains('@') ? '' : widget.query;
    phoneCtrl.text = number ? widget.query : '';
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> pickContact() async {
    try {
      var status = await FlutterContacts.permissions.check(PermissionType.read);
      if (status != PermissionStatus.granted &&
          status != PermissionStatus.limited) {
        status = await FlutterContacts.permissions.request(PermissionType.read);
      }
      if (status != PermissionStatus.granted &&
          status != PermissionStatus.limited) {
        setState(
          () => error = 'Contacts permission is needed to pick a contact.',
        );
        return;
      }
      final contact = await FlutterContacts.native.showPicker(
        properties: {ContactProperty.phone},
      );
      if (contact == null || !mounted) return;
      final number = contact.phones
          .map(
            (p) => (p.normalizedNumber?.isNotEmpty ?? false)
                ? p.normalizedNumber!
                : p.number,
          )
          .firstWhere((v) => v.trim().isNotEmpty, orElse: () => '');
      setState(() {
        if ((contact.displayName ?? '').trim().isNotEmpty) {
          nameCtrl.text = contact.displayName!.trim();
        }
        if (number.isNotEmpty) phoneCtrl.text = number;
        error = null;
      });
    } catch (_) {}
  }

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final result = await widget.create(name, phone);
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        saving = false;
        error = e is StateError && e.message.isNotEmpty
            ? e.message
            : 'Could not save customer. Please try again.';
      });
    }
  }

  InputDecoration field(String label, IconData icon) => InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, color: blue),
    filled: true,
    fillColor: const Color(0xFFF4FAFF),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFDADAE5)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !saving,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0xFFE4F3FF),
                        child: Icon(
                          Icons.person_add_alt_1_outlined,
                          color: blue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Add Customer',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Cancel',
                        onPressed: saving ? null : () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: nameCtrl,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: field(
                            'Customer name',
                            Icons.person_outline,
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter customer name'
                              : null,
                          onSaved: (v) => name = v!.trim(),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Pick from contacts',
                        onPressed: saving ? null : pickContact,
                        icon: const Icon(
                          Icons.contacts_outlined,
                          color: blue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: field('Phone number', Icons.phone_outlined),
                    validator: (v) {
                      final value = (v ?? '').replaceAll(RegExp(r'[ ()-]'), '');
                      return RegExp(r'^\+?\d{7,15}$').hasMatch(value)
                          ? null
                          : 'Enter a valid phone number';
                    },
                    onSaved: (v) => phone = v!.trim(),
                    onFieldSubmitted: (_) => save(),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: saving ? null : save,
                    child: Text(saving ? 'Saving…' : 'Save & Select'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
