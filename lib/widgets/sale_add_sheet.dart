import 'item_options.dart';
import 'pos_image.dart';
import 'package:flutter/material.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';

class SaleAddSheet extends StatefulWidget {
  const SaleAddSheet({
    super.key,
    required this.categories,
    required this.onSave,
    this.initialCategory,
    this.initialName = '',
    this.taxEnabled,
  });

  final Map<String, String> categories;
  final String? initialCategory;
  final String initialName;
  // Category creation doesn't require a tax lookup.
  final Future<bool?>? taxEnabled;
  final Future<void> Function(Map<String, dynamic>) onSave;

  @override
  State<SaleAddSheet> createState() => _SaleAddSheetState();
}

class _SaleAddSheetState extends State<SaleAddSheet> {
  static const blue = Color(0xFF0075CE);
  final form = GlobalKey<FormState>();
  bool get item => widget.taxEnabled != null;
  late String category = widget.initialCategory ?? '';
  String name = '', description = '', image = '';
  double price = 0, tax = 0;
  final options = ItemOptions();
  final priceController = TextEditingController();

  @override
  void dispose() {
    options.dispose();
    priceController.dispose();
    super.dispose();
  }

  bool busy = false;
  String? error;

  Future<void> save(bool taxable) async {
    if (busy || !form.currentState!.validate()) return;
    form.currentState!.save();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onSave({
        'name': name,
        if (item) ...{
          if (image.isNotEmpty) ...{'image': image, 'mainImage': image},
          if (category.isNotEmpty) 'categoryId': category,
          ...options.fields,
          'sellingPrice': price,
          if (taxable) 'taxRate': tax,
        } else
          'description': description,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Could not save. Please try again.';
        });
      }
    }
  }

  InputDecoration field(String label, IconData icon) => InputDecoration(
    labelText: context.t(label),
    prefixIcon: Icon(icon, size: 20, color: blue),
    filled: true,
    fillColor: const Color(0xFFF8FAFD),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: Color(0xFFDCE3EC)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: blue, width: 1.5),
    ),
  );

  Widget amount({bool rate = false}) => TextFormField(
    controller: rate ? null : priceController,
    initialValue: rate ? '0' : null,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    decoration: field(
      rate ? 'Tax rate (%)' : 'Selling price (Rs) / ${options.sale}',
      rate ? Icons.percent : Icons.payments_outlined,
    ),
    validator: (input) {
      final text = input?.trim() ?? '';
      final n = double.tryParse(text);
      if (n == null ||
          !n.isFinite ||
          n < 0 ||
          (rate && n > 100) ||
          !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
        return rate
            ? 'Enter a rate from 0 to 100'
            : 'Enter a price with up to 2 decimals';
      }
      return null;
    },
    onSaved: (v) {
      if (rate) {
        tax = double.parse(v!);
      } else {
        price = double.parse(v!);
      }
    },
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<bool?>(
    future: widget.taxEnabled,
    builder: (context, snapshot) {
      final waiting = item && snapshot.connectionState != ConnectionState.done;
      final taxable = snapshot.data == true;
      return PopScope(
        canPop: !busy,
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Form(
                key: form,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: const Color(0xFFE6F3FF),
                          child: Icon(
                            item
                                ? Icons.inventory_2_outlined
                                : Icons.category_outlined,
                            color: blue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            context.t(item ? 'Add Item' : 'Add Category'),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: context.t('Cancel'),
                          onPressed: busy ? null : () => Navigator.pop(context),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      initialValue: widget.initialName,
                      decoration: field(
                        item ? 'Item name' : 'Category name',
                        Icons.label_outline,
                      ),
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        final value = v?.trim().toLowerCase() ?? '';
                        if (value.isEmpty) {
                          return item
                              ? 'Enter an item name'
                              : 'Enter a category name';
                        }
                        if (!item &&
                            (value == 'deals' ||
                                value == 'all' ||
                                widget.categories.values.any(
                                  (c) => c.trim().toLowerCase() == value,
                                ))) {
                          return 'Choose a different category name';
                        }
                        return null;
                      },
                      onSaved: (v) => name = v!.trim(),
                    ),
                    const SizedBox(height: 16),
                    if (item) ...[
                      TextButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                final selected =
                                    await PosImageHelper.pickImageWithSheet(
                                      context,
                                      hasExisting: image.isNotEmpty,
                                    );
                                if (mounted && selected != null) {
                                  setState(() => image = selected);
                                }
                              },
                        icon: image.isEmpty
                            ? const Icon(Icons.add_a_photo_outlined)
                            : SizedBox.square(
                                dimension: 40,
                                child: PosImageView(
                                  source: image,
                                  fallback: const Icon(Icons.image),
                                ),
                              ),
                        label: Text(
                          image.isEmpty ? 'Add photo' : 'Change photo',
                        ),
                      ),
                      DropdownButtonFormField<String>(
                        initialValue: category,
                        isExpanded: true,
                        decoration: field('Category', Icons.folder_outlined),
                        items: [
                          DropdownMenuItem(
                            value: '',
                            child: Text(context.t('Uncategorized')),
                          ),
                          for (final entry in widget.categories.entries)
                            DropdownMenuItem(
                              value: entry.key,
                              child: Text(
                                entry.value,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => category = v ?? '',
                      ),
                      const SizedBox(height: 16),
                      ItemCodes(options),
                      ItemUnits(
                        options,
                        priceController,
                        onChanged: () => setState(() {}),
                      ),
                      amount(),
                      if (taxable) ...[
                        const SizedBox(height: 16),
                        amount(rate: true),
                      ],
                      if (waiting)
                        const Padding(
                          padding: EdgeInsets.only(top: 14),
                          child: LinearProgressIndicator(),
                        )
                      else if (snapshot.data == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text(
                            'Tax setting unavailable. Saving will omit the tax rate.',
                          ),
                        ),
                    ] else
                      TextFormField(
                        decoration: field(
                          'Description (optional)',
                          Icons.notes_rounded,
                        ),
                        minLines: 2,
                        maxLines: 4,
                        onSaved: (v) => description = v?.trim() ?? '',
                      ),
                    if (error != null)
                      Text(
                        error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    const SizedBox(height: 22),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: blue,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: busy || waiting ? null : () => save(taxable),
                      child: Text(
                        context.t(
                          busy
                              ? 'Saving…'
                              : item
                              ? 'Save Item'
                              : 'Save Category',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
