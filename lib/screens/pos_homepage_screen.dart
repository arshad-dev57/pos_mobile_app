import 'order_documents_screen.dart';
import '../models/order_document_kind.dart';
import '../core/permissions/pos_page_permissions.dart';
import '../widgets/profile_avatar.dart';
import '../models/sales_overview.dart';
import '../widgets/sales_total.dart';
import '../services/whatsapp_share_service.dart';
import 'dart:math' as math;
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/core/database/local_db.dart';
import 'package:bisonstechs_pos_mobile/core/i18n/locale_controller.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:bisonstechs_pos_mobile/widgets/language_picker.dart';
import 'package:bisonstechs_pos_mobile/screens/accounts_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/categories_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/customers_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/deals_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/held_screen.dart';
import 'package:bisonstechs_pos_mobile/screens/loyalty_settings_screen.dart';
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
  NavItem(Icons.bar_chart_outlined, 'Sales'),
  NavItem(Icons.assignment_return_rounded, 'Returns'),
  NavItem(Icons.pause_circle_rounded, 'Held'),
  NavItem(Icons.people_alt_rounded, 'Customers'),
  NavItem(Icons.local_shipping_rounded, 'Suppliers'),
  NavItem(Icons.category_rounded, 'Categories'),
  NavItem(Icons.inventory_2_outlined, 'Items'),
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

