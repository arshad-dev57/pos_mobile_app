import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:flutter/material.dart';

// ── Colors aligned with desktop sales.html + Flutter POS shell ─────────
class SalesColors {
  static const brand = Color(0xFF014582);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const green = Color(0xFF16A34A);
  static const orange = Color(0xFFEA580C);
  static const blue = Color(0xFF2563EB);
  static const red = Color(0xFFDC2626);
  static const purple = Color(0xFF6D28D9);
}

String _pkr(double v) {
  final neg = v < 0;
  final s = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = s.split('.');
  final buf = StringBuffer();
  final intPart = parts[0];
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return '${neg ? '-' : ''}PKR $buf${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String _when(DateTime d) {
  const m = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];
  final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '${m[d.month - 1]} ${d.day}, $hh:$mm $ap';
}

// ── Models ────────────────────────────────────────────────────────────
class SaleOrderItem {
  final String name;
  final String sku;
  int quantity;
  final double unitPrice;
  final double taxRate;

  SaleOrderItem({
    required this.name,
    required this.sku,
    required this.quantity,
    required this.unitPrice,
    this.taxRate = 0,
  });

  double get subtotal => quantity * unitPrice;
  double get taxAmount => subtotal * (taxRate / 100);
  double get lineTotal => subtotal + taxAmount;
}

class PosSaleOrder {
  final String id;
  final String orderNumber;
  final bool isPos;
  final String customerName;
  final String customerPhone;
  final String customerEmail;
  String status;
  String paymentStatus;
  final String priority;
  final String paymentMethod;
  final String shippingAddress;
  final double shippingCost;
  final double discountAmount;
  final String notes;
  final DateTime date;
  final List<SaleOrderItem> items;

  PosSaleOrder({
    required this.id,
    required this.orderNumber,
    this.isPos = false,
    required this.customerName,
    this.customerPhone = '',
    this.customerEmail = '',
    required this.status,
    required this.paymentStatus,
    this.priority = 'Medium',
    this.paymentMethod = 'Cash',
    this.shippingAddress = '',
    this.shippingCost = 0,
    this.discountAmount = 0,
    this.notes = '',
    required this.date,
    required this.items,
  });

  double get itemsSubtotal => items.fold(0.0, (s, i) => s + i.subtotal);
  double get totalTax => items.fold(0.0, (s, i) => s + i.taxAmount);
  double get grandTotal =>
      (itemsSubtotal + totalTax + shippingCost - discountAmount)
          .clamp(0, double.infinity);
}

const _validTransitions = <String, List<String>>{
  'Draft': ['Pending', 'Cancelled'],
  'Pending': ['Processing', 'Cancelled'],
  'Processing': ['Packed', 'Cancelled'],
  'Packed': ['Shipped', 'Cancelled'],
  'Shipped': ['In Transit', 'Delivered', 'Cancelled'],
  'In Transit': ['Delivered', 'Cancelled'],
  'Delivered': ['Returned'],
  'Cancelled': [],
  'Returned': [],
  'On Hold': ['Pending', 'Processing', 'Cancelled'],
};

const _orderProducts = <(String name, String sku, double price, double tax)>[
  ('Tapal Danedar 900g', 'BEV-TAP-900', 1450, 18),
  ('Coca-Cola 1.5L', 'BEV-CC-1500', 190, 18),
  ('Lays Classic Salted 60g', 'SNK-LAY-60', 100, 0),
  ('Dalda Cooking Oil 5L', 'GRO-DAL-5L', 2680, 0),
  ('Olpers Full Cream Milk 1L', 'DRY-OLP-1L', 295, 0),
  ('USB-C Fast Charger 25W', 'ELC-CHG-25W', 1650, 18),
];

const _orderCustomers = <(String name, String phone, String email)>[
  ('Walk-in Customer', '', ''),
  ('Ayesha Traders', '0300 1234567', 'orders@ayeshatraders.pk'),
  ('Bilal Ahmed', '0321 9876543', 'bilal.ahmed@gmail.com'),
  ('Hassan Store', '0311 5558899', 'hassan.store@pk.com'),
  ('Faisal Electronics', '0345 4441122', 'info@faisalelec.pk'),
];

