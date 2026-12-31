import 'package:flutter/material.dart';

import '../core/utils/product_uom.dart';
import '../services/pos_data_service.dart';

class UnitsScreen extends StatefulWidget {
  const UnitsScreen({super.key});

  @override
  State<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitGroup {
  _UnitGroup(this.base);
  final String base;
  final List<({String unit, String factor})> conversions = [];
}

class _UnitsScreenState extends State<UnitsScreen> {
  late Future<List<_UnitGroup>> entries = _load();
  String query = '';

  @override
  void initState() {
    super.initState();
    _refreshOnOpen();
  }

  Future<void> _refreshOnOpen() async {
    final initial = entries;
    await PosDataService.instance.refreshProductCatalog();
    if (mounted && identical(entries, initial)) {
      _reload();
    }
  }

  void _reload({bool sync = false}) {
    final next = _load(sync: sync);
    setState(() {
      entries = next;
    });
  }

  Future<List<_UnitGroup>> _load({bool sync = false}) async {
    final service = PosDataService.instance;
    if (sync) await service.refreshProductCatalog();
    final lines = catalogUnitEquations(await service.loadProducts(limit: null));
    final groups = <String, _UnitGroup>{};
    final re = RegExp(r'^1 (.+?) = ([\d.]+) (.+)$');
    for (final line in lines) {
      final match = re.firstMatch(line);
      if (match == null) {
        final base = line.replaceFirst('1 ', '').trim();
        if (base.isNotEmpty) {
          groups.putIfAbsent(base, () => _UnitGroup(base));
        }
      } else {
        groups
            .putIfAbsent(match[3]!, () => _UnitGroup(match[3]!))
            .conversions
            .add((unit: match[1]!, factor: match[2]!));
      }
    }
    final list = groups.values.toList()
      ..sort((a, b) => a.base.toLowerCase().compareTo(b.base.toLowerCase()));
    for (final group in list) {
      group.conversions.sort(
        (a, b) => a.unit.toLowerCase().compareTo(b.unit.toLowerCase()),
      );
    }
    return list;
  }

  bool _matches(_UnitGroup group) {
    if (query.isEmpty) return true;
    if (group.base.toLowerCase().contains(query)) return true;
    return group.conversions.any((c) => c.unit.toLowerCase().contains(query));
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    surfaceTintColor: Colors.white,
    shadowColor: Colors.black38,
    elevation: 3,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    clipBehavior: Clip.antiAlias,
    child: child,
  );

  Widget _groupCard(_UnitGroup group) {
    const ink = Color(0xff171a21);
    const hint = Color(0xff767a8a);
    return _panel(
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xffedf6ff),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.straighten,
                    color: Color(0xff0a7ee6),
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    group.base,
                    style: const TextStyle(
                      color: ink,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xffd2f3ea),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    group.conversions.isEmpty
                        ? 'Base unit'
                        : '${group.conversions.length} conversion${group.conversions.length == 1 ? '' : 's'}',
                    style: const TextStyle(
                      color: Color(0xff008c69),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            for (final c in group.conversions)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 46),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '1 ${c.unit}',
                        style: const TextStyle(
                          color: ink,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      TextSpan(
                        text: '  =  ${c.factor} ${group.base}',
                        style: const TextStyle(color: hint, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            if (group.conversions.isNotEmpty) const SizedBox(height: 2),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffe5f3ff),
    appBar: AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      foregroundColor: const Color(0xff171a21),
      titleSpacing: 0,
      centerTitle: false,
      title: const Text(
        'Units',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
      ),
      actions: [
        IconButton(
          tooltip: 'Refresh units',
          onPressed: () => _reload(sync: true),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xff89c8ff), Color(0xffe5f3ff)],
          stops: [0, .12],
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(9, 12, 9, 10),
            child: _panel(
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search units',
                  hintStyle: TextStyle(fontSize: 14),
                  prefixIcon: Icon(Icons.search, size: 20),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                onChanged: (value) =>
                    setState(() => query = value.trim().toLowerCase()),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<_UnitGroup>>(
              future: entries,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(
                    child: Text('Could not load units. Refresh to try again.'),
                  );
                }
                final matches = snapshot.data!.where(_matches).toList();
                if (matches.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.straighten,
                          size: 44,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No units found.',
                          style: TextStyle(
                            color: Color(0xff767a8a),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(9, 2, 9, 24),
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 11),
                  itemBuilder: (_, index) => _groupCard(matches[index]),
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
