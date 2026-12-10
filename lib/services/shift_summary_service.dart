import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/report_export_service.dart';

class ShiftSaleLine {
  final String invoice;
  final DateTime at;
  final String method;
  final double amount;
  final String customer;

  const ShiftSaleLine({
    required this.invoice,
    required this.at,
    required this.method,
    required this.amount,
    this.customer = '',
  });
}

class ShiftSummary {
  final String shiftId;
  final String cashier;
  final String terminal;
  final String status;
  final DateTime openedAt;
  final DateTime? closedAt;
  final double openingCash;
  final double cashIn;
  final double cashOut;
  final double cashSales;
  final double nonCashSales;
  final double salesTotal;
  final int salesCount;
  final double expectedCash;
  final double? actualCash;
  final double? difference;
  final List<ShiftSaleLine> sales;
  final Map<String, double> paymentBreakdown;

  const ShiftSummary({
    required this.shiftId,
    required this.cashier,
    required this.terminal,
    required this.status,
    required this.openedAt,
    this.closedAt,
    required this.openingCash,
    this.cashIn = 0,
    this.cashOut = 0,
    required this.cashSales,
    required this.nonCashSales,
    required this.salesTotal,
    required this.salesCount,
    required this.expectedCash,
    this.actualCash,
    this.difference,
    this.sales = const [],
    this.paymentBreakdown = const {},
  });

  ShiftSummary copyWith({
    double? actualCash,
    double? difference,
    DateTime? closedAt,
    String? status,
  }) {
    final actual = actualCash ?? this.actualCash;
    return ShiftSummary(
      shiftId: shiftId,
      cashier: cashier,
      terminal: terminal,
      status: status ?? this.status,
      openedAt: openedAt,
      closedAt: closedAt ?? this.closedAt,
      openingCash: openingCash,
      cashIn: cashIn,
      cashOut: cashOut,
      cashSales: cashSales,
      nonCashSales: nonCashSales,
      salesTotal: salesTotal,
      salesCount: salesCount,
      expectedCash: expectedCash,
      actualCash: actual,
      difference: difference ??
          (actual != null ? actual - expectedCash : this.difference),
      sales: sales,
      paymentBreakdown: paymentBreakdown,
    );
  }
}

String _fmtMoney(double v) {
  final neg = v < 0;
  final abs = v.abs();
  final fixed = abs.toStringAsFixed(2);
  final parts = fixed.split('.');
  final buf = StringBuffer();
  final intPart = parts[0];
  for (var i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}PKR $buf.${parts[1]}';
}

String _fmtDt(DateTime d) {
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${d.day.toString().padLeft(2, '0')}/'
      '${d.month.toString().padLeft(2, '0')}/${d.year} $hh:$mm';
}

bool _isCompletedSale(Map<String, dynamic> s) {
  final status = (s['status'] ?? 'Completed').toString().toLowerCase();
  return status != 'void' &&
      status != 'voided' &&
      status != 'cancelled' &&
      status != 'held' &&
      status != 'hold';
}

double _saleAmount(Map<String, dynamic> s) {
  // Prefer payments[] cash/total when present.
  final payments = s['payments'];
  if (payments is List && payments.isNotEmpty) {
    var sum = 0.0;
    for (final p in payments.whereType<Map>()) {
      sum += double.tryParse('${p['amount'] ?? 0}') ?? 0;
    }
    if (sum > 0) return sum;
  }
  return double.tryParse(
        '${s['grandTotal'] ?? s['totalAmount'] ?? s['total'] ?? s['paidAmount'] ?? 0}',
      ) ??
      0;
}

String _saleMethod(Map<String, dynamic> s) {
  final direct = (s['paymentMethod'] ?? '').toString().trim();
  if (direct.isNotEmpty) return direct;
  final payments = s['payments'];
  if (payments is List && payments.isNotEmpty) {
    final maps = payments.whereType<Map>().toList();
    if (maps.isNotEmpty) {
      final first = maps.first;
      final m = (first['paymentMethod'] ?? first['method'] ?? '').toString();
      if (m.isNotEmpty) return m;
    }
  }
  return 'Cash';
}

class ShiftSummaryService {
  ShiftSummaryService._();
  static final ShiftSummaryService instance = ShiftSummaryService._();