final _orders = <PosSaleOrder>[
  PosSaleOrder(
    id: 'o1',
    orderNumber: 'SO-2045',
    customerName: 'Ayesha Traders',
    customerPhone: '0300 1234567',
    customerEmail: 'orders@ayeshatraders.pk',
    status: 'Pending',
    paymentStatus: 'Pending',
    priority: 'High',
    paymentMethod: 'Bank Transfer',
    shippingAddress: 'Gulberg III, Lahore',
    shippingCost: 350,
    date: DateTime.now().subtract(const Duration(minutes: 45)),
    items: [
      SaleOrderItem(
          name: 'Tapal Danedar 900g',
          sku: 'BEV-TAP-900',
          quantity: 10,
          unitPrice: 1450,
          taxRate: 18),
      SaleOrderItem(
          name: 'Dalda Cooking Oil 5L',
          sku: 'GRO-DAL-5L',
          quantity: 4,
          unitPrice: 2680),
    ],
  ),
  PosSaleOrder(
    id: 'o2',
    orderNumber: 'SO-2044',
    customerName: 'Faisal Electronics',
    customerPhone: '0345 4441122',
    customerEmail: 'info@faisalelec.pk',
    status: 'Processing',
    paymentStatus: 'Paid',
    priority: 'Urgent',
    paymentMethod: 'Credit Card',
    shippingAddress: 'Blue Area, Islamabad',
    date: DateTime.now().subtract(const Duration(hours: 3)),
    items: [
      SaleOrderItem(
          name: 'USB-C Fast Charger 25W',
          sku: 'ELC-CHG-25W',
          quantity: 6,
          unitPrice: 1650,
          taxRate: 18),
    ],
  ),
  PosSaleOrder(
    id: 'o3',
    orderNumber: 'INV-2041',
    isPos: true,
    customerName: 'Bilal Ahmed',
    customerPhone: '0321 9876543',
    status: 'Delivered',
    paymentStatus: 'Paid',
    priority: 'Medium',
    paymentMethod: 'Cash',
    date: DateTime.now().subtract(const Duration(hours: 5)),
    items: [
      SaleOrderItem(
          name: 'Coca-Cola 1.5L',
          sku: 'BEV-CC-1500',
          quantity: 6,
          unitPrice: 190,
          taxRate: 18),
      SaleOrderItem(
          name: 'Lays Classic Salted 60g',
          sku: 'SNK-LAY-60',
          quantity: 5,
          unitPrice: 100),
    ],
  ),
  PosSaleOrder(
    id: 'o4',
    orderNumber: 'SO-2042',
    customerName: 'Hassan Store',
    customerPhone: '0311 5558899',
    status: 'Delivered',
    paymentStatus: 'Partial',
    priority: 'Low',
    paymentMethod: 'Cash',
    shippingAddress: 'Saddar, Karachi',
    date: DateTime.now().subtract(const Duration(days: 1)),
    items: [
      SaleOrderItem(
          name: 'Olpers Full Cream Milk 1L',
          sku: 'DRY-OLP-1L',
          quantity: 24,
          unitPrice: 295),
    ],
  ),
];

// ── Sales Orders Screen ───────────────────────────────────────────────
class SalesScreen extends StatefulWidget {
  final bool embedded;
  const SalesScreen({super.key, this.embedded = true});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _statusFilter = '';
  String _paymentFilter = '';
  String _priorityFilter = '';
  List<PosSaleOrder> _liveOrders = List.of(_orders);

