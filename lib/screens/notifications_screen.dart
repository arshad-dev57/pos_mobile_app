import '../widgets/pos_section_page.dart';
import 'package:bisonstechs_pos_mobile/controllers/auth_controller.dart';
import 'package:bisonstechs_pos_mobile/services/pos_api_service.dart';
import 'package:bisonstechs_pos_mobile/services/stock_alert_service.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NotifEntry {
  final String id;
  final String category; // 'stock' | 'expiry' | 'system'
  final String title;
  final String body;
  final DateTime? time;
  final bool isCritical;

  const _NotifEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    this.time,
    this.isCritical = false,
  });
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _ink = PosSectionPage.ink;
  static const _muted = PosSectionPage.muted;
  static const _pBlue = PosSectionPage.sky;
  static const _pYellow = Color(0xfffff1d9);
  static const _pCoral = Color(0xffffe8eb);

  String _filter = 'all'; // all | stock | expiry | system
  bool _loading = true;
  List<_NotifEntry> _entries = const [];
  Set<String> _readIds = <String>{};

  String get _readPrefsKey {
    final cid = AuthController.instance.activeCompanyId;
    return 'read_notifications_${cid.isEmpty ? 'default' : cid}';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool triggerPush = false}) async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedRead = prefs.getStringList(_readPrefsKey) ?? const <String>[];

      if (triggerPush) {
        await StockAlertService.instance.checkAndNotify();
      }

      final stockAlerts = await StockAlertService.instance.getActiveAlerts();
      final list = <_NotifEntry>[
        for (final a in stockAlerts)
          _NotifEntry(
            id: a.id,
            category: (a.type == 'expired' || a.type == 'near_expiry')
                ? 'expiry'
                : 'stock',
            title: a.title,
            body: a.body,
            time: a.detectedAt,
            isCritical: a.type == 'out_of_stock' || a.type == 'expired',
          ),
      ];

      final token = AuthController.instance.session?.accessToken ?? '';
      if (token.isNotEmpty) {
        final res = await PosApiService.instance.getNotifications(
          token,
          query: {'limit': '50'},
        );
        if (res.success && res.data != null) {
          final rawList = res.data is List
              ? res.data as List
              : (res.data is Map && (res.data as Map)['notifications'] is List
                    ? (res.data as Map)['notifications'] as List
                    : (res.data is Map && (res.data as Map)['data'] is List
                          ? (res.data as Map)['data'] as List
                          : const []));
          for (final item in rawList.whereType<Map>()) {
            final id = (item['id'] ?? item['_id'] ?? '').toString();
            final title = (item['title'] ?? 'Notification').toString();
            final body = (item['message'] ?? item['body'] ?? '').toString();
            if (id.isEmpty && title.isEmpty) continue;
            list.add(
              _NotifEntry(
                id: id.isEmpty ? title : 'srv_$id',
                category: 'system',
                title: title,
                body: body,
                time: DateTime.tryParse(
                  (item['createdAt'] ?? item['date'] ?? '').toString(),
                ),
              ),
            );
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _readIds = savedRead.toSet();
        _entries = list;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(String id) async {
    if (_readIds.contains(id)) return;
    setState(() => _readIds.add(id));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readPrefsKey, _readIds.toList());
  }

  Future<void> _markAllRead() async {
    setState(() {
      _readIds = _entries.map((e) => e.id).toSet();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_readPrefsKey, _readIds.toList());
  }

  List<_NotifEntry> get _filtered {
    if (_filter == 'all') return _entries;
    return _entries.where((e) => e.category == _filter).toList();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _filtered;
    final unreadCount = _entries.where((e) => !_readIds.contains(e.id)).length;

    return PosSectionPage(
      title: 'Notifications',
      actions: [
        if (unreadCount > 0)
          IconButton(
            tooltip: 'Mark all read',
            onPressed: _markAllRead,
            icon: const Icon(Icons.done_all_rounded),
          ),
        IconButton(
          tooltip: 'Check alerts now',
          onPressed: _loading ? null : () => _load(triggerPush: true),
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.only(bottom: 6),
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('all', 'All (${_entries.length})'),
                  const SizedBox(width: 8),
                  _chip(
                    'stock',
                    'Low Stock (${_entries.where((e) => e.category == 'stock').length})',
                  ),
                  const SizedBox(width: 8),
                  _chip(
                    'expiry',
                    'Expiry (${_entries.where((e) => e.category == 'expiry').length})',
                  ),
                  const SizedBox(width: 8),
                  _chip(
                    'system',
                    'System (${_entries.where((e) => e.category == 'system').length})',
                  ),
                ],
              ),
            ),
          ),
          if (unreadCount > 0 && !_loading)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  '$unreadCount unread',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _ink,
                  ),
                ),
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                ? const PosEmptyState(
                    icon: Icons.notifications_none_rounded,
                    title: 'No notifications right now',
                    message: 'Refresh to check for new alerts.',
                  )
                : RefreshIndicator(
                    onRefresh: () => _load(triggerPush: true),
                    child: ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 24),
                      itemCount: visible.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (_, i) => _card(visible[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String key, String label) => PosFilterChip(
    label: label,
    selected: _filter == key,
    onTap: () => setState(() => _filter = key),
  );

  Widget _card(_NotifEntry n) {
    final read = _readIds.contains(n.id);
    final IconData icon;
    final Color circleBg;
    if (n.category == 'expiry') {
      icon = Icons.event_busy_outlined;
      circleBg = n.isCritical ? _pCoral : _pYellow;
    } else if (n.category == 'stock') {
      icon = Icons.inventory_2_outlined;
      circleBg = n.isCritical ? _pCoral : _pYellow;
    } else {
      icon = Icons.notifications_none_rounded;
      circleBg = _pBlue;
    }

    final time = n.time?.toLocal();
    return DecoratedBox(
      decoration: PosSectionPage.panel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _markRead(n.id),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: circleBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: n.isCritical
                        ? const Color(0xffbb303e)
                        : n.category == 'system'
                        ? PosSectionPage.blue
                        : const Color(0xff995308),
                    size: 21,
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
                              n.title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: read
                                    ? FontWeight.w600
                                    : FontWeight.w800,
                                color: _ink,
                              ),
                            ),
                          ),
                          if (!read)
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: PosSectionPage.blue,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                      if (n.body.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          n.body,
                          style: const TextStyle(fontSize: 12.5, color: _muted),
                        ),
                      ],
                      if (time != null) ...[
                        const SizedBox(height: 7),
                        Text(
                          '${MaterialLocalizations.of(context).formatShortDate(time)} · ${TimeOfDay.fromDateTime(time).format(context)}',
                          style: const TextStyle(fontSize: 11.5, color: _muted),
                        ),
                      ],
                    ],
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
