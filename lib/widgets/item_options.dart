import 'package:flutter/material.dart';
import '../core/database/local_db.dart';
import '../core/utils/product_uom.dart';
import 'barcode_scanner_page.dart';

const itemUnits = [
  'Pcs',
  'Unit',
  'Pair',
  'Dozen',
  'Gross',
  'Set',
  'Pack',
  'Packet',
  'Box',
  'Carton',
  'Case',
  'Bundle',
  'Bag',
  'Sack',
  'Pouch',
  'Strip',
  'Tablet',
  'Capsule',
  'Bottle',
  'Can',
  'Jar',
  'Tin',
  'Tube',
  'Tray',
  'Roll',
  'Sheet',
  'Ream',
  'Pallet',
  'Drum',
  'Barrel',
  'Container',
  'Kit',
  'Lot',
  'Bale',
  'Coil',
  'Pad',
  'Book',
  'mg',
  'g',
  'Kg',
  'Quintal',
  'Tonne',
  'lb',
  'oz',
  'Tola',
  'ml',
  'Litre',
  'Kilolitre',
  'US Gallon',
  'UK Gallon',
  'Cup',
  'Glass',
  'mm',
  'cm',
  'Meter',
  'km',
  'Inch',
  'Foot',
  'Yard',
  'Sq ft',
  'Sq meter',
  'Sq yard',
  'Cubic ft',
  'Cubic meter',
  'Plate',
  'Half Plate',
  'Portion',
  'Karhai',
  'Serving',
  'Slice',
  'Bowl',
  'Scoop',
  'Dish',
  'Minute',
  'Hour',
  'Day',
  'Week',
  'Month',
  'Year',
  'Service',
  'Job',
  'Session',
  'Trip',
];

const _scales = [
  {
    'pcs': 1.0,
    'piece': 1.0,
    'pieces': 1.0,
    'pair': 2.0,
    'dozen': 12.0,
    'gross': 144.0,
  },
  {
    'mg': .001,
    'g': 1.0,
    'gram': 1.0,
    'kg': 1000.0,
    'quintal': 100000.0,
    'tonne': 1000000.0,
    'lb': 453.59237,
    'oz': 28.349523125,
    'tola': 11.6638125,
  },
  {
    'ml': 1.0,
    'l': 1000.0,
    'ltr': 1000.0,
    'litre': 1000.0,
    'liter': 1000.0,
    'kilolitre': 1000000.0,
    'us gallon': 3785.411784,
    'uk gallon': 4546.09,
  },
  {
    'mm': 1.0,
    'cm': 10.0,
    'meter': 1000.0,
    'm': 1000.0,
    'km': 1000000.0,
    'inch': 25.4,
    'foot': 304.8,
    'yard': 914.4,
  },
  {'sq ft': .09290304, 'sq meter': 1.0, 'sq yard': .83612736},
  {'cubic ft': .028316846592, 'cubic meter': 1.0},
  {'minute': 1.0, 'hour': 60.0, 'day': 1440.0, 'week': 10080.0},
  {'plate': 1.0, 'half plate': .5},
];

double? unitRatio(String stock, String sale) {
  if (stock.toLowerCase() == sale.toLowerCase()) return 1;
  for (final group in _scales) {
    final a = group[stock.toLowerCase()], b = group[sale.toLowerCase()];
    if (a != null && b != null) return b / a;
  }
  return null;
}

double? companyUnitRatio(List units, String stock, String sale) {
  double? reverse;
  for (final unit in units.whereType<Map>()) {
    final code = unit['code'].toString().toLowerCase();
    final factors = unit['factors'];
    if (factors is! Map) continue;
    for (final entry in factors.entries) {
      final target = entry.key.toString().toLowerCase();
      final value = double.tryParse(entry.value.toString());
      if (value == null || value <= 0 || !value.isFinite) continue;
      if (code == sale.toLowerCase() && target == stock.toLowerCase()) {
        return value;
      }
      if (code == stock.toLowerCase() && target == sale.toLowerCase()) {
        reverse = 1 / value;
      }
    }
  }
  return reverse ?? unitRatio(stock, sale);
}