  Future<ShiftSummary> buildFromShiftMap(Map<String, dynamic> shift) async {
    final shiftId = (shift['id'] ?? shift['_id'] ?? '').toString().trim();
    final terminalId = (shift['terminalId'] ??
            (shift['terminal'] is Map
                ? (shift['terminal'] as Map)['id']
                : '') ??
            '')
        .toString()
        .trim();
    final opening =
        double.tryParse('${shift['openingCash'] ?? 0}') ?? 0;
    final openedAt = DateTime.tryParse((shift['openedAt'] ?? '').toString()) ??
        DateTime.now().subtract(const Duration(hours: 8));
    final closedAt = shift['closedAt'] != null
        ? DateTime.tryParse(shift['closedAt'].toString())
        : null;

    final cashierMap = shift['cashier'] is Map ? shift['cashier'] as Map : null;
    final termMap = shift['terminal'] is Map ? shift['terminal'] as Map : null;
    final named = cashierMap == null
        ? ''
        : '${cashierMap['firstName'] ?? ''} ${cashierMap['lastName'] ?? ''}'
            .trim();
    final sessionUser = AuthController.instance.currentUser;
    final sessionName = sessionUser == null
        ? ''
        : '${sessionUser['firstName'] ?? ''} ${sessionUser['lastName'] ?? ''}'
            .trim();
    final cashier = named.isNotEmpty
        ? named
        : (shift['cashierName'] ??
                (sessionName.isNotEmpty
                    ? sessionName
                    : sessionUser?['name'] ?? 'Cashier'))
            .toString();
    final terminal = (termMap?['name'] ??
            shift['terminalName'] ??
            'Terminal')
        .toString();

    // Local sales are source of truth for an open shift (cloud may lag).
    final local = await _buildFromLocalSales(
      shiftId: shiftId,
      terminalId: terminalId,
      opening: opening,
      openedAt: openedAt,
      closedAt: closedAt,
      cashier: cashier,
      terminal: terminal,
      status: (shift['status'] ?? 'Open').toString(),
      cashIn: double.tryParse('${shift['cashIn'] ?? 0}') ?? 0,
      cashOut: double.tryParse('${shift['cashOut'] ?? 0}') ?? 0,
      actualRaw: shift['actualCash'] ?? shift['closingCash'],
    );

    // Enrich with cloud only when it has equal/more sales (synced).
    final cloud = await _tryCloudReport(shiftId);
    if (cloud != null && cloud.salesCount >= local.salesCount) {
      // Prefer cloud totals but keep local sale rows if cloud list is shorter.
      if (cloud.sales.length >= local.sales.length) return cloud;
      return cloud.copyWith(
        actualCash: cloud.actualCash,
      )._withSales(local.sales);
    }
    return local;
  }

