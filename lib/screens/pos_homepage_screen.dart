import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:bisonstechs_pos_mobile/core/utils/business_day.dart';
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:bisonstechs_pos_mobile/screens/accounts_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/categories_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/customers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/deals_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/price_list_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/products_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/reports_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/returns_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sales_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sell_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/stock_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/suppliers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/expiry_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/notifications_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/pos_admin_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/profile_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/restaurant_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/settings_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/sign_out_flow.dart';
import 'package:bisonstechs_pos_mobile/screens/shift_actions.dart';
import 'package:bisonstechs_pos_mobile/services/master_sync_service.dart';
import 'package:bisonstechs_pos_mobile/services/mj_menu_seed.dart';
import 'package:bisonstechs_pos_mobile/services/pos_data_service.dart';
import 'package:bisonstechs_pos_mobile/services/stock_alert_service.dart';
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

class NavItem {
  final IconData icon;
  final String label;
  final int? badge;
  const NavItem(this.icon, this.label, [this.badge]);
}

const _navItems = [
  NavItem(Icons.dashboard_rounded, 'Dashboard'),
  NavItem(Icons.point_of_sale_rounded, 'New Sale'),
  NavItem(Icons.receipt_long_rounded, 'Sales'),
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
  NavItem(Icons.local_offer_rounded, 'Deals'),
  NavItem(Icons.sell_rounded, 'Prices'),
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

const _txns = <Txn>[];

class PosHomePage extends StatefulWidget {
  final int initialIndex;
  final bool openSellOnStart;
  const PosHomePage({
    super.key,
    this.initialIndex = 0,
    this.openSellOnStart = false,
  });

  static Widget resolveEntryScreen() {
    final auth = AuthController.instance;
    if (auth.isRestaurantPos && auth.isKitchenUser()) {
      return const RestaurantModuleScreen(initialSection: 'kds');
    }
    // Land on dashboard; New Sale opens as its own full page (category sidebar only).
    return const PosHomePage(initialIndex: 0, openSellOnStart: true);
  }

  @override
  State<PosHomePage> createState() => _PosHomePageState();
}

class _PosHomePageState extends State<PosHomePage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late int _index;

  @override
  void initState() {
    super.initState();
    final start = widget.initialIndex.clamp(0, _navItems.length - 1);
    // Index 1 is New Sale — never embed it; open as a pushed page instead.
    _index = start == 1 ? 0 : start;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // Clears accidental MJ auto-seed on new companies (no re-seed).
      await MjMenuSeed.ensureSeeded();
      if (!mounted) return;
      if ((widget.openSellOnStart || start == 1) &&
          AuthController.instance.canViewNavIndex(1)) {
        _openNewSale();
      }
    });
  }

  void _openNewSale() {
    if (!_canOpenNav(1)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t('You do not have permission for New Sale')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SellScreen(embedded: false)),
    );
  }

  void _openPosAdmin() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PosAdminScreen()));
  }

  void _openAccounts() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AccountsModuleScreen()));
  }

  void _openRestaurant() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const RestaurantModuleScreen()));
  }

  bool _canOpenNav(int i) => AuthController.instance.canViewNavIndex(i);

  void _select(int i, {bool closeDrawer = false}) {
    if (closeDrawer) Navigator.of(context).pop();
    if (!_canOpenNav(i)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t('You do not have permission for this page')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (i == 1) {
      _openNewSale();
      return;
    }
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
    return ListenableBuilder(
      listenable: LocaleController.instance,
      builder: (context, _) => _buildShell(context),
    );
  }

  Widget _buildShell(BuildContext context) {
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
                  if (_index != 3)
                    _TopBar(
                      wide: wide,
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                  if (_index == 3 && !wide)
                    _ModuleMobileHeader(
                      title: 'Returns',
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                  Expanded(
                    child: switch (_index) {
                      0 => _HomeContent(
                        onSell: _openNewSale,
                        onOrders: () => _select(2),
                        onReturns: () => _select(3),
                        onHeld: () => _select(4),
                        onCustomers: () => _select(5),
                        onReports: () => _select(11),
                        onAccounts: _openAccounts,
                      ),
                      // New Sale is a pushed full page — never embedded here.
                      1 => _HomeContent(
                        onSell: _openNewSale,
                        onOrders: () => _select(2),
                        onReturns: () => _select(3),
                        onHeld: () => _select(4),
                        onCustomers: () => _select(5),
                        onReports: () => _select(11),
                        onAccounts: _openAccounts,
                      ),
                      2 => const SalesScreen(embedded: true),
                      3 => const ReturnsScreen(embedded: true),
                      4 => HeldScreen(
                        embedded: true,
                        onRecall: _openNewSale,
                      ),
                      5 => const CustomersScreen(embedded: true),
                      6 => const SuppliersScreen(embedded: true),
                      7 => const CategoriesScreen(embedded: true),
                      8 => const ProductsScreen(embedded: true),
                      9 => const StockScreen(embedded: true),
                      10 => const ExpiryScreen(embedded: true),
                      11 => const ReportsScreen(embedded: true),
                      14 => const SettingsScreen(embedded: true),
                      16 => const DealsScreen(embedded: true),
                      17 => const PriceListScreen(embedded: true),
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

class _Sidebar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  const _Sidebar({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFEAEAEE))),
      ),
      child: SafeArea(
        child: Column(
          children: [
            // Brand
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF111111),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  RichText(
                    text: const TextSpan(
                      text: 'Bisonstechs ',
                      style: TextStyle(
                        fontSize: 16.5,
                        color: Color(0xFF111111),
                        fontWeight: FontWeight.w500,
                      ),
                      children: [
                        TextSpan(
                          text: 'POS',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF111111),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  context.t('MAIN MENU'),
                  style: const TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF8E8E93),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Builder(
                builder: (context) {
                  final auth = AuthController.instance;
                  final isRestaurant = auth.isRestaurantPos;
                  final visibleIndices = <int>[
                    for (int i = 0; i < _navItems.length; i++)
                      if ((i != 15 || isRestaurant) && auth.canViewNavIndex(i))
                        i,
                  ];
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: visibleIndices.length,
                    itemBuilder: (_, pos) {
                      final i = visibleIndices[pos];
                      var item = _navItems[i];
                      if (isRestaurant) {
                        if (i == 1) {
                          item = const NavItem(
                            Icons.restaurant_menu_rounded,
                            'New Order',
                          );
                        } else if (i == 8) {
                          item = const NavItem(
                            Icons.inventory_2_rounded,
                            'Items',
                          );
                        }
                      }
                      // Keep label "Sales" for index 2 in all modes.
                      if (i == 2) {
                        item = const NavItem(
                          Icons.receipt_long_rounded,
                          'Sales',
                        );
                      }
                      return _SideTile(
                        item: item,
                        active: i == index,
                        onTap: () => onSelect(i),
                      );
                    },
                  );
                },
              ),
            ),
            // Shift card + close / suspend
            const _ShiftStatusCard(),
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
                  padding: const EdgeInsets.fromLTRB(16, 4, 10, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ProfileScreen(),
                              ),
                            );
                          },
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 19,
                                backgroundColor: const Color(0xFF111111),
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
                                        color: Color(0xFF111111),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    Text(
                                      role,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xFF8E8E93),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => confirmAndSignOut(context),
                        icon: const Icon(
                          Icons.logout_rounded,
                          color: Color(0xFF8E8E93),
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: active ? const Color(0xFF111111) : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(
                  item.icon,
                  size: 20,
                  color: active ? Colors.white : const Color(0xFF8E8E93),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    context.t(item.label),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      color: active ? Colors.white : const Color(0xFF111111),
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
                      color: active ? Colors.white : const Color(0xFFFDF196),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${item.badge}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111111),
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
    final auth = AuthController.instance;
    // Bottom items -> nav index: Home 0, Sales 2, Sell 1, Products 8, More = drawer
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEAEAEE))),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 66,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (auth.canViewNavIndex(0))
                _bItem(context, Icons.dashboard_rounded, 'Home', 0),
              if (auth.canViewNavIndex(2))
                _bItem(context, Icons.receipt_long_rounded, 'Sales', 2),
              // Center Sell button
              if (auth.canViewNavIndex(1))
                Expanded(
                  child: Center(
                    child: Transform.translate(
                      offset: const Offset(0, -14),
                      child: GestureDetector(
                        onTap: () => onSelect(1),
                        child: Container(
                          width: 58,
                          height: 58,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF111111),
                            border: Border.all(color: Colors.white, width: 4),
                          ),
                          child: const Icon(
                            Icons.point_of_sale_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (auth.canViewNavIndex(8))
                _bItem(context, Icons.inventory_2_rounded, 'Products', 8),
              _bItem(context, Icons.grid_view_rounded, 'More', -1),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bItem(
    BuildContext context,
    IconData icon,
    String label,
    int navIndex,
  ) {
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
                color: active ? const Color(0xFF111111) : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                size: 20,
                color: active ? Colors.white : const Color(0xFF8E8E93),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              context.t(label),
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active
                    ? const Color(0xFF111111)
                    : const Color(0xFF8E8E93),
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
            icon: const Icon(Icons.menu_rounded, color: Color(0xFF111111)),
          ),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF111111),
              ),
            ),
          ),
          Material(
            color: const Color(0xFFC9F2A8),
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => ShiftActions.promptCloseShift(context),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Text(
                  'SHIFT OPEN · CLOSE',
                  style: TextStyle(
                    color: Color(0xFF111111),
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ShiftStatusCard extends StatefulWidget {
  const _ShiftStatusCard();

  @override
  State<_ShiftStatusCard> createState() => _ShiftStatusCardState();
}

class _ShiftStatusCardState extends State<_ShiftStatusCard> {
  Map<String, dynamic>? _shift;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final shift = await LocalDb.instance.getActiveShift();
    if (!mounted) return;
    setState(() {
      if (shift != null && (shift['status'] ?? 'Open').toString() == 'Open') {
        _shift = shift;
      } else {
        _shift = null;
      }
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(height: 12);
    }
    final shift = _shift;
    final terminal = shift?['terminal'] is Map
        ? shift!['terminal'] as Map
        : null;
    final termName =
        (terminal?['name'] ?? (shift != null ? 'Active Terminal' : '—'))
            .toString();
    final opening = shift?['openingCash'] ?? 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEAEAEE)),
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
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  shift != null ? 'Shift open' : 'No active shift',
                  style: const TextStyle(
                    color: Color(0xFF111111),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            termName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF8E8E93),
              fontSize: 12,
            ),
          ),
          if (shift != null) ...[
            const SizedBox(height: 3),
            Text(
              'Drawer: PKR $opening',
              style: const TextStyle(
                color: Color(0xFF8E8E93),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            await ShiftActions.promptSuspendShift(context);
                            if (mounted) {
                              setState(() => _busy = false);
                              await _reload();
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF111111),
                      side: const BorderSide(color: Color(0xFFEAEAEE)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(context.t('Suspend')),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            setState(() => _busy = true);
                            await ShiftActions.promptCloseShift(context);
                            if (mounted) {
                              setState(() => _busy = false);
                              await _reload();
                            }
                          },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF111111),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(context.t('Close shift')),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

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

  String _date(BuildContext context) {
    final d = DateTime.now();
    return '${context.t(_days[d.weekday - 1])}, ${d.day} ${context.t(_months[d.month - 1])} ${d.year}';
  }

  String _greeting(BuildContext context) {
    final h = DateTime.now().hour;
    if (h < 12) return context.t('Good morning');
    if (h < 17) return context.t('Good afternoon');
    return context.t('Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final cashierFallback = context.t('Cashier');
    return Container(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 16, 12, wide ? 28 : 16, 10),
      color: const Color(0xFFF7F7F8),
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
                  '${_greeting(context)}, ${(() {
                    final u = AuthController.instance.currentUser;
                    final first = (u?['firstName'] ?? '').toString().trim();
                    if (first.isNotEmpty) return first;
                    final name = (u?['name'] ?? u?['email'] ?? cashierFallback)
                        .toString()
                        .trim();
                    return name.split(' ').first;
                  })()} 👋',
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
                  _date(context),
                  style: const TextStyle(fontSize: 12.5, color: K.muted),
                ),
              ],
            ),
          ),
          if (wide) const Spacer(),
          const LanguagePicker(compact: true),
          const SizedBox(width: 10),
          FutureBuilder<List<StockAlertItem>>(
            future: StockAlertService.instance.getActiveAlerts(),
            builder: (context, snap) {
              final hasAlerts = (snap.data ?? const []).isNotEmpty;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  _roundBtn(Icons.notifications_none_rounded, () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsScreen(),
                      ),
                    );
                  }),
                  if (hasAlerts)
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
              );
            },
          ),
          const SizedBox(width: 10),
          Builder(
            builder: (context) {
              final u = AuthController.instance.currentUser;
              final full = [u?['firstName'], u?['lastName']]
                  .where((e) => e != null && e.toString().trim().isNotEmpty)
                  .join(' ')
                  .trim();
              final name = full.isNotEmpty
                  ? full
                  : (u?['name'] ?? u?['email'] ?? 'U').toString();
              final initials = name
                  .split(' ')
                  .where((p) => p.isNotEmpty)
                  .take(2)
                  .map((p) => p[0].toUpperCase())
                  .join();
              return GestureDetector(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ProfileScreen()),
                  );
                },
                child: CircleAvatar(
                  radius: 21,
                  backgroundColor: const Color(0xFF111111),
                  child: Text(
                    initials.isEmpty ? 'U' : initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _roundBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(side: BorderSide(color: Color(0xFFEAEAEE))),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Icon(icon, color: const Color(0xFF111111), size: 21),
        ),
      ),
    );
  }
}