  bool get _wide => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadSales();
  }

  Future<void> _loadSales() async {
    final rows = await PosDataService.instance.loadSales();
    if (!mounted || rows.isEmpty) return;
    setState(() {
      _liveOrders = rows.map((r) {
        final rawItems = r['items'] is List ? r['items'] as List : const [];
        final cust = r['customer'] is Map ? r['customer'] as Map : null;
        return PosSaleOrder(
          id: (r['id'] ?? r['_id'] ?? '').toString(),
          orderNumber:
              (r['invoiceNumber'] ?? r['orderNumber'] ?? r['id'] ?? '#POS')
                  .toString(),
          customerName: (r['customerName'] ??
                  cust?['name'] ??
                  'Walk-in Customer')
              .toString(),
          customerEmail: (cust?['email'] ?? '').toString(),
          customerPhone: (cust?['phone'] ?? '').toString(),
          status: (r['status'] ?? 'Completed').toString(),
          paymentStatus: (r['paymentStatus'] ?? 'Paid').toString(),
          priority: (r['priority'] ?? 'Medium').toString(),
          paymentMethod: (r['paymentMethod'] ?? 'Cash').toString(),
          date: DateTime.tryParse(
                  (r['createdAt'] ?? r['orderDate'] ?? '').toString()) ??
              DateTime.now(),
          items: rawItems
              .whereType<Map>()
              .map((i) => SaleOrderItem(
                    name:
                        (i['name'] ?? i['productName'] ?? 'Item').toString(),
                    sku: (i['sku'] ?? '').toString(),
                    quantity: int.tryParse(
                            '${i['quantity'] ?? i['qty'] ?? 1}') ??
                        1,
                    unitPrice: double.tryParse(
                            '${i['unitPrice'] ?? i['price'] ?? 0}') ??
                        0,
                  ))
              .toList(),
        );
      }).toList();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<PosSaleOrder> get _visible {
    return _liveOrders.where((o) {
      if (_statusFilter.isNotEmpty && o.status != _statusFilter) return false;
      if (_paymentFilter.isNotEmpty && o.paymentStatus != _paymentFilter) {
        return false;
      }
      if (_priorityFilter.isNotEmpty && o.priority != _priorityFilter) {
        return false;
      }
      if (_search.isEmpty) return true;
      final hay =
          '${o.orderNumber} ${o.customerName} ${o.customerEmail} ${o.customerPhone}'
              .toLowerCase();
      return hay.contains(_search);
    }).toList();
  }

  Color _statusColor(String status) {
    return switch (status) {
      'Pending' => SalesColors.orange,
      'Processing' || 'Packed' || 'Shipped' || 'In Transit' => SalesColors.blue,
      'Delivered' || 'Completed' => SalesColors.green,
      'Cancelled' || 'Returned' => SalesColors.red,
      _ => SalesColors.muted,
    };
  }

  Color _paymentColor(String status) {
    return switch (status) {
      'Paid' => SalesColors.green,
      'Partial' => SalesColors.blue,
      'Pending' => SalesColors.orange,
      'Refunded' => SalesColors.red,
      _ => SalesColors.muted,
    };
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        _toolbar(),
        Expanded(child: _wide ? _tableView() : _cardList()),
      ],
    );
    if (widget.embedded) {
      return ColoredBox(color: SalesColors.bg, child: body);
    }
    return Scaffold(
      backgroundColor: SalesColors.bg,
      appBar: AppBar(
        backgroundColor: SalesColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Sales Orders'),
      ),
      body: body,
    );
  }

  Widget _toolbar() {
    final pending = _orders.where((o) => o.status == 'Pending').length;
    final processing = _orders.where((o) => o.status == 'Processing').length;
    final delivered = _orders.where((o) => o.status == 'Delivered').length;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Sales Orders',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: SalesColors.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: ElevatedButton.icon(
                  onPressed: _openCreateOrder,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Create Order'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SalesColors.brand,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    textStyle: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 13),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                  child: _kpiCard('Pending', '$pending', SalesColors.orange)),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      _kpiCard('Processing', '$processing', SalesColors.blue)),
              const SizedBox(width: 8),
              Expanded(
                  child:
                      _kpiCard('Delivered', '$delivered', SalesColors.green)),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _searchCtrl,
            decoration: _fieldDeco(
              hint: 'Search orders, invoice #, customer...',
              icon: Icons.search_rounded,
            ),
            onChanged: (v) =>
                setState(() => _search = v.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _filterDrop(
                  'Status',
                  _statusFilter,
                  const [
                    '',
                    'Draft',
                    'Pending',
                    'Processing',
                    'Packed',
                    'Shipped',
                    'Delivered',
                    'Cancelled',
                  ],
                  (v) => setState(() => _statusFilter = v ?? ''),
                ),
                const SizedBox(width: 8),
                _filterDrop(
                  'Payment',
                  _paymentFilter,
                  const ['', 'Pending', 'Paid', 'Partial', 'Refunded'],
                  (v) => setState(() => _paymentFilter = v ?? ''),
                ),
                const SizedBox(width: 8),
                _filterDrop(
                  'Priority',
                  _priorityFilter,
                  const ['', 'Low', 'Medium', 'High', 'Urgent'],
                  (v) => setState(() => _priorityFilter = v ?? ''),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: SalesColors.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SalesColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: SalesColors.muted)),
          const SizedBox(height: 2),
          Text(value,
              style: TextStyle(
                  fontSize: 19, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _filterDrop(
    String label,
    String value,
    List<String> options,
    ValueChanged<String?> onChanged,
  ) {
    return SizedBox(
      width: 135,
      child: DropdownButtonFormField<String>(
        initialValue: value,
        isDense: true,
        decoration: InputDecoration(
          filled: true,
          fillColor: SalesColors.bg,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: SalesColors.line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: SalesColors.line),
          ),
        ),
        items: [
          for (final opt in options)
            DropdownMenuItem(
              value: opt,
              child: Text(opt.isEmpty ? 'All $label' : opt,
                  style: const TextStyle(fontSize: 12.5)),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }

  Widget _empty() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.receipt_long_outlined,
                size: 48, color: SalesColors.line),
            const SizedBox(height: 10),
            const Text('No sales orders match this filter.',
                style: TextStyle(color: SalesColors.muted, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _cardList() {
    final rows = _visible;
    if (rows.isEmpty) return _empty();
    return ListView.separated(
      padding: const EdgeInsets.all(14),
      itemCount: rows.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (_, i) => _orderCard(rows[i]),
    );
  }

  Widget _orderCard(PosSaleOrder o) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _openOrderDetail(o),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: SalesColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SalesColors.line),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(o.orderNumber,
                          style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: SalesColors.brand)),
                      if (o.isPos) ...[
                        const SizedBox(width: 6),
                        _pill('POS', SalesColors.purple),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(o.customerName,
                      style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: SalesColors.ink)),
                  const SizedBox(height: 2),
                  Text('${_when(o.date)} · ${o.items.length} item(s)',
                      style: const TextStyle(
                          fontSize: 11.5, color: SalesColors.muted)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _pill(o.status, _statusColor(o.status)),
                      _pill(o.paymentStatus, _paymentColor(o.paymentStatus)),
                      _pill(o.priority, SalesColors.muted),
                    ],
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(_pkr(o.grandTotal),
                    style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: SalesColors.ink)),
                const SizedBox(height: 8),
                IconButton(
                  tooltip: 'Delete',
                  onPressed: () => _deleteOrder(o),
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: SalesColors.red, size: 20),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _tableView() {
    final rows = _visible;
    if (rows.isEmpty) return _empty();
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Container(
        decoration: BoxDecoration(
          color: SalesColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SalesColors.line),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            headingRowColor: WidgetStateProperty.all(SalesColors.bg),
            columns: const [
              DataColumn(label: Text('Order #')),
              DataColumn(label: Text('Customer')),
              DataColumn(label: Text('Status')),
              DataColumn(label: Text('Payment')),
              DataColumn(label: Text('Priority')),
              DataColumn(label: Text('Total'), numeric: true),
              DataColumn(label: Text('Date')),
              DataColumn(label: Text('Actions')),
            ],
            rows: [
              for (final o in rows)
                DataRow(
                  cells: [
                    DataCell(
                      Text(o.orderNumber,
                          style: const TextStyle(
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w700,
                              color: SalesColors.brand)),
                      onTap: () => _openOrderDetail(o),
                    ),
                    DataCell(Text(o.customerName,
                        style: const TextStyle(fontWeight: FontWeight.w600))),
                    DataCell(_pill(o.status, _statusColor(o.status))),
                    DataCell(
                        _pill(o.paymentStatus, _paymentColor(o.paymentStatus))),
                    DataCell(_pill(o.priority, SalesColors.muted)),
                    DataCell(Text(_pkr(o.grandTotal),
                        style: const TextStyle(fontWeight: FontWeight.w700))),
                    DataCell(Text(_when(o.date),
                        style: const TextStyle(
                            fontSize: 12, color: SalesColors.muted))),
                    DataCell(
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'View',
                            onPressed: () => _openOrderDetail(o),
                            icon: const Icon(Icons.visibility_outlined,
                                size: 18, color: SalesColors.brand),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () => _deleteOrder(o),
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 18, color: SalesColors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Future<void> _openOrderDetail(PosSaleOrder o) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SaleOrderDetailPage(order: o),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openCreateOrder() async {
    final createdNumber = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const CreateSalesOrderPage(),
      ),
    );
    if (createdNumber != null && mounted) {
      setState(() {});
      _toast('Order $createdNumber created');
    }
  }

  void _deleteOrder(PosSaleOrder o) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete order?',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        content: Text('Delete ${o.orderNumber} (${o.customerName})?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _orders.remove(o));
              _toast('Order deleted');
            },
            child: const Text('Delete',
                style: TextStyle(color: SalesColors.red)),
          ),
        ],
      ),
    );
  }

  InputDecoration _fieldDeco({required String hint, IconData? icon}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: SalesColors.muted),
      prefixIcon: icon == null
          ? null
          : Icon(icon, size: 20, color: SalesColors.muted),
      filled: true,
      fillColor: SalesColors.bg,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.brand),
      ),
    );
  }
}

