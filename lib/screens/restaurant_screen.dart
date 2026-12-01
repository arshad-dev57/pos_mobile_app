import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:flutter/material.dart';

class RestColors {
  static const navy = Color(0xFF0B1B4D);
  static const navyDeep = Color(0xFF071236);
  static const brand = Color(0xFF014582);
  static const accent = Color(0xFF2563EB);
  static const gold = Color(0xFFF5B642);
  static const bg = Color(0xFFF8FAFC);
  static const card = Colors.white;
  static const line = Color(0xFFE2E8F0);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const orange = Color(0xFFC2410C);
  static const orangeBg = Color(0xFFFFF7ED);
  static const green = Color(0xFF16A34A);
  static const greenBg = Color(0xFFDCFCE7);

  static const kdsBg = Color(0xFF0F172A);
  static const kdsPanel = Color(0xFF1E293B);
  static const kdsCard = Color(0xFF273549);
  static const kdsLine = Color(0xFF334155);
  static const kdsText = Color(0xFFF8FAFC);
  static const kdsMuted = Color(0xFF94A3B8);
  static const kdsNew = Color(0xFFF59E0B);
  static const kdsPrep = Color(0xFF38BDF8);
  static const kdsReady = Color(0xFF34D399);
  static const kdsDanger = Color(0xFFF87171);
}

class _RestNavItem {
  final String key;
  final String label;
  final IconData icon;
  const _RestNavItem(this.key, this.label, this.icon);
}

const _restNavItems = [
  _RestNavItem('kds', 'Kitchen Display', Icons.soup_kitchen_rounded),
  _RestNavItem('ready', 'Ready Orders', Icons.room_service_rounded),
  _RestNavItem('order', 'New Order', Icons.restaurant_menu_rounded),
];

enum KitchenStage { newOrder, preparing, ready, served }

class KitchenLine {
  final String productName;
  final int quantity;
  final double price;
  final String station;
  final String notes;

  const KitchenLine({
    required this.productName,
    required this.quantity,
    required this.price,
    required this.station,
    this.notes = '',
  });
}

class KitchenTicket {
  final String id;
  final String ticketNumber;
  final String tokenNumber;
  final String orderType; 
  final String tableLabel;
  final String waiter;
  final String priority; 
  final String notes;
  final DateTime sentAt;
  final List<KitchenLine> lines;
  KitchenStage stage;

  KitchenTicket({
    required this.id,
    required this.ticketNumber,
    required this.tokenNumber,
    required this.orderType,
    this.tableLabel = '',
    this.waiter = '',
    this.priority = 'normal',
    this.notes = '',
    required this.sentAt,
    required this.lines,
    this.stage = KitchenStage.newOrder,
  });

  double get total =>
      lines.fold(0.0, (sum, l) => sum + l.price * l.quantity);

  int get elapsedMinutes => DateTime.now().difference(sentAt).inMinutes;
  bool get isDelayed => elapsedMinutes >= 15 && stage != KitchenStage.ready;
}

class _MenuItem {
  final String id;
  final String name;
  final double price;
  final String station;
  final String category;

  const _MenuItem({
    required this.id,
    required this.name,
    required this.price,
    required this.station,
    required this.category,
  });
}

const _menuItems = [
  _MenuItem(
    id: 'm1',
    name: 'Zinger Burger',
    price: 550,
    station: 'Grill',
    category: 'Burgers',
  ),
  _MenuItem(
    id: 'm2',
    name: 'Club Sandwich',
    price: 480,
    station: 'Grill',
    category: 'Sandwiches',
  ),
  _MenuItem(
    id: 'm3',
    name: 'Chicken Tikka Pizza (L)',
    price: 1650,
    station: 'Oven',
    category: 'Pizza',
  ),
  _MenuItem(
    id: 'm4',
    name: 'Loaded Fries',
    price: 380,
    station: 'Fryer',
    category: 'Sides',
  ),
  _MenuItem(
    id: 'm5',
    name: 'Mint Margarita',
    price: 240,
    station: 'Beverages',
    category: 'Drinks',
  ),
  _MenuItem(
    id: 'm6',
    name: 'Cold Coffee',
    price: 320,
    station: 'Beverages',
    category: 'Drinks',
  ),
  _MenuItem(
    id: 'm7',
    name: 'Chicken Alfredo Pasta',
    price: 920,
    station: 'Grill',
    category: 'Pasta',
  ),
  _MenuItem(
    id: 'm8',
    name: 'Molten Lava Cake',
    price: 450,
    station: 'Oven',
    category: 'Desserts',
  ),
];

