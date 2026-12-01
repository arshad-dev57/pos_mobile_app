import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/screens/accounts_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/categories_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/customers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/login_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/products_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/reports_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/returns_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sales_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/stock_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/suppliers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/expiry_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_admin_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/restaurant_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/settings_screen.dart';
import 'package:flutter/material.dart';

class K {
  static const bg = Color(0xFFF4F6FB);
  static const accent = Color(0xFF2563EB);
  static const accentSoft = Color(0xFFEAF0FF);
  static const navy = Color(0xFF0B1B4D);
  static const navyDeep = Color(0xFF071236);
  static const gold = Color(0xFFF5B642);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF64748B);
  static const line = Color(0xFFE5EAF3);
  static const green = Color(0xFF10B981);
  static const red = Color(0xFFEF4444);
  static const orange = Color(0xFFF97316);
  static const purple = Color(0xFF8B5CF6);
}

// ======================= Dummy data (UI only) =======================
class NavItem {
  final IconData icon;
  final String label;
  final int? badge;
  const NavItem(this.icon, this.label, [this.badge]);
}

const _navItems = [
  NavItem(Icons.dashboard_rounded, 'Dashboard'),
  NavItem(Icons.point_of_sale_rounded, 'New Sale'),
  NavItem(Icons.receipt_long_rounded, 'Orders', 4),
  NavItem(Icons.assignment_return_rounded, 'Returns'),
  NavItem(Icons.pause_circle_rounded, 'Held'),
  NavItem(Icons.people_alt_rounded, 'Customers'),
  NavItem(Icons.local_shipping_rounded, 'Suppliers'),
  NavItem(Icons.category_rounded, 'Categories'),
  NavItem(Icons.inventory_2_rounded, 'Products'),
  NavItem(Icons.warehouse_rounded, 'Inventory'),
  NavItem(Icons.event_busy_rounded, 'Expiry'),
  NavItem(Icons.bar_chart_rounded, 'Reports'),
  NavItem(Icons.admin_panel_settings_rounded, 'POS Admin'),
  NavItem(Icons.account_balance_wallet_rounded, 'Accounts'),
  NavItem(Icons.settings_rounded, 'Settings'),
  NavItem(Icons.restaurant_rounded, 'Restaurant'),
];

class Txn {
  final String invoice, customer, method, time, status;
  final double amount;
  const Txn(
    this.invoice,
    this.customer,
    this.method,
    this.time,
    this.amount,
    this.status,
  );
}

const _txns = [
  Txn('#INV-2041', 'Walk-in Customer', 'Cash', '10:42 AM', 4250, 'Paid'),
  Txn('#INV-2040', 'Ayesha Traders', 'Card', '10:18 AM', 18900, 'Paid'),
  Txn('#INV-2039', 'Bilal Ahmed', 'Easypaisa', '09:55 AM', 2780, 'Paid'),
  Txn('#INV-2038', 'Walk-in Customer', 'Cash', '09:31 AM', 960, 'Hold'),
  Txn('#INV-2037', 'Hassan Store', 'Card', '09:12 AM', 12400, 'Refund'),
];

// ======================= Page =======================
class PosHomePage extends StatefulWidget {
  final int initialIndex;
  const PosHomePage({super.key, this.initialIndex = 0});

  @override
  State<PosHomePage> createState() => _PosHomePageState();
}

