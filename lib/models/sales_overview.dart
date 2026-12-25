import '../core/utils/business_day.dart';

/// One company's aggregate values, with no invoice or customer records.
class SalesOverview {
  SalesOverview._(this.totalPaisa, this.count, this.units, this._daily);

  final int totalPaisa;
  final int count;
  final double units;
  final Map<String, int> _daily;

  static String _key(DateTime date) => '${date.year}-${date.month}-${date.day}';

  factory SalesOverview.fromSales(
    Iterable<({DateTime? date, double amount, double units})> rows,
  ) {
    final daily = <String, int>{};
    var total = 0, count = 0;
    var units = 0.0;
    for (final row in rows) {
      final paisa = (row.amount * 100).round();
      total += paisa;
      count++;
      units += row.units;
      final date = row.date;
      if (date == null) continue;
      final key = _key(BusinessDay.periodStart(date.toLocal()));
      daily[key] = (daily[key] ?? 0) + paisa;
    }
    return SalesOverview._(total, count, units, daily);
  }

  Map<String, dynamic> toJson() => {
    'total': totalPaisa,
    'count': count,
    'units': units,
    'daily': _daily,
  };

  factory SalesOverview.fromJson(Map<String, dynamic> data) => SalesOverview._(
    data['total'] as int,
    data['count'] as int,
    (data['units'] as num).toDouble(),
    Map<String, int>.from(data['daily'] as Map),
  );

  /// Cumulative totals at up to four business dates plus the starting point.
  List<({DateTime? date, double amount})> get history {
    final dates = _daily.keys.map((key) {
      final parts = key.split('-').map(int.parse).toList();
      return DateTime(parts[0], parts[1], parts[2]);
    }).toList()..sort();
    final points = <({DateTime? date, double amount})>[(date: null, amount: 0)];
    final stride = (dates.length / 4).ceil();
    var running = 0;
    for (final (i, date) in dates.indexed) {
      running += _daily[_key(date)]!;
      if ((i + 1) % stride == 0 || i == dates.length - 1) {
        points.add((date: date, amount: running / 100));
      }
    }
    // Undated invoices still belong in the total, never in today's sales.
    if (running != totalPaisa || dates.isEmpty) {
      points.add((date: null, amount: totalPaisa / 100));
    }
    return points;
  }

  /// Group on read so the chart rolls over even when the device is offline.
  ({double today, double yesterday, List<double> week, List<double> month})
  periods(DateTime now) {
    final day = BusinessDay.periodStart(now.toLocal());
    int at(int d) => _daily[_key(DateTime(day.year, day.month, d))] ?? 0;
    final month = List<double>.filled(
      (DateTime(day.year, day.month + 1, 0).day / 7).ceil(),
      0,
    );
    for (var d = 1; d <= day.day; d++) {
      month[(d - 1) ~/ 7] += at(d) / 100;
    }
    return (
      today: at(day.day) / 100,
      yesterday: at(day.day - 1) / 100,
      week: List.generate(
        7,
        (i) => i < day.weekday ? at(day.day - day.weekday + 1 + i) / 100 : 0.0,
      ),
      month: month,
    );
  }
}