// ── Shared Restaurant Queue (persists across navigations) ────────────
int _ticketSeq = 105;
int _tokenSeq = 15;

final _tickets = <KitchenTicket>[
  KitchenTicket(
    id: 'kt1',
    ticketNumber: '101',
    tokenNumber: 'T011',
    orderType: 'dine_in',
    tableLabel: 'T3',
    waiter: 'Arshad',
    priority: 'urgent',
    notes: 'Serve all items together',
    sentAt: DateTime.now().subtract(const Duration(minutes: 18)),
    stage: KitchenStage.newOrder,
    lines: const [
      KitchenLine(
        productName: 'Zinger Burger',
        quantity: 2,
        price: 550,
        station: 'Grill',
        notes: 'Extra cheese, no mayo',
      ),
      KitchenLine(
        productName: 'Loaded Fries',
        quantity: 1,
        price: 380,
        station: 'Fryer',
      ),
      KitchenLine(
        productName: 'Mint Margarita',
        quantity: 2,
        price: 240,
        station: 'Beverages',
      ),
    ],
  ),
  KitchenTicket(
    id: 'kt2',
    ticketNumber: '102',
    tokenNumber: 'T012',
    orderType: 'takeaway',
    waiter: 'Bilal',
    sentAt: DateTime.now().subtract(const Duration(minutes: 7)),
    stage: KitchenStage.newOrder,
    lines: const [
      KitchenLine(
        productName: 'Club Sandwich',
        quantity: 1,
        price: 480,
        station: 'Grill',
      ),
      KitchenLine(
        productName: 'Cold Coffee',
        quantity: 1,
        price: 320,
        station: 'Beverages',
      ),
    ],
  ),
  KitchenTicket(
    id: 'kt3',
    ticketNumber: '103',
    tokenNumber: 'T013',
    orderType: 'dine_in',
    tableLabel: 'T6',
    waiter: 'Arshad',
    sentAt: DateTime.now().subtract(const Duration(minutes: 11)),
    stage: KitchenStage.preparing,
    lines: const [
      KitchenLine(
        productName: 'Chicken Tikka Pizza (L)',
        quantity: 1,
        price: 1650,
        station: 'Oven',
        notes: 'Well done crust',
      ),
      KitchenLine(
        productName: 'Chicken Alfredo Pasta',
        quantity: 1,
        price: 920,
        station: 'Grill',
      ),
    ],
  ),
  KitchenTicket(
    id: 'kt4',
    ticketNumber: '104',
    tokenNumber: 'T014',
    orderType: 'delivery',
    waiter: 'Sara',
    sentAt: DateTime.now().subtract(const Duration(minutes: 14)),
    stage: KitchenStage.ready,
    lines: const [
      KitchenLine(
        productName: 'Zinger Burger',
        quantity: 3,
        price: 550,
        station: 'Grill',
      ),
      KitchenLine(
        productName: 'Molten Lava Cake',
        quantity: 2,
        price: 450,
        station: 'Oven',
      ),
    ],
  ),
];

// ── Helpers ──────────────────────────────────────────────────────────
String _pkr(double v) {
  final s = v.abs().toStringAsFixed(v.abs() % 1 == 0 ? 0 : 2);
  final parts = s.split('.');
  final buf = StringBuffer();
  final intPart = parts[0];
  for (int i = 0; i < intPart.length; i++) {
    if (i > 0 && (intPart.length - i) % 3 == 0) buf.write(',');
    buf.write(intPart[i]);
  }
  return 'PKR $buf${parts.length > 1 ? '.${parts[1]}' : ''}';
}

String _orderTypeLabel(String t) {
  if (t == 'takeaway') return 'Takeaway';
  if (t == 'delivery') return 'Delivery';
  return 'Dine in';
}

