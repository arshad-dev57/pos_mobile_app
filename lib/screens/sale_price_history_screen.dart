import 'package:flutter/material.dart';
import '../services/pos_data_service.dart';

/// Every recorded sale price for a product (newest first). Tapping a row
/// returns that price so the caller can drop it into the rate field.
class SalePriceHistoryScreen extends StatefulWidget {
  const SalePriceHistoryScreen({
    super.key,
    required this.productId,
    required this.productName,
  });
  final String productId;
  final String productName;

  @override
  State<SalePriceHistoryScreen> createState() => _SalePriceHistoryScreenState();
}

class _SalePriceHistoryScreenState extends State<SalePriceHistoryScreen> {
  static const _blue = Color(0xff0075ce);
  static const _text = Color(0xff222222);
  static const _grey = Color(0xff6f7785);
  late Future<List<Map<String, dynamic>>> _future = _load();

  Future<List<Map<String, dynamic>>> _load() =>
      PosDataService.instance.recentSalePrices(widget.productId, limit: 200);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff2f2f2),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _text,
        titleSpacing: 8,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sale price history',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Text(
              widget.productName,
              style: const TextStyle(fontSize: 12, color: _grey),
            ),
          ],
        ),
        shape: const Border(bottom: BorderSide(color: Color(0xffdddddd))),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Could not load price history.',
                    style: TextStyle(color: _grey),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: () => setState(() => _future = _load()),
                    child: const Text('Retry'),
                  ),
                ],
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final rows = snap.data!;
          if (rows.isEmpty) {
            return const Center(
              child: Text(
                'No recorded sales for this item yet.',
                style: TextStyle(color: _grey),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final v = rows[i];
              final price = (v['price'] as num).toDouble();
              final unit = '${v['unit'] ?? ''}'.trim();
              final date = '${v['date']}'.split('T').first;
              return Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.pop(context, price),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Invoice #${v['invoice']}',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                date,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Rs ${price.toStringAsFixed(2)}${unit.isEmpty ? '' : ' / $unit'}',
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: _blue,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