class ItemOptions {
  String stock, sale;
  final TextEditingController barcode, qr, ratio;
  ItemOptions({
    this.stock = 'Pcs',
    this.sale = 'Pcs',
    String code = '',
    String qrCode = '',
    double? factor,
  }) : barcode = TextEditingController(text: code),
       qr = TextEditingController(text: qrCode),
       ratio = TextEditingController(
         text: (factor ?? unitRatio(stock, sale))?.toString() ?? '',
       );
  double get factor =>
      stock == sale ? 1 : double.tryParse(ratio.text.trim()) ?? 0;
  Map<String, dynamic> get fields => {
    if (barcode.text.trim().isNotEmpty) 'barcode': barcode.text.trim(),
    if (qr.text.trim().isNotEmpty) 'qrCode': qr.text.trim(),
    if (stock != 'Pcs' || sale != 'Pcs') ...{
      'unit': stock,
      'stockUnit': stock,
      'stockUnitName': stock,
      'salesUnit': sale,
      'salesUnitName': sale,
      'salesConversionFactor': factor,
      'conversionFactor': factor,
    },
  };
  void dispose() {
    barcode.dispose();
    qr.dispose();
    ratio.dispose();
  }
}

class ItemCodes extends StatefulWidget {
  const ItemCodes(this.options, {super.key});
  final ItemOptions options;
  @override
  State<ItemCodes> createState() => _ItemCodesState();
}

class _ItemCodesState extends State<ItemCodes> {
  late final settings = LocalDb.instance.getPosSettings();
  Widget field(String label, TextEditingController ctrl) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: ctrl,
      autocorrect: false,
      enableSuggestions: false,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        suffixIcon: IconButton(
          tooltip: 'Scan $label',
          icon: const Icon(Icons.qr_code_scanner),
          onPressed: () async {
            final code = await BarcodeScannerPage.scan(
              context,
              title: 'Scan $label',
              subtitle: 'Point the camera at the $label',
            );
            if (mounted && code != null) ctrl.text = code;
          },
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: settings,
    builder: (_, snapshot) => snapshot.data?['itemCodesEnabled'] == true
        ? Column(
            children: [
              field('Barcode', widget.options.barcode),
              field('QR code', widget.options.qr),
            ],
          )
        : const SizedBox.shrink(),
  );
}

class ItemUnits extends StatefulWidget {
  const ItemUnits(
    this.options,
    this.price, {
    super.key,
    this.onChanged,
    this.assignedUnits = const [],
  });
  final ItemOptions options;
  final TextEditingController price;
  final List<Map<String, dynamic>> assignedUnits;
  final VoidCallback? onChanged;
  @override
  State<ItemUnits> createState() => _ItemUnitsState();
}

class _ItemUnitsState extends State<ItemUnits> {
  ItemOptions get o => widget.options;
  List units = const [];
  final labels = <String, String>{};
  Future<void> loadUnits() async {
    final db = LocalDb.instance;
    final company = db.activeCompanyId;
    final rows = await db.readJson<List>('item_units.json', []);
    if (!mounted || db.activeCompanyId != company || rows.isEmpty) return;
    setState(() {
      units = rows;
      for (final row in rows.whereType<Map>()) {
        final code = (row['code'] ?? '').toString().trim();
        if (code.isNotEmpty) {
          labels[code.toLowerCase()] = (row['name'] ?? code).toString();
        }
      }
    });
  }

  late double previous;
  @override
  void initState() {
    super.initState();
    originalStock = o.stock;
    previous = o.factor;
    loadUnits();
  }

  double? base;
  String? converted;
  void update(VoidCallback change, {bool reset = false}) {
    if (converted != widget.price.text || base == null) {
      final amount = double.tryParse(widget.price.text);
      base = amount == null ? null : amount / (previous > 0 ? previous : 1);
    }
    setState(() {
      change();
      if (reset) {
        o.ratio.text =
            (assignedFactor(o.sale) ?? companyUnitRatio(units, o.stock, o.sale))
                ?.toString() ??
            '';
        converted = widget.price.text;
      }
      previous = o.factor;
      if (base != null && o.factor > 0 && o.factor.isFinite) {
        final value = base! * o.factor;
        converted = value.toStringAsFixed(2);
        widget.price.text = converted!;
      }
    });
    widget.onChanged?.call();
  }

  double? assignedFactor(String name) {
    if (!hasAssignedPack || !sameUnit(o.stock, originalStock)) return null;
    for (final unit in widget.assignedUnits) {
      if (sameUnit(unit['unitName'].toString(), name)) {
        final factor = double.tryParse('${unit['conversionFactor']}');
        if (factor != null && factor.isFinite && factor > 0) return factor;
      }
    }
    return null;
  }