String _fmtTime(DateTime d) {
  final hh = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final mm = d.minute.toString().padLeft(2, '0');
  final ap = d.hour < 12 ? 'AM' : 'PM';
  return '$hh:$mm $ap';
}

// ── Restaurant Module Screen (Separate module with Sidebar) ──────────
class RestaurantModuleScreen extends StatefulWidget {
  const RestaurantModuleScreen({super.key});

  @override
  State<RestaurantModuleScreen> createState() =>
      _RestaurantModuleScreenState();
}

class _RestaurantModuleScreenState extends State<RestaurantModuleScreen> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  String _section = 'kds'; // kds | ready | order

  // KDS state
  String _stationFilter = '';
  int _mobileKdsCol = 0; // 0: New | 1: Preparing | 2: Ready

  // Ready orders filters
  final _readyTicketCtrl = TextEditingController();
  final _readyTableCtrl = TextEditingController();
  String _readyTypeFilter = '';

  // New kitchen order state
  String _newOrderType = 'dine_in';
  String _newTable = 'T1';
  String _newPriority = 'normal';
  final _newWaiterCtrl = TextEditingController(text: 'Arshad');
  final _newNotesCtrl = TextEditingController();
  final Map<String, int> _draftQty = {};

  bool get _wideSidebar => MediaQuery.sizeOf(context).width >= 900;
  bool get _wideBoard => MediaQuery.sizeOf(context).width >= 900;
  bool get _wideContent => MediaQuery.sizeOf(context).width >= 800;

  @override
  void initState() {
    super.initState();
    _loadKitchenOrders();
  }

  Future<void> _loadKitchenOrders() async {
    final token = AuthController.instance.session?.accessToken ?? '';
    if (token.isEmpty) return;
    final res = await PosApiService.instance.getKitchenOrders(token);
    if (!mounted || !res.success || res.data is! List) return;
    final rows = (res.data as List).whereType<Map>().toList();
    if (rows.isEmpty) return;
    setState(() {
      _tickets
        ..clear()
        ..addAll(rows.map((o) {
          final rawItems = o['items'] is List ? o['items'] as List : const [];
          final status = (o['status'] ?? 'new').toString().toLowerCase();
          final stage = status.contains('ready')
              ? KitchenStage.ready
              : (status.contains('prep')
                  ? KitchenStage.preparing
                  : KitchenStage.newOrder);
          return KitchenTicket(
            id: (o['id'] ?? '').toString(),
            ticketNumber: (o['ticketNumber'] ?? o['orderNumber'] ?? '#KOT')
                .toString(),
            tokenNumber: (o['tokenNumber'] ?? '').toString(),
            orderType: (o['orderType'] ?? 'dine_in').toString(),
            tableLabel: (o['tableLabel'] ?? o['table'] ?? '').toString(),
            waiter: (o['waiter'] ?? '').toString(),
            priority: (o['priority'] ?? 'normal').toString(),
            notes: (o['notes'] ?? '').toString(),
            sentAt: DateTime.tryParse((o['createdAt'] ?? '').toString()) ??
                DateTime.now(),
            stage: stage,
            lines: rawItems
                .whereType<Map>()
                .map((i) => KitchenLine(
                      productName:
                          (i['productName'] ?? i['name'] ?? 'Item').toString(),
                      quantity: int.tryParse('${i['quantity'] ?? 1}') ?? 1,
                      station: (i['station'] ?? 'Kitchen').toString(),
                      price: double.tryParse('${i['price'] ?? 0}') ?? 0,
                    ))
                .toList(),
          );
        }));
    });
  }

  @override
  void dispose() {
    _readyTicketCtrl.dispose();
    _readyTableCtrl.dispose();
    _newWaiterCtrl.dispose();
    _newNotesCtrl.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1500),
      ),
    );
  }

  void _selectSection(String key, {bool closeDrawer = false}) {
    setState(() => _section = key);
    if (closeDrawer) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isKds = _section == 'kds';
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: isKds ? RestColors.kdsBg : RestColors.bg,
      drawer: _wideSidebar
          ? null
          : Drawer(
              width: 280,
              backgroundColor: RestColors.navy,
              shape: const RoundedRectangleBorder(),
              child: _sidebar(closeDrawer: true),
            ),
      body: Row(
        children: [
          if (_wideSidebar)
            SizedBox(
              width: 256,
              child: _sidebar(closeDrawer: false),
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _topBar(isKds: isKds),
                  Expanded(child: _body()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Sidebar ────────────────────────────────────────────────────────
  Widget _sidebar({required bool closeDrawer}) {
    final readyCount =
        _tickets.where((t) => t.stage == KitchenStage.ready).length;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [RestColors.navy, RestColors.navyDeep],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 16, 12),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: RestColors.gold,
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Icon(Icons.restaurant_rounded,
                        color: RestColors.navy, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Restaurant',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w800)),
                        Text('KDS · Orders · Tables',
                            style:
                                TextStyle(color: Colors.white60, fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    if (closeDrawer) Navigator.of(context).pop();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                  label: const Text('Back to POS'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.25)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: _restNavItems.length,
                itemBuilder: (_, i) {
                  final item = _restNavItems[i];
                  final active = _section == item.key;
                  final badge = item.key == 'ready' && readyCount > 0
                      ? readyCount
                      : null;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () =>
                          _selectSection(item.key, closeDrawer: closeDrawer),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 11),
                        decoration: BoxDecoration(
                          color: active
                              ? RestColors.accent
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(item.icon,
                                size: 19,
                                color:
                                    active ? Colors.white : Colors.white60),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color:
                                      active ? Colors.white : Colors.white70,
                                ),
                              ),
                            ),
                            if (badge != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: RestColors.gold,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  '$badge',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: RestColors.navy,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Top Bar ────────────────────────────────────────────────────────
  Widget _topBar({required bool isKds}) {
    final current = _restNavItems.firstWhere((i) => i.key == _section);
    return Container(
      color: isKds ? RestColors.kdsPanel : Colors.white,
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      child: Row(
        children: [
          if (!_wideSidebar)
            IconButton(
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: Icon(Icons.menu_rounded,
                  color: isKds ? Colors.white : RestColors.navy),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Restaurant · ${current.label}',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: isKds ? RestColors.kdsText : RestColors.ink,
                  ),
                ),
                Text(
                  isKds
                      ? 'Live kitchen queue · New → Preparing → Ready'
                      : 'Dine-in · Takeaway · Delivery',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isKds ? RestColors.kdsMuted : RestColors.muted,
                  ),
                ),
              ],
            ),
          ),
          if (isKds)
            Text(
              _fmtTime(DateTime.now()),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: RestColors.kdsText,
              ),
            ),
          if (!_wideSidebar)
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: Icon(Icons.point_of_sale_rounded,
                  size: 17, color: isKds ? RestColors.kdsPrep : null),
              label: Text('POS',
                  style: TextStyle(
                      color: isKds ? RestColors.kdsPrep : null)),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    return switch (_section) {
      'kds' => _kdsView(),
      'ready' => _readyOrdersView(),
      'order' => _newOrderView(),
      _ => _kdsView(),
    };
  }

  // ══════════════════════════════════════════════════════════════════
  //  1. KITCHEN DISPLAY (KDS)
  // ══════════════════════════════════════════════════════════════════
  List<KitchenTicket> _ticketsForStage(KitchenStage stage) {
    return _tickets.where((t) {
      if (t.stage != stage) return false;
      if (_stationFilter.isEmpty) return true;
      return t.lines.any((l) => l.station == _stationFilter);
    }).toList();
  }

  Widget _kdsView() {
    final newOrders = _ticketsForStage(KitchenStage.newOrder);
    final preparing = _ticketsForStage(KitchenStage.preparing);
    final ready = _ticketsForStage(KitchenStage.ready);

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: const BoxDecoration(
            color: RestColors.kdsBg,
            border: Border(bottom: BorderSide(color: RestColors.kdsLine)),
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF22C55E),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 150,
                    child: DropdownButtonFormField<String>(
                      initialValue: _stationFilter,
                      dropdownColor: RestColors.kdsPanel,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: RestColors.kdsText),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: true,
                        fillColor: RestColors.kdsPanel,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: RestColors.kdsLine),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide:
                              const BorderSide(color: RestColors.kdsLine),
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(value: '', child: Text('All stations')),
                        DropdownMenuItem(value: 'Grill', child: Text('Grill')),
                        DropdownMenuItem(value: 'Oven', child: Text('Oven')),
                        DropdownMenuItem(value: 'Fryer', child: Text('Fryer')),
                        DropdownMenuItem(
                            value: 'Beverages', child: Text('Beverages')),
                      ],
                      onChanged: (v) =>
                          setState(() => _stationFilter = v ?? ''),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () {
                      setState(() {});
                      _toast('Kitchen queue refreshed');
                    },
                    icon: const Icon(Icons.refresh_rounded,
                        color: RestColors.kdsPrep),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _kdsKpi('New', newOrders.length, RestColors.kdsNew),
                  const SizedBox(width: 8),
                  _kdsKpi('Preparing', preparing.length, RestColors.kdsPrep),
                  const SizedBox(width: 8),
                  _kdsKpi('Ready', ready.length, RestColors.kdsReady),
                ],
              ),
            ],
          ),
        ),
        if (!_wideBoard) _mobileKdsTabs(newOrders, preparing, ready),
        Expanded(
          child: _wideBoard
              ? Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _kdsColumn(
                          'NEW ORDERS',
                          newOrders,
                          RestColors.kdsNew,
                          KitchenStage.newOrder,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _kdsColumn(
                          'PREPARING',
                          preparing,
                          RestColors.kdsPrep,
                          KitchenStage.preparing,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _kdsColumn(
                          'READY',
                          ready,
                          RestColors.kdsReady,
                          KitchenStage.ready,
                        ),
                      ),
                    ],
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.all(12),
                  child: _mobileKdsCol == 0
                      ? _kdsColumn('NEW ORDERS', newOrders, RestColors.kdsNew,
                          KitchenStage.newOrder)
                      : _mobileKdsCol == 1
                          ? _kdsColumn('PREPARING', preparing,
                              RestColors.kdsPrep, KitchenStage.preparing)
                          : _kdsColumn('READY', ready, RestColors.kdsReady,
                              KitchenStage.ready),
                ),
        ),
      ],
    );
  }

  Widget _mobileKdsTabs(
    List<KitchenTicket> n,
    List<KitchenTicket> p,
    List<KitchenTicket> r,
  ) {
    Widget tab(String label, int count, int idx, Color color) {
      final active = _mobileKdsCol == idx;
      return Expanded(
        child: InkWell(
          onTap: () => setState(() => _mobileKdsCol = idx),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: active ? RestColors.kdsPanel : RestColors.kdsBg,
              border: Border(
                bottom: BorderSide(
                  color: active ? color : RestColors.kdsLine,
                  width: active ? 2.5 : 1,
                ),
              ),
            ),
            child: Text(
              '$label ($count)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: active ? color : RestColors.kdsMuted,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab('New', n.length, 0, RestColors.kdsNew),
        tab('Preparing', p.length, 1, RestColors.kdsPrep),
        tab('Ready', r.length, 2, RestColors.kdsReady),
      ],
    );
  }

  Widget _kdsKpi(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: RestColors.kdsPanel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: RestColors.kdsLine),
      ),
      child: Column(
        children: [
          Text(label.toUpperCase(),
              style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: RestColors.kdsMuted)),
          Text('$count',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _kdsColumn(
    String title,
    List<KitchenTicket> orders,
    Color accent,
    KitchenStage stage,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: RestColors.kdsPanel,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: RestColors.kdsLine),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              border: const Border(
                  bottom: BorderSide(color: RestColors.kdsLine)),
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.2),
                  Colors.transparent,
                ],
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: accent,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${orders.length}',
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: accent),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: orders.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Queue clear',
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: RestColors.kdsText)),
                          SizedBox(height: 4),
                          Text('No orders in this stage',
                              style: TextStyle(
                                  fontSize: 12, color: RestColors.kdsMuted)),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: orders.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _kdsTicketCard(orders[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _kdsTicketCard(KitchenTicket t) {
    final delayed = t.isDelayed;
    final mins = t.elapsedMinutes;
    final elapsedText = mins < 1 ? 'just now' : '${mins}m';
    final tableText = t.tableLabel.isNotEmpty
        ? 'Table ${t.tableLabel}'
        : _orderTypeLabel(t.orderType);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: RestColors.kdsCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: delayed ? RestColors.kdsDanger : RestColors.kdsLine,
          width: delayed ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '#${t.ticketNumber}',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: RestColors.kdsText,
                          ),
                        ),
                        if (t.priority != 'normal') ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: RestColors.kdsNew.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              t.priority.toUpperCase(),
                              style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFFFCD34D)),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$tableText · Token ${t.tokenNumber}',
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: RestColors.kdsText),
                    ),
                    Text(
                      '${t.waiter.isNotEmpty ? '${t.waiter} · ' : ''}${_fmtTime(t.sentAt)}',
                      style: const TextStyle(
                          fontSize: 11, color: RestColors.kdsMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: delayed
                      ? RestColors.kdsDanger.withValues(alpha: 0.2)
                      : RestColors.kdsMuted.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  elapsedText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: delayed
                        ? const Color(0xFFFECACA)
                        : RestColors.kdsText,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Divider(height: 1, color: RestColors.kdsLine),
          ),
          for (final l in t.lines) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 32,
                  child: Text(
                    '${l.quantity}×',
                    style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: RestColors.kdsPrep),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.productName.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: RestColors.kdsText,
                        ),
                      ),
                      if (l.notes.isNotEmpty)
                        Text('★ ${l.notes}',
                            style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: RestColors.kdsNew)),
                      Text(l.station,
                          style: const TextStyle(
                              fontSize: 10.5, color: RestColors.kdsMuted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
          ],
          if (t.notes.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 4),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: RestColors.kdsBg.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Note: ${t.notes}',
                style:
                    const TextStyle(fontSize: 11.5, color: RestColors.kdsText),
              ),
            ),
          if (t.stage == KitchenStage.newOrder ||
              t.stage == KitchenStage.preparing) ...[
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                onPressed: () {
                  setState(() {
                    if (t.stage == KitchenStage.newOrder) {
                      t.stage = KitchenStage.preparing;
                      _toast('Ticket #${t.ticketNumber} started cooking');
                    } else {
                      t.stage = KitchenStage.ready;
                      _toast('Ticket #${t.ticketNumber} marked Ready');
                    }
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: t.stage == KitchenStage.newOrder
                      ? RestColors.kdsPrep
                      : RestColors.kdsReady,
                  foregroundColor: RestColors.kdsBg,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(
                  t.stage == KitchenStage.newOrder
                      ? 'Start cooking'
                      : 'Mark ready',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  2. READY ORDERS (Cashier pickup & payment)
  // ══════════════════════════════════════════════════════════════════
  Widget _readyOrdersView() {
    final ticketQ = _readyTicketCtrl.text.trim().toLowerCase();
    final tableQ = _readyTableCtrl.text.trim().toLowerCase();
    final readyList = _tickets.where((t) {
      if (t.stage != KitchenStage.ready) return false;
      if (ticketQ.isNotEmpty &&
          !t.ticketNumber.toLowerCase().contains(ticketQ)) {
        return false;
      }
      if (tableQ.isNotEmpty &&
          !t.tableLabel.toLowerCase().contains(tableQ)) {
        return false;
      }
      if (_readyTypeFilter.isNotEmpty && t.orderType != _readyTypeFilter) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Ready orders',
                            style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: RestColors.ink)),
                        Text(
                            'Kitchen-ready tickets — collect payment and mark served.',
                            style: TextStyle(
                                fontSize: 12, color: RestColors.muted)),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      setState(() {});
                      _toast('Ready orders refreshed');
                    },
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _readyTicketCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: _lightDeco('Ticket #'),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _readyTableCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: _lightDeco('Table'),
                    ),
                  ),
                  SizedBox(
                    width: 150,
                    child: DropdownButtonFormField<String>(
                      initialValue: _readyTypeFilter,
                      decoration: _lightDeco('Order type'),
                      items: const [
                        DropdownMenuItem(value: '', child: Text('All types')),
                        DropdownMenuItem(
                            value: 'dine_in', child: Text('Dine in')),
                        DropdownMenuItem(
                            value: 'takeaway', child: Text('Takeaway')),
                        DropdownMenuItem(
                            value: 'delivery', child: Text('Delivery')),
                      ],
                      onChanged: (v) =>
                          setState(() => _readyTypeFilter = v ?? ''),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: RestColors.line),
        Expanded(
          child: readyList.isEmpty
              ? const Center(
                  child: Text('No ready orders waiting for payment',
                      style: TextStyle(color: RestColors.muted)),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(14),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: _wideContent ? 3 : 1,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 230,
                  ),
                  itemCount: readyList.length,
                  itemBuilder: (_, i) => _readyOrderCard(readyList[i]),
                ),
        ),
      ],
    );
  }

  Widget _readyOrderCard(KitchenTicket t) {
    final place = t.tableLabel.isNotEmpty
        ? 'Table ${t.tableLabel}'
        : _orderTypeLabel(t.orderType);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: RestColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('#${t.ticketNumber}',
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: RestColors.brand)),
              const SizedBox(width: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: RestColors.greenBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text('READY',
                    style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: RestColors.green)),
              ),
              const Spacer(),
              Text('Token ${t.tokenNumber}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: RestColors.muted)),
            ],
          ),
          const SizedBox(height: 4),
          Text('$place · ${t.waiter}',
              style: const TextStyle(fontSize: 12.5, color: RestColors.muted)),
          const Divider(height: 16, color: RestColors.line),
          Expanded(
            child: ListView(
              children: [
                for (final l in t.lines)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text('${l.quantity}× ${l.productName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5)),
                        ),
                        Text(_pkr(l.price * l.quantity),
                            style: const TextStyle(
                                fontSize: 12, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 12, color: RestColors.line),
          Row(
            children: [
              Text(_pkr(t.total),
                  style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: RestColors.ink)),
              const Spacer(),
              ElevatedButton(
                onPressed: () {
                  setState(() => t.stage = KitchenStage.served);
                  _toast('Payment collected for #${t.ticketNumber}');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: RestColors.brand,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Collect Payment',
                    style:
                        TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════
  //  3. NEW KITCHEN ORDER
  // ══════════════════════════════════════════════════════════════════
  Widget _newOrderView() {
    if (_wideContent) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 3, child: _menuGrid()),
          SizedBox(width: 360, child: _orderTicketPanel()),
        ],
      );
    }
    return Column(
      children: [
        Expanded(child: _menuGrid()),
        _orderTicketPanel(compact: true),
      ],
    );
  }

  Widget _menuGrid() {
    return GridView.builder(
      padding: const EdgeInsets.all(14),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _wideContent ? 3 : 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 118,
      ),
      itemCount: _menuItems.length,
      itemBuilder: (_, i) {
        final m = _menuItems[i];
        final qty = _draftQty[m.id] ?? 0;
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() => _draftQty[m.id] = qty + 1),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: qty > 0 ? RestColors.brand : RestColors.line,
                width: qty > 0 ? 1.5 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: RestColors.orangeBg,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(m.station,
                          style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: RestColors.orange)),
                    ),
                    const Spacer(),
                    if (qty > 0)
                      CircleAvatar(
                        radius: 12,
                        backgroundColor: RestColors.brand,
                        child: Text('$qty',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
                const Spacer(),
                Text(m.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(_pkr(m.price),
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: RestColors.brand)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _orderTicketPanel({bool compact = false}) {
    final selected = _menuItems
        .where((m) => (_draftQty[m.id] ?? 0) > 0)
        .toList();
    final total = selected.fold<double>(
        0, (s, m) => s + m.price * (_draftQty[m.id] ?? 0));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          left: BorderSide(color: RestColors.line),
          top: BorderSide(color: RestColors.line),
        ),
      ),
      child: Column(
        mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Kitchen Order Details',
              style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: RestColors.ink)),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _newOrderType,
                  decoration: _lightDeco('Order type'),
                  items: const [
                    DropdownMenuItem(value: 'dine_in', child: Text('Dine in')),
                    DropdownMenuItem(
                        value: 'takeaway', child: Text('Takeaway')),
                    DropdownMenuItem(
                        value: 'delivery', child: Text('Delivery')),
                  ],
                  onChanged: (v) =>
                      setState(() => _newOrderType = v ?? 'dine_in'),
                ),
              ),
              if (_newOrderType == 'dine_in') ...[
                const SizedBox(width: 8),
                SizedBox(
                  width: 90,
                  child: DropdownButtonFormField<String>(
                    initialValue: _newTable,
                    decoration: _lightDeco('Table'),
                    items: [
                      for (int i = 1; i <= 8; i++)
                        DropdownMenuItem(value: 'T$i', child: Text('T$i')),
                    ],
                    onChanged: (v) => setState(() => _newTable = v ?? 'T1'),
                  ),
                ),
              ],
              const SizedBox(width: 8),
              SizedBox(
                width: 100,
                child: DropdownButtonFormField<String>(
                  initialValue: _newPriority,
                  decoration: _lightDeco('Priority'),
                  items: const [
                    DropdownMenuItem(value: 'normal', child: Text('Normal')),
                    DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                  ],
                  onChanged: (v) =>
                      setState(() => _newPriority = v ?? 'normal'),
                ),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newWaiterCtrl,
                    decoration: _lightDeco('Waiter'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _newNotesCtrl,
                    decoration: _lightDeco('Order note'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(height: 1, color: RestColors.line),
            Expanded(
              child: selected.isEmpty
                  ? const Center(
                      child: Text('Tap menu items to add to ticket',
                          style: TextStyle(color: RestColors.muted)),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: selected.length,
                      itemBuilder: (_, i) {
                        final m = selected[i];
                        final q = _draftQty[m.id] ?? 0;
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(m.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 13)),
                          subtitle: Text(_pkr(m.price * q),
                              style: const TextStyle(fontSize: 12)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                    Icons.remove_circle_outline,
                                    size: 20),
                                onPressed: () => setState(() {
                                  if (q <= 1) {
                                    _draftQty.remove(m.id);
                                  } else {
                                    _draftQty[m.id] = q - 1;
                                  }
                                }),
                              ),
                              Text('$q',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              IconButton(
                                icon: const Icon(
                                    Icons.add_circle_outline,
                                    size: 20),
                                onPressed: () =>
                                    setState(() => _draftQty[m.id] = q + 1),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ] else
            const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: selected.isEmpty ? null : _sendToKitchen,
              icon: const Icon(Icons.soup_kitchen_rounded, size: 19),
              label: Text(
                selected.isEmpty
                    ? 'Send to Kitchen'
                    : 'Send to Kitchen · ${_pkr(total)}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: RestColors.orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _sendToKitchen() {
    final selected = _menuItems
        .where((m) => (_draftQty[m.id] ?? 0) > 0)
        .toList();
    if (selected.isEmpty) return;

    final tNum = '${_ticketSeq++}';
    final tok = 'T${(_tokenSeq++).toString().padLeft(3, '0')}';

    setState(() {
      _tickets.insert(
        0,
        KitchenTicket(
          id: 'kt${DateTime.now().millisecondsSinceEpoch}',
          ticketNumber: tNum,
          tokenNumber: tok,
          orderType: _newOrderType,
          tableLabel: _newOrderType == 'dine_in' ? _newTable : '',
          waiter: _newWaiterCtrl.text.trim(),
          priority: _newPriority,
          notes: _newNotesCtrl.text.trim(),
          sentAt: DateTime.now(),
          stage: KitchenStage.newOrder,
          lines: [
            for (final m in selected)
              KitchenLine(
                productName: m.name,
                quantity: _draftQty[m.id]!,
                price: m.price,
                station: m.station,
              ),
          ],
        ),
      );
      _draftQty.clear();
      _newNotesCtrl.clear();
      _section = 'kds';
    });
    _toast('Ticket #$tNum (Token $tok) sent to Kitchen');
  }

  InputDecoration _lightDeco(String label) {
    return InputDecoration(
      labelText: label,
      isDense: true,
      filled: true,
      fillColor: RestColors.bg,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: RestColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(9),
        borderSide: const BorderSide(color: RestColors.line),
      ),
    );
  }
}

