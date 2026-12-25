/// The device's stock limits for the active company.
class PosStockPolicy {
  static const key = 'allowNegativeStock';
  final bool allowNegative;
  const PosStockPolicy({this.allowNegative = false});

  factory PosStockPolicy.fromSettings(Map<String, dynamic> settings) =>
      PosStockPolicy(allowNegative: settings[key] == true);

  double saleLimit(double available, {required bool tracked}) =>
      tracked && !allowNegative ? available : double.infinity;

  double adjustedQuantity(double current, double delta) {
    final next = current + delta;
    // A partial return must reduce an existing deficit without erasing it.
    if (allowNegative || delta >= 0 || next >= 0) return next;
    return current < 0 ? current : 0;
  }
}