const _sideInk = Color(0xff393c50);
const _sideHint = Color(0xff797f95);
const _sideBlue = Color(0xff146bb5);
const _sideBlueSoft = Color(0xffedf6ff);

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
  bool _accountsExpanded = false;
  int _accountsTab = 3;
  String _accountsBook = 'daybook';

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
    _selectAccountsPage(3, 'daybook');
    final wide = MediaQuery.sizeOf(context).width >= 900;
    if (!wide) _scaffoldKey.currentState?.openDrawer();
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
      _toggleAccounts();
      return;
    }
    if (i == 15) {
      _openRestaurant();
      return;
    }
    setState(() {
      _index = i;
      if (i != 13) _accountsExpanded = false;
    });
  }

  void _toggleAccounts({bool closeDrawer = false}) {
    if (closeDrawer) Navigator.of(context).pop();
    if (!_canOpenNav(13)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t('You do not have permission for this page')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _accountsExpanded = !_accountsExpanded;
    });
  }

  void _selectAccountsPage(int tab, String? book, {bool closeDrawer = false}) {
    if (closeDrawer) Navigator.of(context).pop();
    if (!_canOpenNav(13)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.t('You do not have permission for this page')),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() {
      _index = 13;
      _accountsExpanded = true;
      _accountsTab = tab;
      if (book != null) _accountsBook = book;
    });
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
              width: 300,
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
              shape: const RoundedRectangleBorder(),
              child: _Sidebar(
                index: _index,
                inDrawer: true,
                accountsTab: _accountsTab,
                accountsBook: _accountsBook,
                onSelect: (i) {
                  if (i == 13) {
                    _toggleAccounts();
                  } else {
                    _select(i, closeDrawer: true);
                  }
                },
                onSelectAccountsPage: (tab, book) =>
                    _selectAccountsPage(tab, book, closeDrawer: true),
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
              child: _Sidebar(
                index: _index,
                accountsTab: _accountsTab,
                accountsBook: _accountsBook,
                onSelect: _select,
                onSelectAccountsPage: _selectAccountsPage,
              ),
            ),
          Expanded(
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  if (_index != 3 &&
                      _index != 5 &&
                      _index != 6 &&
                      _index != 7 &&
                      _index != 8 &&
                      _index != 9 &&
                      _index != 10 &&
                      _index != 14 &&
                      _index != 11 &&
                      _index != 13 &&
                      _index != 17 &&
                      (_index != 2 || wide))
                    _TopBar(
                      dashboard: _index == 0,
                      onSettings: () => _select(14),
                      wide: wide,
                      onMenu: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                  Expanded(
                    child: switch (_index) {
                      0 => _HomeContent(
                        onSell: _openNewSale,
                        onOrders: () => _select(2),
                        onStock: () => _select(9),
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
                        onStock: () => _select(9),
                        onReturns: () => _select(3),
                        onHeld: () => _select(4),
                        onCustomers: () => _select(5),
                        onReports: () => _select(11),
                        onAccounts: _openAccounts,
                      ),
                      2 => SalesScreen(onBack: () => _select(0)),
                      3 => ReturnsScreen(onBack: () => _select(0)),
                      4 => HeldScreen(embedded: true, onRecall: _openNewSale),
                      5 => CustomersScreen(onBack: () => _select(0)),
                      6 => SuppliersScreen(onBack: () => _select(0)),
                      7 => CategoriesScreen(onBack: () => _select(0)),
                      8 => ProductsScreen(onBack: () => _select(0)),
                      9 => StockScreen(onBack: () => _select(0)),
                      10 => ExpiryScreen(onBack: () => _select(0)),
                      11 => ReportsScreen(onBack: () => _select(0)),
                      13 => AccountsModuleScreen(
                        embedded: true,
                        tab: _accountsTab,
                        bookTab: _accountsBook,
                        onMenu: wide
                            ? null
                            : () => _scaffoldKey.currentState?.openDrawer(),
                        onNavigate: (tab, book) => setState(() {
                          _accountsTab = tab;
                          if (book != null) _accountsBook = book;
                        }),
                      ),
                      14 => SettingsScreen(onBack: () => _select(0)),
                      16 => const DealsScreen(embedded: true),
                      17 => PriceListScreen(onBack: () => _select(0)),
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

class _Sidebar extends StatefulWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final bool inDrawer;
  final int accountsTab;
  final String accountsBook;
  final void Function(int tab, String? book)? onSelectAccountsPage;
  const _Sidebar({
    required this.index,
    required this.onSelect,
    this.inDrawer = false,
    this.accountsTab = 3,
    this.accountsBook = 'daybook',
    this.onSelectAccountsPage,
  });

  @override
  State<_Sidebar> createState() => _SidebarState();
}

class _SidebarState extends State<_Sidebar> {
  final Set<String> _open = <String>{};

  bool _navActive(int i) => widget.index == i;
  bool _accActive(int tab, String? book) =>
      widget.index == 13 &&
      widget.accountsTab == tab &&
      (book == null || widget.accountsBook == book);

  void _toggleGroup(String key) => setState(
    () => _open.contains(key) ? _open.remove(key) : _open.add(key),
  );

  void _openDoc(OrderDocumentKind kind) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => OrderDocumentsScreen(kind: kind)));
  }

  Widget _menuTile(
    IconData icon,
    String label, {
    bool active = false,
    bool nested = false,
    VoidCallback? onTap,
  }) => _MenuTile(
    icon: icon,
    label: label,
    active: active,
    nested: nested,
    onTap: onTap ?? () {},
  );

  Widget _menuGroup(String key, IconData icon, String label, List<Widget> rows) {
    final open = _open.contains(key);
    return Column(
      children: [
        _MenuTile(
          icon: icon,
          label: label,
          expandable: true,
          expanded: open,
          onTap: () => _toggleGroup(key),
        ),
        if (open) ...rows,
      ],
    );
  }

  Widget _menuSection(BuildContext context, String title, List<Widget> tiles) {
    if (tiles.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 7),
            child: Text(
              context.t(title),
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: _sideInk,
              ),
            ),
          ),
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x140b1f33),
                  blurRadius: 10,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            child: Column(children: tiles),
          ),
        ],
      ),
    );
  }

  List<Widget> _menuTiles(BuildContext context) {
    final auth = AuthController.instance;
    final isRestaurant = auth.isRestaurantPos;
    final children = <Widget>[];

    // ── People ──
    final people = <Widget>[
      if (auth.canViewNavIndex(5))
        _menuTile(
          Icons.people_alt_rounded,
          'Customers',
          active: _navActive(5),
          onTap: () => widget.onSelect(5),
        ),
      if (auth.canViewNavIndex(6))
        _menuTile(
          Icons.local_shipping_rounded,
          'Suppliers',
          active: _navActive(6),
          onTap: () => widget.onSelect(6),
        ),
    ];
    children.add(_menuSection(context, 'People', people));

    // ── My Business ──
    final biz = <Widget>[
      if (auth.canViewNavIndex(0))
        _menuTile(
          Icons.dashboard_rounded,
          'Dashboard',
          active: _navActive(0),
          onTap: () => widget.onSelect(0),
        ),
    ];
    final saleRows = <Widget>[
      if (auth.canViewNavIndex(1))
        _menuTile(
          Icons.point_of_sale_rounded,
          'New Sale',
          nested: true,
          active: _navActive(1),
          onTap: () => widget.onSelect(1),
        ),
      if (auth.canViewNavIndex(2))
        _menuTile(
          Icons.receipt_long_outlined,
          'Sales',
          nested: true,
          active: _navActive(2),
          onTap: () => widget.onSelect(2),
        ),
      if (auth.canViewNavIndex(13))
        _menuTile(
          Icons.move_to_inbox_outlined,
          'Payment In',
          nested: true,
          active: _accActive(3, 'payment-in'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'payment-in'),
        ),
      if (auth.canViewPosPage(PosPagePermissions.estimates))
        _menuTile(
          Icons.request_quote_outlined,
          'Quotations / Estimates',
          nested: true,
          onTap: () => _openDoc(OrderDocumentKind.estimate),
        ),
      if (auth.canViewPosPage(PosPagePermissions.salesOrders))
        _menuTile(
          Icons.assignment_outlined,
          'Sales Orders',
          nested: true,
          onTap: () => _openDoc(OrderDocumentKind.salesOrder),
        ),
      if (auth.canViewPosPage(PosPagePermissions.deliveryNotes))
        _menuTile(
          Icons.local_shipping_outlined,
          'Delivery Notes',
          nested: true,
          onTap: () => _openDoc(OrderDocumentKind.deliveryNote),
        ),
      if (auth.canViewNavIndex(3))
        _menuTile(
          Icons.assignment_return_outlined,
          'Returns',
          nested: true,
          active: _navActive(3),
          onTap: () => widget.onSelect(3),
        ),
      if (auth.canViewNavIndex(4))
        _menuTile(
          Icons.pause_circle_outlined,
          'Held',
          nested: true,
          active: _navActive(4),
          onTap: () => widget.onSelect(4),
        ),
    ];
    if (saleRows.isNotEmpty) {
      biz.add(_menuGroup('sale', Icons.paid_outlined, 'Sale', saleRows));
    }
    final purchaseRows = <Widget>[
      _menuTile(
        Icons.outbox_outlined,
        'Payment Out',
        nested: true,
        active: _accActive(3, 'payment-out'),
        onTap: () => widget.onSelectAccountsPage?.call(3, 'payment-out'),
      ),
      _menuTile(
        Icons.call_made_rounded,
        'Payables',
        nested: true,
        active: _accActive(3, 'payables'),
        onTap: () => widget.onSelectAccountsPage?.call(3, 'payables'),
      ),
    ];
    if (auth.canViewNavIndex(13)) {
      biz.add(
        _menuGroup(
          'purchase',
          Icons.shopping_cart_outlined,
          'Purchase',
          purchaseRows,
        ),
      );
      biz.add(
        _menuTile(
          Icons.account_balance_wallet_outlined,
          'Expenses',
          active: _accActive(3, 'expenses'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'expenses'),
        ),
      );
    }
    if (auth.canViewNavIndex(11)) {
      biz.add(
        _menuTile(
          Icons.assignment_outlined,
          'Reports',
          active: _navActive(11),
          onTap: () => widget.onSelect(11),
        ),
      );
    }
    if (auth.canViewNavIndex(14)) {
      biz.add(
        _menuTile(
          Icons.currency_rupee_outlined,
          'Loyalty Points',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const LoyaltySettingsScreen()),
          ),
        ),
      );
    }
    children.add(_menuSection(context, 'My Business', biz));

    // ── Cash & Bank ──
    final cash = <Widget>[
      if (auth.canViewNavIndex(13)) ...[
        _menuTile(
          Icons.account_balance_outlined,
          'Bank Accounts',
          active: _accActive(3, 'bankbook'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'bankbook'),
        ),
        _menuTile(
          Icons.payments_outlined,
          'Cash In-Hand',
          active: _accActive(3, 'cashbook'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'cashbook'),
        ),
        _menuTile(
          Icons.swap_horiz_rounded,
          'Cash & Bank Entry',
          active: _accActive(3, 'cash'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'cash'),
        ),
        _menuTile(
          Icons.call_received_rounded,
          'Receivables',
          active: _accActive(3, 'receivables'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'receivables'),
        ),
        _menuTile(
          Icons.receipt_long_outlined,
          'Ledgers',
          active: _accActive(3, 'ledgers'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'ledgers'),
        ),
        _menuTile(
          Icons.menu_book_outlined,
          'Day Book',
          active: _accActive(3, 'daybook'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'daybook'),
        ),
        _menuTile(
          Icons.schedule_rounded,
          'Shifts',
          active: _accActive(3, 'shifts'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'shifts'),
        ),
        _menuTile(
          Icons.lock_clock_outlined,
          'Daily Closing',
          active: _accActive(3, 'closing'),
          onTap: () => widget.onSelectAccountsPage?.call(3, 'closing'),
        ),
        _menuTile(
          Icons.bar_chart_rounded,
          'Account Reports',
          active: _accActive(2, null),
          onTap: () => widget.onSelectAccountsPage?.call(2, null),
        ),
      ],
    ];
    children.add(_menuSection(context, 'Cash & Bank', cash));

    // ── Catalog ──
    final catalog = <Widget>[
      if (auth.canViewNavIndex(8))
        _menuTile(
          Icons.inventory_2_outlined,
          'Items',
          active: _navActive(8),
          onTap: () => widget.onSelect(8),
        ),
      if (auth.canViewNavIndex(7))
        _menuTile(
          Icons.category_rounded,
          'Categories',
          active: _navActive(7),
          onTap: () => widget.onSelect(7),
        ),
      if (auth.canViewNavIndex(9))
        _menuTile(
          Icons.warehouse_rounded,
          'Inventory',
          active: _navActive(9),
          onTap: () => widget.onSelect(9),
        ),
      if (auth.canViewNavIndex(10))
        _menuTile(
          Icons.event_busy_rounded,
          'Expiry',
          active: _navActive(10),
          onTap: () => widget.onSelect(10),
        ),
      if (auth.canViewNavIndex(17))
        _menuTile(
          Icons.sell_rounded,
          'Prices',
          active: _navActive(17),
          onTap: () => widget.onSelect(17),
        ),
      if (isRestaurant && auth.canViewNavIndex(16))
        _menuTile(
          Icons.local_offer_rounded,
          'Deals',
          active: _navActive(16),
          onTap: () => widget.onSelect(16),
        ),
    ];
    children.add(_menuSection(context, 'Catalog', catalog));

    // ── Manage ──
    final manage = <Widget>[
      if (isRestaurant && auth.canViewNavIndex(15))
        _menuTile(
          Icons.restaurant_rounded,
          'Restaurant',
          onTap: () => widget.onSelect(15),
        ),
      if (auth.canViewNavIndex(12))
        _menuTile(
          Icons.admin_panel_settings_rounded,
          'POS Admin',
          active: _navActive(12),
          onTap: () => widget.onSelect(12),
        ),
      if (auth.canViewNavIndex(14))
        _menuTile(
          Icons.settings_rounded,
          'Settings',
          active: _navActive(14),
          onTap: () => widget.onSelect(14),
        ),
    ];
    children.add(_menuSection(context, 'Manage', manage));
    return children;
  }

  @override
  Widget build(BuildContext context) {
    final company = WhatsAppShareService.instance.companyName().trim();
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(right: BorderSide(color: Color(0xFFEAEAEE))),
      ),
      child: SafeArea(
        child: Column(
          children: [
            DecoratedBox(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xff89c8ff), Color(0xffe5f3ff)],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
                child: Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x22000000),
                            blurRadius: 8,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: _sideBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Bisonstechs POS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              color: _sideInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            company.isEmpty || company == 'Bisonstechs POS'
                                ? 'Point of Sale'
                                : company,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: _sideHint,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (widget.inDrawer)
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.close_rounded, color: _sideHint),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xfff3f6fb),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 4, 0, 14),
                  children: _menuTiles(context),
                ),
              ),
            ),
            const _ShiftStatusCard(),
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
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Card(
                    margin: EdgeInsets.zero,
                    color: Colors.white,
                    surfaceTintColor: Colors.white,
                    shadowColor: Colors.black26,
                    elevation: 2,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 4, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: !AuthController.instance.canOpenProfile
                                  ? null
                                  : () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const ProfileScreen(),
                                        ),
                                      );
                                    },
                              child: Row(
                                children: [
                                  ProfileAvatar(
                                    size: 38,
                                    fallback: Container(
                                      width: 38,
                                      height: 38,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: _sideBlueSoft,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        initials.isEmpty ? 'U' : initials,
                                        style: const TextStyle(
                                          color: _sideBlue,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _sideInk,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                          ),
                                        ),
                                        Text(
                                          role,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: _sideHint,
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
                            tooltip: 'Sign out',
                            onPressed: () => confirmAndSignOut(context),
                            icon: const Icon(
                              Icons.logout_rounded,
                              color: _sideHint,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),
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

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool nested;
  final bool expandable;
  final bool expanded;
  final VoidCallback onTap;
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
    this.nested = false,
    this.expandable = false,
    this.expanded = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = active ? _sideBlue : _sideInk;
    final iconColor = active ? _sideBlue : _sideHint;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 48,
          padding: EdgeInsets.only(left: nested ? 34 : 14, right: 10),
          decoration: BoxDecoration(
            color: active ? _sideBlueSoft : Colors.transparent,
            border: const Border(
              bottom: BorderSide(color: Color(0xfff0f1f6)),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 21, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.t(label),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ),
              Icon(
                expandable
                    ? (expanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded)
                    : Icons.chevron_right_rounded,
                size: 22,
                color: _sideBlue,
              ),
            ],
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
                _bItem(context, Icons.home_outlined, 'Home', 0),
              if (auth.canViewNavIndex(2))
                _bItem(context, Icons.bar_chart_outlined, 'Sales', 2),
              if (auth.canViewNavIndex(1))
                _bItem(
                  context,
                  Icons.add_circle_outline,
                  auth.isRestaurantPos ? 'New Order' : 'New Sale',
                  1,
                ),
              if (auth.canViewNavIndex(8))
                _bItem(context, Icons.inventory_2_outlined, 'Items', 8),
              _bItem(context, Icons.menu_rounded, 'More', -1),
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
            Icon(
              icon,
              size: 24,
              color: active ? const Color(0xff0075ce) : const Color(0xff3a4056),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                context.t(label).toUpperCase(),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                  color: active
                      ? const Color(0xff0075ce)
                      : const Color(0xff3a4056),
                ),
              ),
            ),
          ],
        ),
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Card(
        margin: EdgeInsets.zero,
        color: Colors.white,
        surfaceTintColor: Colors.white,
        shadowColor: Colors.black26,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: shift != null
                          ? const Color(0xff008c69)
                          : const Color(0xffa86400),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      shift != null ? 'Shift open' : 'No active shift',
                      style: const TextStyle(
                        color: _sideInk,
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
                style: const TextStyle(color: _sideHint, fontSize: 12),
              ),
              if (shift != null) ...[
                const SizedBox(height: 3),
                Text(
                  'Drawer: PKR $opening',
                  style: const TextStyle(color: _sideHint, fontSize: 12),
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
                          foregroundColor: _sideBlue,
                          side: const BorderSide(color: Color(0xffcfe6fb)),
                          backgroundColor: _sideBlueSoft,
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
                          backgroundColor: _sideBlue,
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
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  final bool wide;
  final VoidCallback onMenu;
  final bool dashboard;
  final VoidCallback onSettings;
  const _TopBar({
    required this.wide,
    required this.onMenu,
    required this.dashboard,
    required this.onSettings,
  });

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
    if (dashboard) {
      final auth = AuthController.instance;
      final user = auth.currentUser;
      final name = (user?['firstName'] ?? user?['name'] ?? context.t('Cashier'))
          .toString();
      return Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: Colors.black26,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          child: Row(
            children: [
              IconButton(
                tooltip: context.t('Menu'),
                onPressed: wide
                    ? !auth.canOpenProfile
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ProfileScreen(),
                              ),
                            )
                    : onMenu,
                icon: ProfileAvatar(
                  size: 32,
                  fallback: const Icon(
                    Icons.storefront_outlined,
                    color: Color(0xff0075ce),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  onTap: !auth.canOpenProfile
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ProfileScreen(),
                          ),
                        ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        WhatsAppShareService.instance.companyName(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff383b50),
                        ),
                      ),
                      Text(
                        '${_greeting(context)}, $name · ${_date(context)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: K.muted),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                tooltip: context.t('Language'),
                onPressed: () => showLanguageSheet(context),
                icon: const Icon(
                  Icons.translate_outlined,
                  size: 20,
                  color: K.muted,
                ),
              ),
              FutureBuilder<List<StockAlertItem>>(
                future: StockAlertService.instance.getActiveAlerts(),
                builder: (_, snapshot) => IconButton(
                  tooltip: context.t('Notifications'),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsScreen(),
                    ),
                  ),
                  icon: Badge(
                    isLabelVisible: snapshot.data?.isNotEmpty == true,
                    child: const Icon(
                      Icons.notifications_none_rounded,
                      color: K.muted,
                    ),
                  ),
                ),
              ),
              if (auth.canViewNavIndex(14))
                IconButton(
                  tooltip: context.t('Settings'),
                  onPressed: onSettings,
                  icon: const Icon(Icons.settings_outlined, color: K.muted),
                ),
            ],
          ),
        ),
      );
    }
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
                    final name = (u?['name'] ?? u?['email'] ?? cashierFallback).toString().trim();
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
                onTap: !AuthController.instance.canOpenProfile
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ProfileScreen(),
                          ),
                        );
                      },
                child: ProfileAvatar(
                  size: 42,
                  fallback: CircleAvatar(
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
  final VoidCallback onStock;
  final VoidCallback onReturns;
  final VoidCallback onHeld;
  final VoidCallback onCustomers;
  final VoidCallback onReports;
  final VoidCallback onAccounts;
  const _HomeContent({
    required this.onSell,
    required this.onOrders,
    required this.onStock,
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
  String _period = 'All';
  List<double> _history = const [];
  List<String> _historyLabels = const [];
  bool _pushing = false;
  bool _getting = false;

  int? _totalSalesPaisa;
  double _todayRevenue = 0;
  String _revDeltaLabel = '0.0%';
  bool _revUp = true;
  int _heldCount = 0;
  int _ordersCount = 0;
  int _customersCount = 0;
  double _avgOrder = 0;
  double _itemsSold = 0;
  bool _hasOverview = false;
  static final _revenueFormat = NumberFormat('#,##0.##', 'en_US');
  int _productsCount = 0;
  int _totalProductQty = 0;

  List<double> _weekVals = [0, 0, 0, 0, 0, 0, 0];
  static const _weekLbl = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  List<double> _monthVals = [0, 0, 0, 0];
  List<String> get _monthLbl =>
      List.generate(_monthVals.length, (i) => 'Week ${i + 1}');

  List<Txn> _recentSales = [];
  List<(String, int, double)> _topProdList = [];
  List<(String, String)> _lowStockList = [];

  @override
  void initState() {
    super.initState();
    final saved = LocalDb.instance.currentSalesOverview;
    if (saved != null) _applyOverview(saved);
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
          'Upload pending items, categories, returns, accounts, shifts, '
          'stock movements and parties. The built-in MJ menu stays local.',
      confirmLabel: 'Push',
    );
    if (!confirmed || !mounted) return;
    setState(() => _pushing = true);
    try {
      final online = await PosDataService.instance.checkOnline();
      if (!online) {
        _toast('Check your connection and try again.', isError: true);
        return;
      }
      final pushed = await PosDataService.instance.syncAllPending();
      final pending = await PosDataService.instance.getPendingSyncCount();
      if (!mounted) return;
      _toast(
        pushed && pending == 0
            ? 'Data uploaded successfully.'
            : 'Upload incomplete. Please try again.',
        isError: !pushed || pending != 0,
      );
      await _loadDashboard();
    } catch (err) {
      _toast('Upload failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _pushing = false);
    }
  }

  Future<void> _getFromCloud() async {
    if (_pushing || _getting) return;
    final confirmed = await _confirmCloudSync(
      title: 'Get from Cloud?',
      body:
          'Download returns, accounts, customers, suppliers, categories and products with stock and units from the ERP cloud.',
      confirmLabel: 'Get',
    );
    if (!confirmed || !mounted) return;
    setState(() => _getting = true);
    try {
      final result = await PosDataService.instance.pullAllFromCloud();
      if (!mounted) return;
      final ok = result['ok'] == true;
      final msg = (result['message'] ?? '').toString();
      final offline = msg.toLowerCase().contains('offline');
      _toast(
        ok
            ? 'Data downloaded successfully.'
            : offline
            ? 'Check your connection and try again.'
            : 'Download incomplete. Please try again.',
        isError: !ok,
      );
      await _loadDashboard();
    } catch (err) {
      _toast('Download failed. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _getting = false);
    }
  }

  void _applyOverview(SalesOverview overview) {
    _totalSalesPaisa = overview.totalPaisa;
    _ordersCount = overview.count;
    _avgOrder = overview.count == 0
        ? 0
        : overview.totalPaisa / 100 / overview.count;
    _itemsSold = overview.units;
    _hasOverview = true;
    final periods = overview.periods(DateTime.now());
    _todayRevenue = periods.today;
    _weekVals = periods.week;
    _monthVals = periods.month;
    final history = overview.history;
    _history = history.map((point) => point.amount).toList();
    final format = DateFormat('d MMM', 'en_US');
    _historyLabels = [
      'Start',
      for (final point in history.skip(1))
        point.date == null ? 'Total' : format.format(point.date!),
    ];
    _revUp = periods.today >= periods.yesterday;
    final delta = periods.today - periods.yesterday;
    _revDeltaLabel = periods.yesterday == 0
        ? (delta == 0 ? '0%' : '+PKR ${_revenueFormat.format(delta)}')
        : '${_revUp ? '+' : ''}${(100 * delta / periods.yesterday).toStringAsFixed(1)}%';
  }

  Future<void> _loadDashboard() async {
    final db = LocalDb.instance;
    final company = db.activeCompanyId;
    final overview = await db.getSalesOverview();
    final savedTotal = overview?.totalPaisa ?? await db.legacySalesTotalPaisa();
    if (!mounted || company != db.activeCompanyId) return;
    // Publish every sales metric together before any inventory or party reads.
    setState(() {
      _hasOverview = overview != null;
      _totalSalesPaisa = savedTotal;
      if (overview != null) _applyOverview(overview);
    });
    final sales = await PosDataService.instance.loadSales();
    final held = await PosDataService.instance.loadHeldSales();
    final customerCount = PosDataService.instance.dashboardCustomerCount();
    final stats = await PosDataService.instance.getProductStats();
    final outProds = await PosDataService.instance.loadProducts(
      stockFilter: 'out',
      limit: 3,
    );
    final lowProds = await PosDataService.instance.loadProducts(
      stockFilter: 'low',
      limit: 5,
    );

    final customers = await customerCount;
    if (!mounted || company != db.activeCompanyId) return;

    final now = DateTime.now();
    final prodQty = <String, int>{};
    final recent = <Txn>[];

    for (final s in sales) {
      final total =
          double.tryParse(
            '${s['grandTotal'] ?? s['totalAmount'] ?? s['total'] ?? 0}',
          ) ??
          0;
      final dt =
          DateTime.tryParse(
            (s['createdAt'] ?? s['orderDate'] ?? s['date'] ?? '').toString(),
          ) ??
          now;

      final rawItems = s['items'] is List ? s['items'] as List : const [];
      for (final item in rawItems.whereType<Map>()) {
        final q =
            (double.tryParse('${item['quantity'] ?? item['qty'] ?? 1}') ?? 1)
                .round();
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

    setState(() {
      _heldCount = held.length;
      _customersCount = customers;
      _productsCount = stats['all'] ?? 0;
      _totalProductQty = stats['total_qty'] ?? 0;
      _recentSales = recent;
      _topProdList = topProds;
      _lowStockList = lowStock;
    });
  }

  static const _dBg = Color(0xFFE4F3FF);
  static const _dInk = Color(0xFF383B50);
  static const _dMuted = Color(0xFF798199);
  static const _dLine = Color(0xFFE8ECF2);
  static const _dPill = Color(0xFFF4F6F9);
  static const _pBlue = Color(0xFFE6F3FF);
  static const _pYellow = Color(0xFFFFF2D9);
  static const _pGreen = Color(0xFFD9FBF1);
  static const _pPurple = Color(0xFFEFEAFF);
  static const _pCoral = Color(0xFFFFE8EC);

  static const _blue = Color(0xff0075ce);
  static const _green = Color(0xff00aa7c);
  static const _heading = TextStyle(
    color: _dInk,
    fontWeight: FontWeight.w600,
    fontSize: 15,
  );
  static const _gap = SizedBox(height: 11);
  Widget _panel(List<Widget> children) => Container(
    padding: const EdgeInsets.all(13),
    decoration: _cardDeco(),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: _dBg,
      child: LayoutBuilder(
        builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final overview = [
            SalesTotal(paisa: _totalSalesPaisa, onTap: widget.onOrders),
            _gap,
            _pair(
              'Sales',
              _hasOverview ? '$_ordersCount' : '—',
              'Customers',
              '$_customersCount',
              top: true,
            ),
            _gap,
            _chartCard(),
            _gap,
            _pair(
              'Avg. Order',
              _hasOverview ? 'PKR ${_revenueFormat.format(_avgOrder)}' : '—',
              'Items Sold',
              _hasOverview ? _revenueFormat.format(_itemsSold) : '—',
            ),
            _gap,
            _quickActions(
              wide
                  ? 3
                  : c.maxWidth >= 600
                  ? 6
                  : 3,
            ),
            _gap,
            _syncActions(),
          ];
          final details = [
            _recentTxns(),
            _gap,
            _lowStock(),
            _gap,
            _topProducts(),
          ];
          return RefreshIndicator(
            color: _blue,
            onRefresh: _loadDashboard,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                wide ? 20 : 8,
                11,
                wide ? 20 : 8,
                26,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1300),
                  child: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: overview,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 5,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: details,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [...overview, _gap, ...details],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _pair(
    String left,
    String value,
    String right,
    String other, {
    bool top = false,
    bool inset = false,
  }) {
    Widget metric(String label, String amount, bool first) => Expanded(
      child: Container(
        padding: EdgeInsets.all(inset ? 9 : 11),
        decoration: inset
            ? BoxDecoration(
                color: const Color(0xfff7f8fa),
                borderRadius: BorderRadius.circular(5),
              )
            : _cardDeco(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (top) ...[
              CircleAvatar(
                radius: 12,
                backgroundColor: first ? _pGreen : _pCoral,
                child: Icon(
                  first ? Icons.south_west_rounded : Icons.people_outline,
                  size: 16,
                  color: first ? _green : const Color(0xffed5775),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t(label),
                    style: TextStyle(
                      fontSize: inset ? 12 : 13,
                      color: inset ? _dInk : _dMuted,
                    ),
                  ),
                  const SizedBox(height: 5),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      amount,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: inset && first
                            ? _green
                            : const Color(0xff171922),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          metric(left, value, true),
          const SizedBox(width: 10),
          metric(right, other, false),
        ],
      ),
    );
  }

  Widget _chartCard() {
    final (values, labels) = switch (_period) {
      'Week' => (_weekVals, _weekLbl),
      'Month' => (_monthVals, _monthLbl),
      _ => (_history, _historyLabels),
    };
    final trend = _revUp ? _green : const Color(0xffe44c6c);
    return _panel([
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: 6,
        children: [
          Text(context.t('Sales Overview'), style: _heading),
          DecoratedBox(
            decoration: BoxDecoration(
              color: _dPill,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final period in const ['All', 'Week', 'Month'])
                  _toggle(
                    period,
                    _period == period,
                    () => setState(() => _period = period),
                  ),
              ],
            ),
          ),
        ],
      ),
      _gap,
      if (!_hasOverview)
        TextButton.icon(
          onPressed: widget.onOrders,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Open Sales to update the overview'),
        )
      else ...[
        Text(
          _period == 'All' ? 'All sales' : context.t("Today's Revenue"),
          textAlign: TextAlign.center,
          style: const TextStyle(color: _dMuted, fontSize: 13),
        ),
        Text(
          'PKR ${_revenueFormat.format(_period == 'All' ? _totalSalesPaisa! / 100 : _todayRevenue)}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: _green,
          ),
        ),
        const SizedBox(height: 6),
        if (_period == 'All')
          Text(
            '$_ordersCount invoices',
            textAlign: TextAlign.center,
            style: const TextStyle(color: _dMuted, fontSize: 13),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CircleAvatar(
                radius: 8,
                backgroundColor: _revUp ? _pGreen : _pCoral,
                child: Icon(
                  _revUp ? Icons.arrow_upward : Icons.arrow_downward,
                  color: trend,
                  size: 12,
                ),
              ),
              Text(
                _revDeltaLabel,
                style: TextStyle(
                  color: trend,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                context.t('vs yesterday'),
                style: const TextStyle(color: _dMuted, fontSize: 12),
              ),
            ],
          ),
        _gap,
        SizedBox(
          height: 145,
          child: Semantics(
            label: [
              for (final (i, v) in values.indexed)
                '${labels[i]} PKR ${_revenueFormat.format(v)}',
            ].join(', '),
            child: Stack(
              fit: StackFit.expand,
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(_period),
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 460),
                  curve: Curves.easeOut,
                  builder: (_, t, _) =>
                      CustomPaint(painter: _SalesLine(values, labels, t)),
                ),
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    for (final (i, v) in values.indexed)
                      Expanded(
                        child: Tooltip(
                          excludeFromSemantics: true,
                          triggerMode: TooltipTriggerMode.tap,
                          preferBelow: false,
                          message:
                              '${labels[i]} · PKR ${_revenueFormat.format(v)}',
                          child: const SizedBox.expand(),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Center(
          child: Text(
            _period == 'All'
                ? "${context.t("Today's Revenue")} · PKR ${_revenueFormat.format(_todayRevenue)}"
                : "${_period == 'Week' ? 'This week' : 'This month'} · PKR ${_revenueFormat.format(values.fold<double>(0, (sum, value) => sum + value))}",
            style: const TextStyle(
              color: _dInk,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
      const SizedBox(height: 6),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: widget.onSell,
              style: FilledButton.styleFrom(
                backgroundColor: _blue,
                padding: const EdgeInsets.symmetric(horizontal: 5),
              ),
              icon: const Icon(Icons.add, size: 18),
              label: Text(
                context.t(
                  AuthController.instance.isRestaurantPos
                      ? 'New Order'
                      : 'New Sale',
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextButton(
              onPressed: widget.onHeld,
              style: TextButton.styleFrom(
                backgroundColor: _pBlue,
                foregroundColor: _blue,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(
                "${context.t('Held Orders')} ($_heldCount)",
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    ]);
  }

  Widget _syncActions() {
    Widget action(bool upload) {
      final busy = upload ? _pushing : _getting;
      return Expanded(
        child: TextButton.icon(
          onPressed: _pushing || _getting
              ? null
              : upload
              ? _pushToCloud
              : _getFromCloud,
          style: TextButton.styleFrom(
            foregroundColor: _blue,
            padding: const EdgeInsets.symmetric(horizontal: 3),
          ),
          icon: busy
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  upload
                      ? Icons.cloud_upload_outlined
                      : Icons.cloud_download_outlined,
                  size: 19,
                ),
          label: Text(
            context.t(
              upload
                  ? (_pushing ? 'Pushing…' : 'Push to Cloud')
                  : (_getting ? 'Getting…' : 'Get from Cloud'),
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      );
    }

    return Container(
      decoration: _cardDeco(),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          action(true),
          const SizedBox(height: 23, child: VerticalDivider(color: _dLine)),
          action(false),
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
          color: active ? _blue : Colors.transparent,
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

    if (actions.isEmpty) return const SizedBox.shrink();
    return _panel([
      Text(context.t('Quick Actions'), style: _heading),
      _gap,
      LayoutBuilder(
        builder: (context, c) {
          final count = math.min(cols, actions.length);
          return Wrap(
            runSpacing: 12,
            children: [
              for (final a in actions)
                SizedBox(
                  width: c.maxWidth / count,
                  child: InkWell(
                    onTap: a.onTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      children: [
                        SizedBox(
                          height: 41,
                          width: 44,
                          child: Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              Positioned(
                                bottom: 3,
                                child: Container(
                                  width: 39,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: a.color,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                ),
                              ),
                              Icon(a.icon, size: 29, color: _dInk),
                            ],
                          ),
                        ),
                        Text(
                          context.t(a.label),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _dInk, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    ]);
  }

  Widget _recentTxns() {
    return Container(
      padding: const EdgeInsets.all(13),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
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
                  'See All',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: _blue,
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
                  fontWeight: FontWeight.w600,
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
      padding: const EdgeInsets.all(13),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Top Items',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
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
                          fontWeight: FontWeight.w600,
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
                                i == 0 ? _blue : const Color(0xff76bcff),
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
      padding: const EdgeInsets.all(13),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(context.t('Inventory'), style: _heading)),
              if (AuthController.instance.canViewNavIndex(9))
                TextButton(
                  onPressed: widget.onStock,
                  child: Text(
                    context.t('See All'),
                    style: const TextStyle(color: _blue),
                  ),
                ),
            ],
          ),
          const Divider(color: _dLine, height: 20),
          _pair(
            'Items',
            '$_productsCount',
            'Total Stock Qty',
            '$_totalProductQty',
            inset: true,
          ),
          const SizedBox(height: 16),
          Text(
            context.t('Low Stock Alert'),
            style: const TextStyle(
              color: _dInk,
              fontWeight: FontWeight.w500,
              fontSize: 14,
            ),
          ),
          _gap,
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
    borderRadius: BorderRadius.circular(9),
    boxShadow: const [
      BoxShadow(
        color: Color(0x210d3559),
        offset: Offset(0, 1.5),
        blurRadius: 3,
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

class _Action {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const _Action(this.label, this.icon, this.color, [this.onTap]);
}

class _SalesLine extends CustomPainter {
  final List<double> values;
  final List<String> labels;
  final double progress;
  const _SalesLine(this.values, this.labels, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - 26;
    final high = math.max(0.0, values.reduce(math.max));
    final low = math.min(0.0, values.reduce(math.min));
    final range = high == low ? 1.0 : high - low;
    final left = values.length > 4 ? 13.0 : 20.0;
    final points = [
      for (final (i, v) in values.indexed)
        Offset(
          left + i * (size.width - 2 * left) / (values.length - 1),
          base - (v * progress - low) / range * (base - 9),
        ),
    ];
    final path = Path()..addPolygon(points, false);
    final fill = Path.from(path)
      ..lineTo(points.last.dx, base + 5)
      ..lineTo(left, base + 5)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x2456aaff), Color(0x0356aaff)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2
        ..color = const Color(0xff51a2f4),
    );
    final tick = Paint()..color = const Color(0xffe4e7ef);
    for (double x = 0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, base + 6), Offset(x + 3, base + 6), tick);
    }
    for (final (i, p) in points.indexed) {
      canvas.drawCircle(p, 2.4, Paint()..color = const Color(0xff0075ce));
      final label = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: const TextStyle(fontSize: 11, color: Color(0xff777f97)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(
        canvas,
        Offset(
          (p.dx - label.width / 2).clamp(
            0.0,
            math.max(0.0, size.width - label.width),
          ),
          base + 10,
        ),
      );
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(_SalesLine old) =>
      old.values != values || old.progress != progress;
}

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
              fontWeight: FontWeight.w600,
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
