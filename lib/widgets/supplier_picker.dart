import 'package:flutter/material.dart';
import '../core/utils/catalog_search.dart';

typedef SupplierChoice = Map<String, String>;

Future<SupplierChoice?> pickSupplier(
  BuildContext context,
  List<SupplierChoice> suppliers,
  String selectedId,
) {
  var ascending = true;
  var query = '';
  return showModalBottomSheet<SupplierChoice>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final results =
            suppliers.where((s) => matchesCatalog(s['name']!, query)).toList()
              ..sort(
                (a, b) =>
                    (ascending ? 1 : -1) *
                    compactSearch(
                      a['name']!,
                    ).compareTo(compactSearch(b['name']!)),
              );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .68,
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          hintText: 'Search suppliers',
                        ),
                        onChanged: (v) => update(() => query = v),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () => update(() => ascending = !ascending),
                      icon: const Icon(Icons.sort_by_alpha),
                      label: Text(ascending ? 'A–Z' : 'Z–A'),
                    ),
                  ],
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: results.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return ListTile(
                          title: const Text('No supplier'),
                          onTap: () =>
                              Navigator.pop(context, <String, String>{}),
                        );
                      }
                      final s = results[i - 1];
                      return ListTile(
                        title: Text(s['name']!),
                        trailing: s['id'] == selectedId
                            ? const Icon(Icons.check)
                            : null,
                        onTap: () => Navigator.pop(context, s),
                      );
                    },
                  ),
                ),
                if (results.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No matching suppliers'),
                  ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
