import 'package:flutter/material.dart';

import '../services/pos_data_service.dart';

class PosBinScreen extends StatefulWidget {
  const PosBinScreen({super.key, required this.kind});

  final String kind;

  @override
  State<PosBinScreen> createState() => _PosBinScreenState();
}

class _PosBinScreenState extends State<PosBinScreen> {
  final service = PosDataService.instance;
  late Future<List<Map<String, dynamic>>> entries = service.listBin(
    widget.kind,
  );
  bool busy = false;
  String? error;

  void refresh() {
    final next = service.listBin(widget.kind);
    setState(() {
      entries = next;
    });
  }

  Future<void> change(Map<String, dynamic> row, {required bool restore}) async {
    if (busy) return;
    if (!restore) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Permanently delete?'),
          content: Text('“${row['label']}” can no longer be restored.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Delete permanently'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted || busy) return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await service.changeBin(
        widget.kind,
        row['entityId'].toString(),
        restore: restore,
      );
      if (mounted) refresh();
    } catch (failure) {
      if (mounted) setState(() => error = failure.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.kind == 'sales' ? 'Sales Bin' : 'Items Bin'),
      actions: [
        IconButton(
          tooltip: 'Refresh',
          onPressed: busy ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        if (busy) const LinearProgressIndicator(),
        if (error != null)
          Padding(padding: const EdgeInsets.all(12), child: Text(error!)),
        Expanded(
          child: FutureBuilder(
            future: entries,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('${snapshot.error}'));
              }
              final rows = snapshot.data!;
              if (rows.isEmpty) {
                return const Center(child: Text('Bin is empty.'));
              }
              return ListView.builder(
                itemCount: rows.length,
                itemBuilder: (context, index) {
                  final row = rows[index];
                  final date = DateTime.tryParse(
                    '${row['deletedAt']}',
                  )?.toLocal();
                  return ListTile(
                    title: Text('${row['label']}'),
                    subtitle: date == null
                        ? null
                        : Text(
                            MaterialLocalizations.of(
                              context,
                            ).formatShortDate(date),
                          ),
                    trailing: PopupMenuButton<bool>(
                      enabled: !busy,
                      onSelected: (restore) => change(row, restore: restore),
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: true, child: Text('Restore')),
                        PopupMenuItem(
                          value: false,
                          child: Text('Delete permanently'),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}
