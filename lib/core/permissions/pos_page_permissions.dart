/// Page-wise POS permissions (stored as `user_permissions.page`).
/// Admin allots these on user create; login applies them to sidebar / terminal UI.
class PosPagePerm {
  final String page;
  final String label;
  final int navIndex; // matches PosHomePage `_navItems` index; -1 = not a nav tile
  final bool cashierDefault;

  const PosPagePerm({
    required this.page,
    required this.label,
    required this.navIndex,
    this.cashierDefault = false,
  });
}

class PosPagePermissions {
  PosPagePermissions._();

  static const profile = 'pos-profile';
  static const dashboard = 'pos-dashboard';
  static const sell = 'pos-sell';
  static const sales = 'pos-sales';
  static const estimates = 'pos-estimates';
  static const salesOrders = 'pos-sales-orders';
  static const deliveryNotes = 'pos-delivery-notes';
  static const returns = 'pos-returns';
  static const held = 'pos-held';
  static const customers = 'pos-customers';
  static const suppliers = 'pos-suppliers';
  static const purchases = 'pos-purchases';
  static const units = 'pos-units';
  static const categories = 'pos-categories';
  static const products = 'pos-products';
  static const inventory = 'pos-inventory';
  static const expiry = 'pos-expiry';
  static const reports = 'pos-reports';
  static const admin = 'pos-admin';
  static const accounts = 'pos-accounts';
  static const settings = 'pos-settings';
  static const restaurant = 'pos-restaurant';
  static const deals = 'pos-deals';
  static const priceList = 'pos-price-list';

  /// All allottable POS pages (order used in Add User UI).
  static const catalog = <PosPagePerm>[
    PosPagePerm(
      page: dashboard,
      label: 'Dashboard',
      navIndex: 0,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: sell,
      label: 'New Sale',
      navIndex: 1,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: sales,
      label: 'Sales',
      navIndex: 2,
      cashierDefault: true,
    ),
    // Order documents — sidebar tiles pushed over the shell (navIndex -1).
    PosPagePerm(
      page: estimates,
      label: 'Quotations / Estimates',
      navIndex: -1,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: salesOrders,
      label: 'Sales Orders',
      navIndex: -1,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: deliveryNotes,
      label: 'Delivery Notes',
      navIndex: -1,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: returns,
      label: 'Returns',
      navIndex: 3,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: held,
      label: 'Held',
      navIndex: 4,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: customers,
      label: 'Customers',
      navIndex: 5,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: suppliers,
      label: 'Suppliers',
      navIndex: 6,
    ),
    // Desktop-only sidebar pages — grantable here so one permission set
    // covers both apps (no matching mobile nav tile).
    PosPagePerm(page: purchases, label: 'Purchases', navIndex: -1),
    PosPagePerm(page: units, label: 'Units', navIndex: -1),
    PosPagePerm(
      page: categories,
      label: 'Categories',
      navIndex: 7,
    ),
    PosPagePerm(
      page: products,
      label: 'Items',
      navIndex: 8,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: inventory,
      label: 'Inventory',
      navIndex: 9,
    ),
    PosPagePerm(
      page: expiry,
      label: 'Expiry',
      navIndex: 10,
    ),
    PosPagePerm(
      page: reports,
      label: 'Reports',
      navIndex: 11,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: admin,
      label: 'POS Admin',
      navIndex: 12,
    ),
    PosPagePerm(
      page: accounts,
      label: 'Accounts',
      navIndex: 13,
    ),
    PosPagePerm(
      page: settings,
      label: 'Settings',
      navIndex: 14,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: restaurant,
      label: 'Restaurant',
      navIndex: 15,
    ),
    PosPagePerm(
      page: deals,
      label: 'Deals',
      navIndex: 16,
      cashierDefault: true,
    ),
    PosPagePerm(
      page: priceList,
      label: 'Prices',
      navIndex: 17,
      cashierDefault: true,
    ),
    PosPagePerm(page: profile, label: 'Profile & Company', navIndex: -1),
  ];

  static PosPagePerm? byNavIndex(int index) {
    for (final p in catalog) {
      if (p.navIndex == index) return p;
    }
    return null;
  }

  static PosPagePerm? byPage(String page) {
    final key = page.trim().toLowerCase();
    for (final p in catalog) {
      if (p.page == key) return p;
    }
    return null;
  }

  static Set<String> defaultCashierPages() => {
        for (final p in catalog)
          if (p.cashierDefault) p.page,
      };

  static List<Map<String, dynamic>> toApiPayload(Iterable<String> pages) {
    return [
      for (final page in pages)
        {
          'page': page,
          'canView': true,
          'canCreate': false,
          'canEdit': false,
          'canDelete': false,
        },
    ];
  }

  /// Normalize login / DB permission rows into a set of granted page keys.
  static Set<String> grantedPagesFromUser(Map<String, dynamic>? user) {
    if (user == null) return {};
    final raw = user['permissions'];
    if (raw is! List) return {};
    final out = <String>{};
    for (final item in raw) {
      if (item is! Map) continue;
      final page = (item['page'] ?? '').toString().trim().toLowerCase();
      if (page.isEmpty) continue;
      final canView = page == profile
          ? item['canView'] == true
          : item['canView'] != false;
      if (!canView) continue;
      out.add(page);
      // Legacy aliases from older seeds / web roles.
      if (page == 'pos' || page == 'pos-register') {
        out.add(sell);
        out.add(sales);
        out.add(dashboard);
        out.add(priceList);
      }
      if (page == sales) {
        out.add(priceList);
        // Order-document pages ride with Sales for users allotted before
        // they existed — the checklist can still grant them standalone.
        out.add(estimates);
        out.add(salesOrders);
        out.add(deliveryNotes);
      }
      if (page == 'pos-management') {
        out.add(admin);
      }
    }
    return out;
  }

  static String labelForPage(String page) =>
      byPage(page)?.label ?? page;
}