class _HomeContent extends StatefulWidget {
  final VoidCallback onSell;
  final VoidCallback onOrders;
  final VoidCallback onReturns;
  final VoidCallback onHeld;
  final VoidCallback onCustomers;
  final VoidCallback onReports;
  final VoidCallback onAccounts;
  const _HomeContent({
    required this.onSell,
    required this.onOrders,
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
  bool _pushing = false;
  bool _getting = false;

  double _todayRevenue = 0;
  String _revDeltaLabel = '0.0%';
  bool _revUp = true;
  int _heldCount = 0;
  int _ordersCount = 0;
  int _customersCount = 0;
  double _avgOrder = 0;
  int _itemsSold = 0;
  int _productsCount = 0;
  int _totalProductQty = 0;

  List<double> _weekVals = [0, 0, 0, 0, 0, 0, 0];
  static const _weekLbl = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  List<double> _monthVals = [0, 0, 0, 0];
  static const _monthLbl = ['Week 1', 'Week 2', 'Week 3', 'Week 4'];

  List<Txn> _recentSales = [];
  List<(String, int, double)> _topProdList = [];
  List<(String, String)> _lowStockList = [];

  @override
  void initState() {
    super.initState();
    MasterSyncService.instance.addListener(_onSyncChanged);
    _loadDashboard();
  }

  @override
  void dispose() {
    MasterSyncService.instance.removeListener(_onSyncChanged);
    super.dispose();
  }

  void _onSyncChanged() {
    if (!mounted) return;
    if (MasterSyncService.instance.isSyncing) return;
    _loadDashboard();
  }

  void _toast(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? _dInk : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<bool> _confirmCloudSync({
    required String title,
    required String body,
    required String confirmLabel,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _dInk),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _pushToCloud() async {
    if (_pushing || _getting) return;
    final confirmed = await _confirmCloudSync(
      title: 'Push to Cloud?',
      body:
          'Upload pending sales, returns, accounts, shifts and parties to the ERP cloud.\n\n'
          'Inventory and categories stay on this device.',
      confirmLabel: 'Push',
    );
    if (!confirmed || !mounted) return;
    setState(() => _pushing = true);
    try {
      final online = await PosDataService.instance.checkOnline();
      if (!online) {
        _toast('Offline — queued items will sync when online', isError: true);
        return;
      }
      await PosDataService.instance.syncAllPending();
      final pending = await PosDataService.instance.getPendingSyncCount();
      final detail = PosDataService.instance.lastPushDetail.trim();
      if (!mounted) return;
      _toast(
        pending == 0
            ? 'Pushed to cloud — nothing pending'
            : 'Pushed to cloud — $pending still pending${detail.isEmpty ? '' : ': $detail'}',
        isError: pending != 0,
      );
      await _loadDashboard();
    } catch (err) {
      _toast('Push failed: $err', isError: true);
    } finally {
      if (mounted) setState(() => _pushing = false);
    }
  }

  Future<void> _getFromCloud() async {
    if (_pushing || _getting) return;
    final confirmed = await _confirmCloudSync(
      title: 'Get from Cloud?',
      body:
          'Download sales, returns, accounts, customers, suppliers, categories and products with stock and units from the ERP cloud.',
      confirmLabel: 'Get',
    );
    if (!confirmed || !mounted) return;
    setState(() => _getting = true);
    try {
      final result = await PosDataService.instance.pullAllFromCloud();
      if (!mounted) return;
      final ok = result['ok'] == true;
      final msg = (result['message'] ?? '').toString();
      final sales = result['sales'] ?? 0;
      final customers = result['customers'] ?? 0;
      final returns = result['returns'] ?? 0;
      final accounts = result['accounts'] ?? 0;
      final categories = result['categories'] ?? 0;
      final products = result['products'] ?? 0;
      _toast(
        ok
            ? 'Updated from cloud — $products products, $categories categories, $sales sales, $returns returns, $accounts accounts, $customers customers'
            : (msg.isNotEmpty ? msg : 'Get from cloud incomplete'),
        isError: !ok,
      );
      await _loadDashboard();
    } catch (err) {
      _toast('Get failed: $err', isError: true);
    } finally {
      if (mounted) setState(() => _getting = false);
    }
  }

  Future<void> _loadDashboard() async {
    final sales = await PosDataService.instance.loadSales();
    final held = await PosDataService.instance.loadHeldSales();
    final customers = await PosDataService.instance.loadCustomers();
    final stats = await PosDataService.instance.getProductStats();
    final outProds = await PosDataService.instance.loadProducts(
      stockFilter: 'out',
      limit: 3,
    );
    final lowProds = await PosDataService.instance.loadProducts(
      stockFilter: 'low',
      limit: 5,
    );

    if (!mounted) return;

    final now = DateTime.now();
    // Business day: 10:00 → 10:00 (not calendar midnight).
    final todayStart = BusinessDay.periodStart(now);
    final yesterdayStart = BusinessDay.previousPeriodStart(now);
    final weekStart = todayStart.subtract(Duration(days: todayStart.weekday - 1));

    double todayRev = 0;
    double yesterdayRev = 0;
    double allRev = 0;
    int itemsCount = 0;
    final weekBuckets = List<double>.filled(7, 0);
    final monthBuckets = List<double>.filled(4, 0);
    final prodQty = <String, int>{};
    final recent = <Txn>[];

    for (final s in sales) {
      final total = double.tryParse(
            '${s['grandTotal'] ?? s['totalAmount'] ?? s['total'] ?? 0}',
          ) ??
          0;
      final dt =
          DateTime.tryParse(
            (s['createdAt'] ?? s['orderDate'] ?? s['date'] ?? '').toString(),
          ) ??
          now;
      allRev += total;

      if (!dt.isBefore(todayStart)) {
        todayRev += total;
      } else if (!dt.isBefore(yesterdayStart)) {
        yesterdayRev += total;
      }

      if (!dt.isBefore(weekStart)) {
        final wd = (dt.weekday - 1).clamp(0, 6);
        weekBuckets[wd] += total / 1000.0;
      }
      if (dt.year == now.year && dt.month == now.month) {
        final wk = ((dt.day - 1) ~/ 7).clamp(0, 3);
        monthBuckets[wk] += total / 1000.0;
      }

      final rawItems = s['items'] is List ? s['items'] as List : const [];
      for (final item in rawItems.whereType<Map>()) {
        final q =
            (double.tryParse('${item['quantity'] ?? item['qty'] ?? 1}') ?? 1)
                .round();
        itemsCount += q;
        final name = (item['name'] ?? item['productName'] ?? 'Item').toString();
        prodQty[name] = (prodQty[name] ?? 0) + q;
      }

      if (recent.length < 5) {
        final hh = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
        final mm = dt.minute.toString().padLeft(2, '0');
        final ap = dt.hour < 12 ? 'AM' : 'PM';
        recent.add(
          Txn(
            (s['invoiceNumber'] ?? s['orderNumber'] ?? s['id'] ?? '#POS')
                .toString(),
            (s['customerName'] ?? 'Walk-in Customer').toString(),
            (s['paymentMethod'] ?? 'Cash').toString(),
            '$hh:$mm $ap',
            total,
            (s['paymentStatus'] ?? 'Paid').toString(),
          ),
        );
      }
    }

    final sortedProds = prodQty.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final maxSold = sortedProds.isNotEmpty ? sortedProds.first.value : 1;
    final topProds = sortedProds
        .take(4)
        .map((e) => (e.key, e.value, maxSold > 0 ? e.value / maxSold : 0.0))
        .toList();

    final lowStock = <(String, String)>[];
    for (final p in [...outProds, ...lowProds]) {
      if (p['trackStock'] == false || p['trackInventory'] == false) continue;
      final qty =
          double.tryParse(
            '${p['availableStock'] ?? p['currentStock'] ?? p['stockQuantity'] ?? p['quantity'] ?? 0}',
          ) ??
          0;
      final label = qty <= 0
          ? 'Out of stock'
          : 'Only ${qty.toStringAsFixed(0)} left';
      lowStock.add(((p['name'] ?? 'Product').toString(), label));
      if (lowStock.length >= 5) break;
    }

    double deltaPct = 0;
    if (yesterdayRev > 0) {
      deltaPct = ((todayRev - yesterdayRev) / yesterdayRev) * 100;
    } else if (todayRev > 0) {
      deltaPct = 100;
    }

    setState(() {
      _todayRevenue = todayRev;
      _revUp = deltaPct >= 0;
      _revDeltaLabel =
          '${deltaPct >= 0 ? '+' : ''}${deltaPct.toStringAsFixed(1)}%';
      _heldCount = held.length;
      _ordersCount = sales.length;
      _customersCount = customers.length;
      _avgOrder = sales.isNotEmpty ? allRev / sales.length : 0;
      _itemsSold = itemsCount;
      _productsCount = stats['all'] ?? 0;
      _totalProductQty = stats['total_qty'] ?? 0;
      _weekVals = weekBuckets;
      _monthVals = monthBuckets;
      _recentSales = recent;
      _topProdList = topProds;
      _lowStockList = lowStock;
    });
  }

  static const _dBg = Color(0xFFF7F7F8);
  static const _dInk = Color(0xFF111111);
  static const _dMuted = Color(0xFF8E8E93);
  static const _dLine = Color(0xFFEAEAEE);
  static const _dPill = Color(0xFFF1F1F4);
  static const _pBlue = Color(0xFFBCE3F7);
  static const _pYellow = Color(0xFFFDF196);
  static const _pGreen = Color(0xFFC9F2A8);
  static const _pPurple = Color(0xFFC5B9F5);
  static const _pCoral = Color(0xFFF9B994);

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _dBg,
      child: LayoutBuilder(
        builder: (context, c) {
          final cw = c.maxWidth;
          final wide = cw >= 900;
          final pad = cw >= 600 ? 28.0 : 16.0;

          return RefreshIndicator(
            color: _dInk,
            onRefresh: _loadDashboard,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(pad, 8, pad, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1300),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _revenueBanner(cw),
                      const SizedBox(height: 16),
                      _statsGrid(cw - pad * 2, wide),
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: _chartCard()),
                            const SizedBox(width: 16),
                            Expanded(flex: 2, child: _quickActions(3)),
                          ],
                        )
                      else ...[
                        _quickActions(cw >= 600 ? 6 : 3),
                        const SizedBox(height: 16),
                        _chartCard(),
                      ],
                      const SizedBox(height: 16),
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: _recentTxns()),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: Column(
                                children: [
                                  _topProducts(),
                                  const SizedBox(height: 16),
                                  _lowStock(),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _recentTxns(),
                        const SizedBox(height: 16),
                        _topProducts(),
                        const SizedBox(height: 16),
                        _lowStock(),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _revenueBanner(double cw) {
    final compact = cw < 600;
    return Container(
      padding: EdgeInsets.all(compact ? 20 : 24),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                "Today's Revenue",
                style: TextStyle(
                  color: _dMuted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _revUp ? _pGreen : _pCoral,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _revUp
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      color: _dInk,
                      size: 14,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '$_revDeltaLabel vs yesterday',
                      style: const TextStyle(
                        color: _dInk,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'PKR ${_fmt(_todayRevenue)}',
              style: TextStyle(
                color: _dInk,
                fontSize: compact ? 34 : 42,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.2,
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: widget.onSell,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(
                  AuthController.instance.isRestaurantPos
                      ? 'New Order'
                      : 'New Sale',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _dInk,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 13,
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: widget.onHeld,
                icon: const Icon(Icons.pause_circle_outline_rounded, size: 18),
                label: Text('Held Orders ($_heldCount)'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _dInk,
                  backgroundColor: _dPill,
                  side: const BorderSide(color: _dLine),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: (_pushing || _getting) ? null : _pushToCloud,
                icon: _pushing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_upload_outlined, size: 18),
                label: Text(_pushing ? 'Pushing…' : 'Push to Cloud'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _dInk,
                  backgroundColor: const Color(0xFFD8F3E8),
                  side: const BorderSide(color: _dLine),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
              OutlinedButton.icon(
                onPressed: (_pushing || _getting) ? null : _getFromCloud,
                icon: _getting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.cloud_download_outlined, size: 18),
                label: Text(_getting ? 'Getting…' : 'Get from Cloud'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _dInk,
                  backgroundColor: const Color(0xFFDCEBFF),
                  side: const BorderSide(color: _dLine),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 13,
                  ),
                  textStyle: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13.5,
                  ),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statsGrid(double width, bool wide) {
    final cols = wide ? 3 : 2;
    const gap = 12.0;
    final itemW = (width - gap * (cols - 1)) / cols;

    final stats = [
      _Stat(
        'Sales',
        '$_ordersCount',
        'Local',
        true,
        Icons.shopping_bag_outlined,
        _pBlue,
      ),
      _Stat(
        'Customers',
        '$_customersCount',
        'Saved',
        true,
        Icons.people_outline_rounded,
        _pPurple,
      ),
      _Stat(
        'Avg. Order',
        'PKR ${_fmt(_avgOrder)}',
        'Avg',
        true,
        Icons.payments_outlined,
        _pYellow,
      ),
      _Stat(
        'Items Sold',
        '$_itemsSold',
        'Total',
        true,
        Icons.receipt_long_outlined,
        _pGreen,
      ),
      _Stat(
        'Products',
        '$_productsCount',
        'Catalog',
        true,
        Icons.inventory_2_outlined,
        _pBlue,
      ),
      _Stat(
        'Total Stock Qty',
        '$_totalProductQty',
        'Units',
        true,
        Icons.layers_outlined,
        _pCoral,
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
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: s.color,
                  shape: BoxShape.circle,
                ),
                child: Icon(s.icon, color: _dInk, size: 20),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _dPill,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  s.delta,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _dMuted,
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
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
                color: _dInk,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(s.label, style: const TextStyle(fontSize: 12.5, color: _dMuted)),
        ],
      ),
    );
  }

  Widget _chartCard() {
    final vals = _weekly ? _weekVals : _monthVals;
    final lbls = _weekly ? _weekLbl : _monthLbl;
    final hi = vals.indexOf(vals.reduce(math.max));

    return Container(
      padding: const EdgeInsets.all(18),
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
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _dInk,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Revenue in PKR thousands',
                      style: TextStyle(fontSize: 12, color: _dMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: _dPill,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _toggle(
                      'Week',
                      _weekly,
                      () => setState(() => _weekly = true),
                    ),
                    _toggle(
                      'Month',
                      !_weekly,
                      () => setState(() => _weekly = false),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 210,
            child: TweenAnimationBuilder<double>(
              key: ValueKey(_weekly),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, t, _) => CustomPaint(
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
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? _dInk : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: active ? Colors.white : _dMuted,
          ),
        ),
      ),
    );
  }

  // ---------- Quick actions ----------
  Widget _quickActions(int cols) {
    final auth = AuthController.instance;
    final actions = [
      if (auth.canViewNavIndex(1))
        _Action(
          auth.isRestaurantPos ? 'New Order' : 'New Sale',
          Icons.point_of_sale_outlined,
          _pBlue,
          widget.onSell,
        ),
      if (auth.canViewNavIndex(3))
        _Action(
          'Returns',
          Icons.assignment_return_outlined,
          _pCoral,
          widget.onReturns,
        ),
      if (auth.canViewNavIndex(4))
        _Action(
          'Hold Orders',
          Icons.pause_circle_outline_rounded,
          _pYellow,
          widget.onHeld,
        ),
      if (auth.canViewNavIndex(5))
        _Action(
          'Customers',
          Icons.person_add_outlined,
          _pPurple,
          widget.onCustomers,
        ),
      if (auth.canViewNavIndex(13))
        _Action(
          'Accounts',
          Icons.account_balance_wallet_outlined,
          _pGreen,
          widget.onAccounts,
        ),
      if (auth.canViewNavIndex(11))
        _Action('Reports', Icons.insights_outlined, _pBlue, widget.onReports),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t('Quick Actions'),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _dInk,
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, c) {
              const gap = 10.0;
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
                          padding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _dBg,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _dLine),
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: a.color,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(a.icon, color: _dInk, size: 20),
                              ),
                              const SizedBox(height: 9),
                              Text(
                                context.t(a.label),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: _dInk,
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

  Widget _recentTxns() {
    return Container(
      padding: const EdgeInsets.all(18),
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
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _dInk,
                  ),
                ),
              ),
              TextButton(
                onPressed: widget.onOrders,
                style: TextButton.styleFrom(
                  foregroundColor: _dInk,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Text(
                  'View all',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: _dInk,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_recentSales.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'No transactions yet',
                  style: TextStyle(color: _dMuted, fontSize: 13),
                ),
              ),
            )
          else
            for (int i = 0; i < _recentSales.length; i++) ...[
              _txnRow(_recentSales[i]),
              if (i != _recentSales.length - 1)
                const Divider(height: 1, color: _dLine),
            ],
        ],
      ),
    );
  }

  Widget _txnRow(Txn t) {
    final statusBg = t.status == 'Paid'
        ? _pGreen
        : (t.status == 'Hold' ? _pYellow : _pCoral);
    final circleBg = t.method == 'Cash'
        ? _pGreen
        : (t.method == 'Card' ? _pBlue : _pPurple);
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
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: circleBg, shape: BoxShape.circle),
            child: Icon(methodIcon, color: _dInk, size: 19),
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
                    color: _dInk,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.invoice} · ${t.method} · ${t.time}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: _dMuted),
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
                  color: _dInk,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  t.status,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: _dInk,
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
    final items = _topProdList;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top Products',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: _dInk,
            ),
          ),
          const SizedBox(height: 14),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No sales data yet',
                style: TextStyle(color: _dMuted, fontSize: 13),
              ),
            )
          else
            for (int i = 0; i < items.length; i++)
              Padding(
                padding: EdgeInsets.only(
                  bottom: i == items.length - 1 ? 0 : 14,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == 0 ? _pYellow : _dPill,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                          color: i == 0 ? _dInk : _dMuted,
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
                                    color: _dInk,
                                  ),
                                ),
                              ),
                              Text(
                                '${items[i].$2} sold',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: _dMuted,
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
                              backgroundColor: _dPill,
                              valueColor: AlwaysStoppedAnimation(
                                i == 0 ? _dInk : _pBlue,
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
    final items = _lowStockList;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: _pYellow,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: _dInk,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Low Stock Alert',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _dInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'All products are well stocked',
                style: TextStyle(color: _dMuted, fontSize: 13),
              ),
            )
          else
            for (int i = 0; i < items.length; i++) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        items[i].$1,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: _dInk,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: items[i].$2 == 'Out of stock'
                            ? _pCoral
                            : _pYellow,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        items[i].$2,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: _dInk,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (i != items.length - 1)
                const Divider(height: 1, color: _dLine),
            ],
        ],
      ),
    );
  }

  // ---------- helpers ----------
  BoxDecoration _cardDeco() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: _dLine),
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
    final maxV = math.max(1.0, values.reduce(math.max) * 1.12);
    final slot = size.width / values.length;
    final barW = math.min(slot * 0.5, 44.0);

    // Grid lines
    final gridPaint = Paint()
      ..color = const Color(0xFFEAEAEE)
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
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      );

      final isHi = i == highlight;
      final paint = Paint()
        ..color = isHi ? const Color(0xFF111111) : const Color(0xFFBCE3F7);
      canvas.drawRRect(rrect, paint);

      // Label
      final tp = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: isHi ? FontWeight.w800 : FontWeight.w500,
            color: isHi ? const Color(0xFF111111) : const Color(0xFF8E8E93),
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
              fontSize: 11,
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
            const Radius.circular(12),
          ),
          Paint()..color = const Color(0xFF111111),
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