  Future<ShiftSummary> _buildFromLocalSales({
    required String shiftId,
    required String terminalId,
    required double opening,
    required DateTime openedAt,
    required DateTime? closedAt,
    required String cashier,
    required String terminal,
    required String status,
    required double cashIn,
    required double cashOut,
    required Object? actualRaw,
  }) async {
    final allSales = await PosDataService.instance.loadSales();
    final shiftSales = <ShiftSaleLine>[];
    final byPay = <String, double>{};
    var cashSales = 0.0;
    var nonCash = 0.0;
    var total = 0.0;
    final seen = <String>{};

    // OpenedAt minus small skew so clock drift doesn't drop first sales.
    final windowStart = openedAt.subtract(const Duration(minutes: 2));

    for (final s in allSales) {
      if (!_isCompletedSale(s)) continue;

      final sid = (s['shiftId'] ?? '').toString().trim();
      final tid = (s['terminalId'] ?? '').toString().trim();
      final at = DateTime.tryParse(
            (s['createdAt'] ?? s['date'] ?? s['queuedAt'] ?? '').toString(),
          ) ??
          DateTime.now();

      final matchesShiftId = shiftId.isNotEmpty && sid == shiftId;
      final matchesEmptyShiftInWindow = sid.isEmpty &&
          !at.isBefore(windowStart) &&
          (closedAt == null || !at.isAfter(closedAt));
      final matchesTerminalInWindow = terminalId.isNotEmpty &&
          tid == terminalId &&
          !at.isBefore(windowStart) &&
          (closedAt == null || !at.isAfter(closedAt));

      if (!matchesShiftId &&
          !matchesEmptyShiftInWindow &&
          !matchesTerminalInWindow) {
        continue;
      }

      final amount = _saleAmount(s);
      if (amount <= 0) continue;

      final inv = (s['invoiceNumber'] ??
              s['orderNumber'] ??
              s['id'] ??
              '')
          .toString()
          .trim();
      final dedupeKey = inv.isNotEmpty
          ? inv.toLowerCase()
          : '${s['id']}_${at.millisecondsSinceEpoch}';
      if (!seen.add(dedupeKey)) continue;

      final method = _saleMethod(s);
      final methodLc = method.toLowerCase();
      final cust = s['customer'] is Map
          ? (s['customer'] as Map)['name']?.toString() ?? ''
          : (s['customerName'] ?? '').toString();

      shiftSales.add(ShiftSaleLine(
        invoice: inv.isEmpty ? '—' : inv,
        at: at,
        method: method,
        amount: amount,
        customer: cust,
      ));
      byPay[method] = (byPay[method] ?? 0) + amount;
      total += amount;
      if (methodLc == 'cash') {
        cashSales += amount;
      } else {
        nonCash += amount;
      }
    }

    shiftSales.sort((a, b) => b.at.compareTo(a.at));

    final expected = opening + cashIn + cashSales - cashOut;
    final actual =
        actualRaw != null ? double.tryParse('$actualRaw') : null;

    return ShiftSummary(
      shiftId: shiftId,
      cashier: cashier,
      terminal: terminal,
      status: status,
      openedAt: openedAt,
      closedAt: closedAt,
      openingCash: opening,
      cashIn: cashIn,
      cashOut: cashOut,
      cashSales: cashSales,
      nonCashSales: nonCash,
      salesTotal: total,
      salesCount: shiftSales.length,
      expectedCash: expected,
      actualCash: actual,
      difference: actual != null ? actual - expected : null,
      sales: shiftSales,
      paymentBreakdown: byPay,
    );
  }

  Future<ShiftSummary?> _tryCloudReport(String shiftId) async {
    if (shiftId.isEmpty || shiftId.startsWith('local-shift-')) return null;
    final token = AuthController.instance.session?.accessToken ?? '';
    if (token.isEmpty) return null;
    try {
      final res =
          await PosApiService.instance.getShiftReport(token, shiftId);
      if (!res.success || res.data is! Map) return null;
      final data = Map<String, dynamic>.from(res.data as Map);
      final shift = data['shift'] is Map
          ? Map<String, dynamic>.from(data['shift'] as Map)
          : <String, dynamic>{};
      final summary = data['summary'] is Map
          ? Map<String, dynamic>.from(data['summary'] as Map)
          : <String, dynamic>{};
      final payments = data['paymentBreakdown'] is List
          ? data['paymentBreakdown'] as List
          : const [];
      final recent = data['recentSales'] is List
          ? data['recentSales'] as List
          : const [];

      final cashier = shift['cashier'] is Map ? shift['cashier'] as Map : null;
      final term = shift['terminal'] is Map ? shift['terminal'] as Map : null;
      final named = cashier == null
          ? ''
          : '${cashier['firstName'] ?? ''} ${cashier['lastName'] ?? ''}'
              .trim();

      final byPay = <String, double>{};
      var cashSales = 0.0;
      var nonCash = 0.0;
      for (final p in payments.whereType<Map>()) {
        final method = (p['paymentMethod'] ?? 'Cash').toString();
        final sumMap = p['_sum'] is Map ? p['_sum'] as Map : null;
        final amt = double.tryParse(
              '${sumMap?['amount'] ?? p['amount'] ?? 0}',
            ) ??
            0;
        byPay[method] = (byPay[method] ?? 0) + amt;
        if (method.toLowerCase() == 'cash') {
          cashSales += amt;
        } else {
          nonCash += amt;
        }
      }

      final sales = <ShiftSaleLine>[];
      for (final s in recent.whereType<Map>()) {
        final amount =
            double.tryParse('${s['grandTotal'] ?? s['total'] ?? 0}') ?? 0;
        sales.add(ShiftSaleLine(
          invoice: (s['invoiceNumber'] ?? s['id'] ?? '—').toString(),
          at: DateTime.tryParse((s['createdAt'] ?? '').toString()) ??
              DateTime.now(),
          method: (s['paymentMethod'] ?? '—').toString(),
          amount: amount,
          customer: (s['customerName'] ?? '').toString(),
        ));
      }

      final opening =
          double.tryParse(
                '${summary['openingCash'] ?? shift['openingCash'] ?? 0}',
              ) ??
              0;
      final expected = double.tryParse('${summary['expectedCash'] ?? 0}') ??
          (opening + cashSales);
      final actualRaw = summary['actualCash'] ?? shift['actualCash'];
      final actual =
          actualRaw != null ? double.tryParse('$actualRaw') : null;
      final salesCount =
          int.tryParse('${summary['salesCount'] ?? sales.length}') ??
              sales.length;
      final salesTotal =
          double.tryParse('${summary['grandTotal'] ?? 0}') ??
              cashSales + nonCash;

      return ShiftSummary(
        shiftId: shiftId,
        cashier: named.isNotEmpty ? named : 'Cashier',
        terminal: (term?['name'] ?? 'Terminal').toString(),
        status: (shift['status'] ?? 'Open').toString(),
        openedAt: DateTime.tryParse((shift['openedAt'] ?? '').toString()) ??
            DateTime.now(),
        closedAt: shift['closedAt'] != null
            ? DateTime.tryParse(shift['closedAt'].toString())
            : null,
        openingCash: opening,
        cashIn: double.tryParse('${summary['cashIn'] ?? 0}') ?? 0,
        cashOut: double.tryParse('${summary['cashOut'] ?? 0}') ?? 0,
        cashSales: cashSales,
        nonCashSales: nonCash,
        salesTotal: salesTotal,
        salesCount: salesCount,
        expectedCash: expected,
        actualCash: actual,
        difference: summary['difference'] != null
            ? double.tryParse('${summary['difference']}')
            : (actual != null ? actual - expected : null),
        sales: sales,
        paymentBreakdown: byPay,
      );
    } catch (_) {
      return null;
    }
  }