// ── Full-Page Order Detail Screen ─────────────────────────────────────
class SaleOrderDetailPage extends StatefulWidget {
  final PosSaleOrder order;
  const SaleOrderDetailPage({super.key, required this.order});

  @override
  State<SaleOrderDetailPage> createState() => _SaleOrderDetailPageState();
}

class _SaleOrderDetailPageState extends State<SaleOrderDetailPage> {
  Color _statusColor(String status) {
    return switch (status) {
      'Pending' => SalesColors.orange,
      'Processing' || 'Packed' || 'Shipped' || 'In Transit' => SalesColors.blue,
      'Delivered' || 'Completed' => SalesColors.green,
      'Cancelled' || 'Returned' => SalesColors.red,
      _ => SalesColors.muted,
    };
  }

  Color _paymentColor(String status) {
    return switch (status) {
      'Paid' => SalesColors.green,
      'Partial' => SalesColors.blue,
      'Pending' => SalesColors.orange,
      'Refunded' => SalesColors.red,
      _ => SalesColors.muted,
    };
  }

  Widget _pill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Widget _sumRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: SalesColors.muted)),
          Text(val,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final transitions =
        o.isPos ? const <String>[] : (_validTransitions[o.status] ?? []);

    return Scaffold(
      backgroundColor: SalesColors.bg,
      appBar: AppBar(
        backgroundColor: SalesColors.brand,
        foregroundColor: Colors.white,
        title: Text(o.orderNumber),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SalesColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(o.customerName,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(_when(o.date),
                      style: const TextStyle(
                          fontSize: 12.5, color: SalesColors.muted)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _pill(o.status, _statusColor(o.status)),
                      _pill(o.paymentStatus, _paymentColor(o.paymentStatus)),
                      _pill(o.priority, SalesColors.muted),
                      _pill(o.paymentMethod, SalesColors.brand),
                    ],
                  ),
                  if (o.shippingAddress.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text('Shipping: ${o.shippingAddress}',
                        style: const TextStyle(
                            fontSize: 13, color: SalesColors.muted)),
                  ],
                  if (transitions.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Update Status',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final next in transitions)
                          OutlinedButton(
                            onPressed: () {
                              setState(() => o.status = next);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Order updated to $next'),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                            child: Text('Mark $next'),
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 18),
                  const Text('Items',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  for (final item in o.items)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: SalesColors.bg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: SalesColors.line),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13)),
                                Text(
                                    '${item.quantity} × ${_pkr(item.unitPrice)}'
                                    '${item.taxRate > 0 ? ' (+${item.taxRate.toStringAsFixed(0)}% tax)' : ''}',
                                    style: const TextStyle(
                                        fontSize: 11.5,
                                        color: SalesColors.muted)),
                              ],
                            ),
                          ),
                          Text(_pkr(item.lineTotal),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: SalesColors.brand)),
                        ],
                      ),
                    ),
                  const Divider(height: 24, color: SalesColors.line),
                  _sumRow('Subtotal', _pkr(o.itemsSubtotal)),
                  if (o.totalTax > 0) _sumRow('Tax', _pkr(o.totalTax)),
                  if (o.shippingCost > 0)
                    _sumRow('Shipping', _pkr(o.shippingCost)),
                  if (o.discountAmount > 0)
                    _sumRow('Discount', '-${_pkr(o.discountAmount)}'),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Grand Total',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800)),
                      Text(_pkr(o.grandTotal),
                          style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: SalesColors.brand)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Full-Page Create Sales Order Screen ───────────────────────────────