class _PosHomePageState extends State<PosHomePage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, _navItems.length - 1);
  }

  void _openPosAdmin() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PosAdminScreen()),
    );
  }

  void _openAccounts() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const AccountsModuleScreen()),
    );
  }

  void _openRestaurant() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const RestaurantModuleScreen()),
    );
  }

  void _select(int i, {bool closeDrawer = false}) {
    if (closeDrawer) Navigator.of(context).pop();
    if (i == 12) {
      _openPosAdmin();
      return;
    }
    if (i == 13) {
      _openAccounts();
      return;
    }
    if (i == 15) {
      _openRestaurant();
      return;
    }
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final wide = w >= 900; // permanent sidebar

    return Scaffold(
      key: _scaffoldKey,
      // Phone / small tablet: sidebar drawer ke andar
      drawer: wide
          ? null
          : Drawer(
              width: 290,
              backgroundColor: K.navy,
              shape: const RoundedRectangleBorder(),
              child: _Sidebar(
                index: _index,
                onSelect: (i) => _select(i, closeDrawer: true),
              ),
            ),
      bottomNavigationBar: wide
          ? null
          : _BottomBar(
              index: _index,
              onSelect: (i) => _select(i),
              onMore: () => _scaffoldKey.currentState?.openDrawer(),
            ),
      body: Row(
        children: [
          if (wide)
            SizedBox(
              width: 260,
              child: _Sidebar(index: _index, onSelect: _select),
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  // Sell / Returns use full workspace; other tabs keep top bar
                  if (_index != 1 && _index != 3)
                    _TopBar(
                      wide: wide,
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                  if ((_index == 1 || _index == 3) && !wide)
                    _ModuleMobileHeader(
                      title: _index == 1 ? 'New Sale' : 'Returns',
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                  Expanded(
                    child: switch (_index) {
                      0 => _HomeContent(
                        onSell: () => _select(1),
                        onReturns: () => _select(3),
                        onHeld: () => _select(4),
                        onCustomers: () => _select(5),
                        onReports: () => _select(11),
                        onAccounts: _openAccounts,
                      ),
                      1 => const SellScreen(embedded: true),
                      2 => const SalesScreen(embedded: true),
                      3 => const ReturnsScreen(embedded: true),
                      4 => HeldScreen(
                        embedded: true,
                        onRecall: () => _select(1),
                      ),
                      5 => const CustomersScreen(embedded: true),
                      6 => const SuppliersScreen(embedded: true),
                      7 => const CategoriesScreen(embedded: true),
                      8 => const ProductsScreen(embedded: true),
                      9 => const StockScreen(embedded: true),
                      10 => const ExpiryScreen(embedded: true),
                      11 => const ReportsScreen(embedded: true),
                      14 => const SettingsScreen(embedded: true),
                      _ => _ComingSoon(item: _navItems[_index]),
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= Sidebar =======================
class _Sidebar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  const _Sidebar({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [K.navy, K.navyDeep],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Brand
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [K.gold, Color(0xFFE59A1B)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: K.gold.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: K.navy,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  RichText(
                    text: const TextSpan(
                      text: 'Bisonstechs ',
                      style: TextStyle(
                        fontSize: 17,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                      children: [
                        TextSpan(
                          text: 'POS',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: K.gold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'MAIN MENU',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w700,
                    color: Colors.white.withOpacity(0.4),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _navItems.length,
                itemBuilder: (_, i) => _SideTile(
                  item: _navItems[i],
                  active: i == index,
                  onTap: () => onSelect(i),
                ),
              ),
            ),
            // Shift card
            FutureBuilder<Map<String, dynamic>?>(
              future: LocalDb.instance.getActiveShift(),
              builder: (context, snap) {
                final shift = snap.data;
                final terminal = shift?['terminal'] is Map
                    ? shift!['terminal'] as Map
                    : null;
                final termName =
                    (terminal?['name'] ?? 'Active Terminal').toString();
                final opening = shift?['openingCash'] ?? 0;
                return Container(
                  margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.08)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: shift != null ? K.green : K.orange,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: (shift != null ? K.green : K.orange)
                                      .withOpacity(0.3),
                                  spreadRadius: 3,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            shift != null ? 'Shift open' : 'No active shift',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        termName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Drawer: PKR $opening',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            // User
            Builder(
              builder: (context) {
                final user = AuthController.instance.currentUser;
                final fullName = [user?['firstName'], user?['lastName']]
                    .where((e) => e != null && e.toString().trim().isNotEmpty)
                    .join(' ')
                    .trim();
                final name = fullName.isNotEmpty
                    ? fullName
                    : (user?['name'] ?? user?['email'] ?? 'Cashier').toString();
                final role = (user?['role'] ?? 'Cashier').toString();
                final initials = name
                    .split(' ')
                    .where((p) => p.isNotEmpty)
                    .take(2)
                    .map((p) => p[0].toUpperCase())
                    .join();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(18, 4, 12, 16),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: K.accent,
                        child: Text(
                          initials.isEmpty ? 'U' : initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              role,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await AuthController.instance.logout();
                          if (!context.mounted) return;
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const SignInPage(),
                            ),
                            (_) => false,
                          );
                        },
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: Colors.white60,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SideTile extends StatelessWidget {
  final NavItem item;
  final bool active;
  final VoidCallback onTap;
  const _SideTile({
    required this.item,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              gradient: active
                  ? const LinearGradient(colors: [K.accent, Color(0xFF3B82F6)])
                  : null,
              borderRadius: BorderRadius.circular(14),
              boxShadow: active
                  ? [
                      BoxShadow(
                        color: K.accent.withOpacity(0.4),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 21,
                  color: active ? Colors.white : Colors.white60,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : Colors.white70,
                    ),
                  ),
                ),
                if (item.badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: active ? Colors.white : K.gold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${item.badge}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: active ? K.accent : K.navy,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ======================= Bottom bar =======================
class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onMore;
  const _BottomBar({
    required this.index,
    required this.onSelect,
    required this.onMore,
  });

  @override
  Widget build(BuildContext context) {
    // Bottom items -> nav index: Home 0, Returns 3, Sell 1, Products 8, More = drawer
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: K.navy.withOpacity(0.10),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _bItem(Icons.dashboard_rounded, 'Home', 0),
              _bItem(Icons.assignment_return_rounded, 'Returns', 3),
              // Center Sell button
              Expanded(
                child: Center(
                  child: Transform.translate(
                    offset: const Offset(0, -16),
                    child: GestureDetector(
                      onTap: () => onSelect(1),
                      child: Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [K.accent, Color(0xFF1D4ED8)],
                          ),
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: K.accent.withOpacity(0.45),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.point_of_sale_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              _bItem(Icons.inventory_2_rounded, 'Products', 8),
              _bItem(Icons.grid_view_rounded, 'More', -1),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bItem(IconData icon, String label, int navIndex) {
    final active = navIndex == index;
    return Expanded(
      child: InkWell(
        onTap: navIndex == -1 ? onMore : () => onSelect(navIndex),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: active ? K.accentSoft : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(icon, size: 22, color: active ? K.accent : K.muted),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? K.accent : K.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= Module mobile header =======================
class _ModuleMobileHeader extends StatelessWidget {
  final String title;
  final VoidCallback onMenu;
  const _ModuleMobileHeader({required this.title, required this.onMenu});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
      child: Row(
        children: [
          IconButton(
            onPressed: onMenu,
            icon: const Icon(Icons.menu_rounded, color: K.navy),
          ),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: K.ink,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: K.green.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'SHIFT OPEN',
              style: TextStyle(
                color: K.green,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= Top bar =======================
class _TopBar extends StatelessWidget {
  final bool wide;
  final VoidCallback onMenu;
  const _TopBar({required this.wide, required this.onMenu});

  static const _days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  String get _date {
    final d = DateTime.now();
    return '${_days[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 12, 12, wide ? 28 : 12, 12),
      color: K.bg,
      child: Row(
        children: [
          if (!wide) _roundBtn(Icons.menu_rounded, onMenu),
          if (!wide) const SizedBox(width: 10),
          Expanded(
            flex: wide ? 0 : 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$_greeting, Arshad 👋',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: wide ? 22 : 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: K.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _date,
                  style: const TextStyle(fontSize: 12.5, color: K.muted),
                ),
              ],
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 28),
            Expanded(
              child: Container(
                height: 46,
                constraints: const BoxConstraints(maxWidth: 460),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: K.line),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.search_rounded, color: K.muted, size: 21),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Search products, invoices, customers…',
                        style: TextStyle(color: K.muted, fontSize: 13.5),
                      ),
                    ),
                    Text(
                      'Ctrl K',
                      style: TextStyle(
                        color: K.muted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const Spacer(),
          ],
          if (!wide) _roundBtn(Icons.search_rounded, () {}),
          if (!wide) const SizedBox(width: 8),
          Stack(
            clipBehavior: Clip.none,
            children: [
              _roundBtn(Icons.notifications_none_rounded, () {}),
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: K.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
          if (wide) ...[
            const SizedBox(width: 12),
            const CircleAvatar(
              radius: 22,
              backgroundColor: K.navy,
              child: Text(
                'AN',
                style: TextStyle(
                  color: K.gold,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: K.line)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: K.ink, size: 22),
        ),
      ),
    );
  }
}

// ======================= Home content =======================
class _HomeContent extends StatefulWidget {
  final VoidCallback onSell;
  final VoidCallback onReturns;
  final VoidCallback onHeld;
  final VoidCallback onCustomers;
  final VoidCallback onReports;
  final VoidCallback onAccounts;
  const _HomeContent({
    required this.onSell,
    required this.onReturns,
    required this.onHeld,
    required this.onCustomers,
    required this.onReports,
    required this.onAccounts,
  });

  @override
  State<_HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<_HomeContent> {
  bool _weekly = true;

  static const _weekVals = [42.0, 58.0, 51.0, 76.0, 64.0, 91.0, 84.0];
  static const _weekLbl = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _monthVals = [210.0, 268.0, 244.0, 312.0];
  static const _monthLbl = ['Week 1', 'Week 2', 'Week 3', 'Week 4'];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cw = c.maxWidth;
        final wide = cw >= 900;
        final pad = cw >= 600 ? 28.0 : 14.0;

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 4, pad, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1300),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _revenueBanner(cw),
                  const SizedBox(height: 18),
                  _statsGrid(cw - pad * 2, wide),
                  const SizedBox(height: 18),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _chartCard()),
                        const SizedBox(width: 18),
                        Expanded(flex: 2, child: _quickActions(3)),
                      ],
                    )
                  else ...[
                    _quickActions(cw >= 600 ? 6 : 3),
                    const SizedBox(height: 18),
                    _chartCard(),
                  ],
                  const SizedBox(height: 18),
                  if (wide)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: _recentTxns()),
                        const SizedBox(width: 18),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              _topProducts(),
                              const SizedBox(height: 18),
                              _lowStock(),
                            ],
                          ),
                        ),
                      ],
                    )
                  else ...[
                    _recentTxns(),
                    const SizedBox(height: 18),
                    _topProducts(),
                    const SizedBox(height: 18),
                    _lowStock(),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ---------- Revenue banner ----------
  Widget _revenueBanner(double cw) {
    final compact = cw < 600;
    return Container(
      padding: EdgeInsets.all(compact ? 20 : 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [K.navy, Color(0xFF1E40AF), K.accent],
        ),
        boxShadow: [
          BoxShadow(
            color: K.navy.withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circles
          Positioned(
            right: -30,
            top: -40,
            child: _circle(150, Colors.white.withOpacity(0.06)),
          ),
          Positioned(
            right: 50,
            bottom: -60,
            child: _circle(120, K.gold.withOpacity(0.12)),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "TODAY'S REVENUE",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 6, right: 8),
                    child: Text(
                      'PKR',
                      style: TextStyle(
                        color: K.gold,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '438,250',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: compact ? 38 : 50,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          height: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: K.green.withOpacity(0.22),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.trending_up_rounded,
                          color: Color(0xFF6EE7B7),
                          size: 16,
                        ),
                        SizedBox(width: 5),
                        Text(
                          '+12.4%',
                          style: TextStyle(
                            color: Color(0xFF6EE7B7),
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'vs yesterday',
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: widget.onSell,
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: const Text('New Sale'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: K.gold,
                      foregroundColor: K.navy,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 16,
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onHeld,
                    icon: const Icon(
                      Icons.pause_circle_outline_rounded,
                      size: 20,
                    ),
                    label: const Text('Held Orders (2)'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(color: Colors.white.withOpacity(0.4)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      textStyle: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circle(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );

  // ---------- Stats ----------
  Widget _statsGrid(double width, bool wide) {
    final cols = wide ? 4 : 2;
    const gap = 14.0;
    final itemW = (width - gap * (cols - 1)) / cols;

    const stats = [
      _Stat(
        'Orders',
        '128',
        '+8.2%',
        true,
        Icons.shopping_bag_rounded,
        K.accent,
      ),
      _Stat(
        'Customers',
        '86',
        '+4.1%',
        true,
        Icons.people_alt_rounded,
        K.purple,
      ),
      _Stat(
        'Avg. Order',
        'PKR 3,420',
        '-1.3%',
        false,
        Icons.payments_rounded,
        K.orange,
      ),
      _Stat(
        'Items Sold',
        '412',
        '+15.6%',
        true,
        Icons.inventory_rounded,
        K.green,
      ),
    ];

    return Wrap(
      spacing: gap,
      runSpacing: gap,
      children: [
        for (final s in stats) SizedBox(width: itemW, child: _statCard(s)),
      ],
    );
  }

  Widget _statCard(_Stat s) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: s.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(s.icon, color: s.color, size: 22),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: (s.up ? K.green : K.red).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  s.delta,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: s.up ? K.green : K.red,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              s.value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: K.ink,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(s.label, style: const TextStyle(fontSize: 13, color: K.muted)),
        ],
      ),
    );
  }

  // ---------- Chart ----------
  Widget _chartCard() {
    final vals = _weekly ? _weekVals : _monthVals;
    final lbls = _weekly ? _weekLbl : _monthLbl;
    final hi = vals.indexOf(vals.reduce(math.max));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sales Overview',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: K.ink,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Revenue in PKR thousands',
                      style: TextStyle(fontSize: 12.5, color: K.muted),
                    ),
                  ],
                ),
              ),
              _toggle('Week', _weekly, () => setState(() => _weekly = true)),
              const SizedBox(width: 6),
              _toggle('Month', !_weekly, () => setState(() => _weekly = false)),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 220,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_weekly),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, t, __) => CustomPaint(
                size: Size.infinite,
                painter: _BarPainter(
                  values: vals,
                  labels: lbls,
                  highlight: hi,
                  progress: t,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggle(String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? K.navy : K.bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : K.muted,
          ),
        ),
      ),
    );
  }

  // ---------- Quick actions ----------
  Widget _quickActions(int cols) {
    final actions = [
      _Action('New Sale', Icons.point_of_sale_rounded, K.accent, widget.onSell),
      _Action(
        'Returns',
        Icons.assignment_return_rounded,
        K.red,
        widget.onReturns,
      ),
      _Action(
        'Hold Orders',
        Icons.pause_circle_rounded,
        K.orange,
        widget.onHeld,
      ),
      _Action(
        'Customers',
        Icons.person_add_alt_1_rounded,
        K.purple,
        widget.onCustomers,
      ),
      _Action(
        'Accounts',
        Icons.account_balance_wallet_rounded,
        K.green,
        widget.onAccounts,
      ),
      _Action(
        'Reports',
        Icons.insights_rounded,
        const Color(0xFF0EA5E9),
        widget.onReports,
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quick Actions',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: K.ink,
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(
            builder: (context, c) {
              const gap = 12.0;
              final w = (c.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final a in actions)
                    SizedBox(
                      width: w,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: a.onTap ?? () {},
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          decoration: BoxDecoration(
                            color: a.color.withOpacity(0.08),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: a.color,
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: [
                                    BoxShadow(
                                      color: a.color.withOpacity(0.35),
                                      blurRadius: 10,
                                      offset: const Offset(0, 5),
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  a.icon,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                a.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: K.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  // ---------- Recent transactions ----------
  Widget _recentTxns() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Recent Transactions',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: K.ink,
                  ),
                ),
              ),
              TextButton(
                onPressed: () {},
                child: const Text(
                  'View all',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: K.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (int i = 0; i < _txns.length; i++) ...[
            _txnRow(_txns[i]),
            if (i != _txns.length - 1) const Divider(height: 1, color: K.line),
          ],
        ],
      ),
    );
  }

  Widget _txnRow(Txn t) {
    final statusColor = t.status == 'Paid'
        ? K.green
        : (t.status == 'Hold' ? K.orange : K.red);
    final methodIcon = t.method == 'Cash'
        ? Icons.payments_outlined
        : (t.method == 'Card'
              ? Icons.credit_card_rounded
              : Icons.phone_android_rounded);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: K.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(methodIcon, color: K.accent, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.customer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: K.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.invoice} · ${t.method} · ${t.time}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: K.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'PKR ${_fmt(t.amount)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: K.ink,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  t.status,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ---------- Top products ----------
  Widget _topProducts() {
    const items = [
      ('Basmati Rice 5kg', 84, 1.0),
      ('Cooking Oil 3L', 67, 0.8),
      ('Chai Patti 950g', 52, 0.62),
      ('Sugar 1kg', 41, 0.49),
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top Products',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: K.ink,
            ),
          ),
          const SizedBox(height: 14),
          for (int i = 0; i < items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: i == 0 ? K.gold : K.bg,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: i == 0 ? K.navy : K.muted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                items[i].$1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: K.ink,
                                ),
                              ),
                            ),
                            Text(
                              '${items[i].$2} sold',
                              style: const TextStyle(
                                fontSize: 12,
                                color: K.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: items[i].$3,
                            minHeight: 6,
                            backgroundColor: K.bg,
                            valueColor: AlwaysStoppedAnimation(
                              i == 0 ? K.accent : const Color(0xFF93B4FF),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---------- Low stock ----------
  Widget _lowStock() {
    const items = [
      ('Milk Pack 1L', 'Only 6 left'),
      ('Detergent 2kg', 'Only 4 left'),
      ('Tea Biscuits', 'Out of stock'),
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFCE3B0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: K.orange, size: 22),
              SizedBox(width: 8),
              Text(
                'Low Stock Alert',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: K.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      it.$1,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: K.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: it.$2 == 'Out of stock'
                          ? K.red.withOpacity(0.12)
                          : K.orange.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      it.$2,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: it.$2 == 'Out of stock' ? K.red : K.orange,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ---------- helpers ----------
  BoxDecoration _cardDeco() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: K.line),
    boxShadow: [
      BoxShadow(
        color: K.navy.withOpacity(0.04),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  );

  String _fmt(double v) {
    final s = v.toStringAsFixed(0);
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

class _Stat {
  final String label, value, delta;
  final bool up;
  final IconData icon;
  final Color color;
  const _Stat(
    this.label,
    this.value,
    this.delta,
    this.up,
    this.icon,
    this.color,
  );
}

class _Action {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _Action(this.label, this.icon, this.color, [this.onTap]);
}

// ======================= Bar chart painter =======================
class _BarPainter extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final int highlight;
  final double progress;

  _BarPainter({
    required this.values,
    required this.labels,
    required this.highlight,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const bottomPad = 26.0;
    const topPad = 30.0;
    final chartH = size.height - bottomPad - topPad;
    final maxV = values.reduce(math.max) * 1.12;
    final slot = size.width / values.length;
    final barW = math.min(slot * 0.5, 44.0);

    // Grid lines
    final gridPaint = Paint()
      ..color = K.line
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = topPad + chartH * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    for (int i = 0; i < values.length; i++) {
      final cx = slot * i + slot / 2;
      final h = values[i] / maxV * chartH * progress;
      final rect = Rect.fromLTWH(cx - barW / 2, topPad + chartH - h, barW, h);
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(10),
        topRight: const Radius.circular(10),
        bottomLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      );

      final isHi = i == highlight;
      final paint = Paint();
      if (isHi) {
        paint.shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [K.accent, Color(0xFF1E40AF)],
        ).createShader(rect);
      } else {
        paint.shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFC7D7FB), Color(0xFFE6EDFD)],
        ).createShader(rect);
      }
      canvas.drawRRect(rrect, paint);

      // Label
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isHi ? FontWeight.w800 : FontWeight.w500,
            color: isHi ? K.ink : K.muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, size.height - tp.height));

      // Value bubble on highlighted bar
      if (isHi && progress > 0.85) {
        final vt = TextPainter(
          text: TextSpan(
            text: '${values[i].toInt()}k',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final bw = vt.width + 16;
        final bh = vt.height + 8;
        final bx = cx - bw / 2;
        final by = rect.top - bh - 6;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(bx, by, bw, bh),
            const Radius.circular(8),
          ),
          Paint()..color = K.navy,
        );
        vt.paint(canvas, Offset(bx + 8, by + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.progress != progress ||
      old.values != values ||
      old.highlight != highlight;
}

// ======================= Placeholder for other pages =======================
class _ComingSoon extends StatelessWidget {
  final NavItem item;
  const _ComingSoon({required this.item});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: K.accentSoft,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(item.icon, size: 38, color: K.accent),
          ),
          const SizedBox(height: 18),
          Text(
            item.label,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: K.ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'This page is coming soon',
            style: TextStyle(color: K.muted),
          ),
        ],
      ),
    );
  }
}