  ReportExportData toExportData(
    ShiftSummary s, {
    String title = 'Shift Close Summary',
  }) {
    final period =
        '${_fmtDt(s.openedAt)} → ${s.closedAt != null ? _fmtDt(s.closedAt!) : 'Now'}';
    return ReportExportData(
      title: title,
      periodLabel: period,
      fileSlug: 'shift_${s.shiftId.isEmpty ? 'close' : s.shiftId}_summary',
      summaryRows: [
        ('Cashier', s.cashier),
        ('Terminal', s.terminal),
        ('Status', s.status),
        ('Opening cash', _fmtMoney(s.openingCash)),
        ('Sales count', '${s.salesCount}'),
        ('Sales total', _fmtMoney(s.salesTotal)),
        ('Cash sales', _fmtMoney(s.cashSales)),
        ('Other sales', _fmtMoney(s.nonCashSales)),
        if (s.cashIn > 0) ('Cash in', _fmtMoney(s.cashIn)),
        if (s.cashOut > 0) ('Cash out', _fmtMoney(s.cashOut)),
        ('Expected cash', _fmtMoney(s.expectedCash)),
        if (s.actualCash != null) ('Closing cash', _fmtMoney(s.actualCash!)),
        if (s.difference != null) ('Difference', _fmtMoney(s.difference!)),
      ],
      headers: const ['Invoice', 'Time', 'Customer', 'Method', 'Amount'],
      rows: [
        for (final sale in s.sales)
          [
            sale.invoice,
            _fmtDt(sale.at),
            sale.customer.isEmpty ? '—' : sale.customer,
            sale.method,
            _fmtMoney(sale.amount),
          ],
      ],
    );
  }

  Future<ReportExportResult> exportPdf(
    ShiftSummary summary, {
    String title = 'Shift Close Summary',
  }) {
    return ReportExportService.instance.exportPdf(
      toExportData(summary, title: title),
    );
  }
}

extension on ShiftSummary {
  ShiftSummary _withSales(List<ShiftSaleLine> sales) {
    return ShiftSummary(
      shiftId: shiftId,
      cashier: cashier,
      terminal: terminal,
      status: status,
      openedAt: openedAt,
      closedAt: closedAt,
      openingCash: openingCash,
      cashIn: cashIn,
      cashOut: cashOut,
      cashSales: cashSales,
      nonCashSales: nonCashSales,
      salesTotal: salesTotal,
      salesCount: salesCount > sales.length ? salesCount : sales.length,
      expectedCash: expectedCash,
      actualCash: actualCash,
      difference: difference,
      sales: sales,
      paymentBreakdown: paymentBreakdown,
    );
  }
}
