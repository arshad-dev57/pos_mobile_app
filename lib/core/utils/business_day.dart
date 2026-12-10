/// POS business day runs 10:00 → 10:00 (not calendar midnight).
///
/// Example: if now is Tue 09:30, the current business day started Mon 10:00.
/// If now is Tue 10:05, the current business day started Tue 10:00.
class BusinessDay {
  BusinessDay._();

  /// Local hour when a new POS day begins (inclusive).
  static const int startHour = 10;

  /// Start of the business day that contains [now].
  static DateTime periodStart([DateTime? now]) {
    final n = now ?? DateTime.now();
    final todayBoundary = DateTime(n.year, n.month, n.day, startHour);
    if (n.isBefore(todayBoundary)) {
      return todayBoundary.subtract(const Duration(days: 1));
    }
    return todayBoundary;
  }

  /// Exclusive end of the business day that contains [now] (= next day at 10:00).
  static DateTime periodEnd([DateTime? now]) =>
      periodStart(now).add(const Duration(days: 1));

  /// Start of the previous business day.
  static DateTime previousPeriodStart([DateTime? now]) =>
      periodStart(now).subtract(const Duration(days: 1));

  /// Whether [dt] falls in the current business day.
  static bool isInCurrentPeriod(DateTime dt, [DateTime? now]) {
    final start = periodStart(now);
    final end = periodEnd(now);
    return !dt.isBefore(start) && dt.isBefore(end);
  }
}