class CreateSalesOrderPage extends StatefulWidget {
  const CreateSalesOrderPage({super.key});

  @override
  State<CreateSalesOrderPage> createState() => _CreateSalesOrderPageState();
}

class _CreateSalesOrderPageState extends State<CreateSalesOrderPage> {
  var _customer = _orderCustomers.first;
  var _selectedProd = _orderProducts.first;
  final _qtyCtrl = TextEditingController(text: '1');
  final _shipAddrCtrl = TextEditingController();
  final _shipCostCtrl = TextEditingController(text: '0');
  final _discCtrl = TextEditingController(text: '0');
  final _notesCtrl = TextEditingController();
  var _priority = 'Medium';
  var _payMethod = 'Cash';
  var _payStatus = 'Pending';
  final _items = <SaleOrderItem>[];
  String? _error;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _shipAddrCtrl.dispose();
    _shipCostCtrl.dispose();
    _discCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_items.isEmpty) {
      setState(() => _error = 'Please add at least one item.');
      return;
    }
    final ship = double.tryParse(_shipCostCtrl.text.trim()) ?? 0;
    final disc = double.tryParse(_discCtrl.text.trim()) ?? 0;
    final num = 'SO-${2046 + _orders.length}';
    _orders.insert(
      0,
      PosSaleOrder(
        id: 'o${DateTime.now().millisecondsSinceEpoch}',
        orderNumber: num,
        customerName: _customer.$1,
        customerPhone: _customer.$2,
        customerEmail: _customer.$3,
        status: 'Pending',
        paymentStatus: _payStatus,
        priority: _priority,
        paymentMethod: _payMethod,
        shippingAddress: _shipAddrCtrl.text.trim(),
        shippingCost: ship,
        discountAmount: disc,
        notes: _notesCtrl.text.trim(),
        date: DateTime.now(),
        items: _items,
      ),
    );
    Navigator.of(context).pop(num);
  }

  @override
  Widget build(BuildContext context) {
    final subtotal = _items.fold(0.0, (s, i) => s + i.subtotal);
    final tax = _items.fold(0.0, (s, i) => s + i.taxAmount);
    final ship = double.tryParse(_shipCostCtrl.text.trim()) ?? 0;
    final disc = double.tryParse(_discCtrl.text.trim()) ?? 0;
    final grand = (subtotal + tax + ship - disc).clamp(0, double.infinity);

    return Scaffold(
      backgroundColor: SalesColors.bg,
      appBar: AppBar(
        backgroundColor: SalesColors.brand,
        foregroundColor: Colors.white,
        title: const Text('Create Sales Order'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: SalesColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Customer',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<(String, String, String)>(
                    initialValue: _customer,
                    isDense: true,
                    decoration: _boxDeco(),
                    items: [
                      for (final c in _orderCustomers)
                        DropdownMenuItem(value: c, child: Text(c.$1)),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _customer = v);
                    },
                  ),
                  const SizedBox(height: 14),
                  const Text('Add Item',
                      style: TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<
                            (String, String, double, double)>(
                          initialValue: _selectedProd,
                          isDense: true,
                          decoration: _boxDeco(),
                          items: [
                            for (final p in _orderProducts)
                              DropdownMenuItem(
                                value: p,
                                child: Text('${p.$1} (${_pkr(p.$3)})',
                                    overflow: TextOverflow.ellipsis),
                              ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _selectedProd = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 64,
                        child: TextField(
                          controller: _qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _boxDeco(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final qty = int.tryParse(_qtyCtrl.text.trim()) ?? 1;
                          if (qty <= 0) return;
                          setState(() {
                            _error = null;
                            final idx = _items
                                .indexWhere((i) => i.sku == _selectedProd.$2);
                            if (idx >= 0) {
                              _items[idx].quantity += qty;
                            } else {
                              _items.add(SaleOrderItem(
                                name: _selectedProd.$1,
                                sku: _selectedProd.$2,
                                quantity: qty,
                                unitPrice: _selectedProd.$3,
                                taxRate: _selectedProd.$4,
                              ));
                            }
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: SalesColors.brand,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Add'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (int i = 0; i < _items.length; i++)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(_items[i].name,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                          '${_items[i].quantity} × ${_pkr(_items[i].unitPrice)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_pkr(_items[i].lineTotal),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w700)),
                          IconButton(
                            icon: const Icon(Icons.close_rounded,
                                size: 18, color: SalesColors.red),
                            onPressed: () =>
                                setState(() => _items.removeAt(i)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _drop(
                          'Priority',
                          _priority,
                          const ['Low', 'Medium', 'High', 'Urgent'],
                          (v) => setState(() => _priority = v ?? 'Medium'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _drop(
                          'Payment Status',
                          _payStatus,
                          const ['Pending', 'Paid', 'Partial'],
                          (v) => setState(() => _payStatus = v ?? 'Pending'),
                        ),
                      ),
                    ],
                  ),
                  _drop(
                    'Payment Method',
                    _payMethod,
                    const ['Cash', 'Bank Transfer', 'Credit Card', 'Online'],
                    (v) => setState(() => _payMethod = v ?? 'Cash'),
                  ),
                  _field('Shipping Address', _shipAddrCtrl),
                  Row(
                    children: [
                      Expanded(
                        child: _field(
                          'Shipping Cost',
                          _shipCostCtrl,
                          keyboard: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _field(
                          'Discount (PKR)',
                          _discCtrl,
                          keyboard: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                  _field('Notes', _notesCtrl, lines: 2),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: SalesColors.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: SalesColors.line),
                    ),
                    child: Column(
                      children: [
                        _sumRow('Subtotal', _pkr(subtotal)),
                        _sumRow('Tax', _pkr(tax)),
                        _sumRow('Shipping', _pkr(ship)),
                        _sumRow('Discount', '-${_pkr(disc)}'),
                        const Divider(color: SalesColors.line),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Grand Total',
                                style: TextStyle(fontWeight: FontWeight.w800)),
                            Text(_pkr(grand.toDouble()),
                                style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: SalesColors.brand)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 8),
                    Text(_error!,
                        style: const TextStyle(
                            color: SalesColors.red, fontSize: 12.5)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            border: Border(top: BorderSide(color: SalesColors.line)),
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: SalesColors.brand,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Create Order',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sumRow(String label, String val) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 13, color: SalesColors.muted)),
          Text(val,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController ctrl, {
    TextInputType? keyboard,
    int lines = 1,
    ValueChanged<String>? onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          TextField(
            controller: ctrl,
            keyboardType: keyboard,
            maxLines: lines,
            onChanged: onChanged,
            decoration: _boxDeco(),
          ),
        ],
      ),
    );
  }

  Widget _drop(
    String label,
    String value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
          DropdownButtonFormField<String>(
            initialValue: value,
            isDense: true,
            decoration: _boxDeco(),
            items: [
              for (final item in items)
                DropdownMenuItem(value: item, child: Text(item)),
            ],
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  InputDecoration _boxDeco() {
    return InputDecoration(
      filled: true,
      fillColor: SalesColors.bg,
      isDense: true,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: SalesColors.brand),
      ),
    );
  }
}