  bool sameUnit(String a, String b) => a.toLowerCase() == b.toLowerCase();
  bool get hasAssignedPack => widget.assignedUnits.length > 1;
  late final String originalStock;
  Iterable<String> get equations => catalogUnitEquations([
    {'stockUnitName': originalStock, 'units': widget.assignedUnits},
  ]).where((line) => line.contains(' = '));

  Widget select(bool stock) {
    final current = stock ? o.stock : o.sale;
    final choices = <String, String>{
      if (!hasAssignedPack)
        for (final unit in itemUnits) unit.toLowerCase(): unit,
      if (!hasAssignedPack)
        for (final row in units.whereType<Map>())
          if (row['code'] is String)
            row['code'].toString().toLowerCase(): row['code'].toString(),
      for (final row in widget.assignedUnits)
        if (row['unitName'] is String && (stock || row['allowSale'] != false))
          row['unitName'].toString().toLowerCase(): row['unitName'].toString(),
      o.stock.toLowerCase(): o.stock,
      o.sale.toLowerCase(): o.sale,
      current.toLowerCase(): current,
    };
    return Expanded(
      child: DropdownButtonFormField<String>(
        key: ValueKey('$stock-$current'),
        initialValue: current,
        isExpanded: true,
        menuMaxHeight: 340,
        decoration: InputDecoration(
          labelText: stock ? 'Stock unit' : 'Pack unit',
          border: const OutlineInputBorder(),
        ),
        items: [
          for (final unit in choices.values)
            DropdownMenuItem(
              value: unit,
              child: Text(
                labels[unit.toLowerCase()] ?? unit,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: stock && hasAssignedPack
            ? null
            : (unit) {
                if (unit == null || unit == current) return;
                update(() {
                  if (stock) {
                    if (o.stock == o.sale) o.sale = unit;
                    o.stock = unit;
                  } else {
                    o.sale = unit;
                  }
                }, reset: true);
              },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(children: [select(true), const SizedBox(width: 10), select(false)]),
      if (hasAssignedPack) ...[
        const SizedBox(height: 12),
        Text('Assigned units', style: Theme.of(context).textTheme.titleSmall),
        for (final unit in widget.assignedUnits)
          Text(
            [
              unit['unitName'],
              if (unit['unitCode'] != null &&
                  !sameUnit(
                    unit['unitName'].toString(),
                    unit['unitCode'].toString(),
                  ))
                '(${unit['unitCode']})',
              if (sameUnit(unit['unitName'].toString(), originalStock))
                '· Stock',
              if (sameUnit(unit['unitName'].toString(), o.sale))
                '· Default sale',
            ].join(' '),
          ),
        for (final equation in equations) Text(equation),
      ],
      if (!hasAssignedPack &&
          o.stock.toLowerCase() == 'pcs' &&
          o.stock == o.sale)
        TextButton.icon(
          icon: const Icon(Icons.inventory_2_outlined, size: 18),
          label: const Text('Sell by piece and pack'),
          onPressed: () => update(() {
            o.sale = 'Pack';
          }, reset: true),
        ),
      if (o.stock != o.sale) ...[
        const SizedBox(height: 12),
        TextFormField(
          controller: o.ratio,
          readOnly: assignedFactor(o.sale) != null,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: '1 ${o.sale} = how many ${o.stock}?',
            border: const OutlineInputBorder(),
          ),
          onChanged: (_) => update(() {}),
          validator: (_) =>
              o.stock.toLowerCase() == 'pcs' &&
                  o.sale.toLowerCase() == 'pack' &&
                  (o.factor < 2 || o.factor % 1 != 0)
              ? 'Enter at least 2 whole pieces per pack'
              : o.factor > 0 && o.factor.isFinite
              ? null
              : 'Enter a positive conversion quantity',
        ),
        const SizedBox(height: 6),
        ValueListenableBuilder(
          valueListenable: widget.price,
          builder: (_, value, child) {
            final price = double.tryParse(value.text) ?? 0;
            return Text(
              o.stock.toLowerCase() == 'pcs' &&
                      o.factor > 1 &&
                      o.factor % 1 == 0
                  ? 'New Sale offers both units\nRs ${(price / o.factor).toStringAsFixed(2)} / ${o.stock}  ·  Rs ${price.toStringAsFixed(2)} / ${o.sale}'
                  : o.factor > 0
                  ? 'Rs ${(price / o.factor).toStringAsFixed(4)} / ${o.stock}  ·  Rs ${price.toStringAsFixed(2)} / ${o.sale}'
                  : 'Enter the quantity to convert the price',
            );
          },
        ),
      ],
      const SizedBox(height: 14),
    ],
  );
}
