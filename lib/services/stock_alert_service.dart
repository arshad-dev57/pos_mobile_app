import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../core/database/local_db.dart';
import '../core/database/master_sqlite_db.dart';
import '../core/storage/auth_store.dart';

const String _kStockAlertTaskName = 'bison_stock_expiry_alert_task';
const String _kStockAlertUniqueName = 'bison_stock_expiry_periodic';

/// Top-level background entry point for Workmanager.
/// Runs even when the app is closed or after device reboot.
@pragma('vm:entry-point')
void stockAlertCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await StockAlertService.instance.initNotificationsOnly();
      await StockAlertService.instance.checkAndNotify(fromBackground: true);
    } catch (err) {
      debugPrint('[StockAlertWorker] failed: $err');
    }
    return true;
  });
}

class StockAlertItem {
  final String id;
  final String productId;
  final String productName;
  final String type; // 'low_stock' | 'out_of_stock' | 'expired' | 'near_expiry'
  final String title;
  final String body;
  final DateTime detectedAt;

  const StockAlertItem({
    required this.id,
    required this.productId,
    required this.productName,
    required this.type,
    required this.title,
    required this.body,
    required this.detectedAt,
  });
}

class StockAlertService {
  StockAlertService._();
  static final StockAlertService instance = StockAlertService._();

  static const String _channelId = 'stock_expiry_alerts';
  static const String _channelName = 'Stock & Expiry Alerts';
  static const String _channelDesc =
      'Notifications when products reach minimum stock or expire';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _notificationsInitialized = false;
  bool _workerInitialized = false;

  Future<void> initialize() async {
    await initNotificationsOnly();
    await _initBackgroundWorker();
  }

  Future<void> initNotificationsOnly() async {
    if (_notificationsInitialized) return;
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _notificationsInitialized = true;
      return;
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    const settings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
    );

    try {
      await _notifications.initialize(settings: settings);

      if (Platform.isAndroid) {
        final androidPlugin =
            _notifications.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.createNotificationChannel(
          const AndroidNotificationChannel(
            _channelId,
            _channelName,
            description: _channelDesc,
            importance: Importance.high,
          ),
        );
      }
      _notificationsInitialized = true;
    } catch (err) {
      debugPrint('[StockAlertService] notifications init skipped: $err');
    }
  }

  Future<void> _initBackgroundWorker() async {
    if (_workerInitialized) return;
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    try {
      await Workmanager().initialize(stockAlertCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        _kStockAlertUniqueName,
        _kStockAlertTaskName,
        frequency: const Duration(minutes: 15),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        constraints: Constraints(
          networkType: NetworkType.notRequired,
          requiresBatteryNotLow: false,
        ),
      );
      _workerInitialized = true;
    } catch (err) {
      debugPrint('[StockAlertService] Workmanager init failed: $err');
    }
  }

  /// Returns all current low-stock, out-of-stock, expired, and near-expiry alerts
  /// for the active company without duplicating logic.
  Future<List<StockAlertItem>> getActiveAlerts() async {
    final session = await AuthStore.instance.readSession();
    final companyId = (session?.activeCompanyId ?? '').trim();
    if (companyId.isEmpty) return const [];

    await LocalDb.instance.initialize();
    await LocalDb.instance.setCompanyScope(companyId);
    await MasterSqliteDb.instance.switchCompany(companyId);

    var products = await MasterSqliteDb.instance.getProducts();
    if (products.isEmpty) {
      products = await LocalDb.instance.getProductsCache();
    }
    if (products.isEmpty) return const [];

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final alerts = <StockAlertItem>[];

    for (final p in products) {
      final id = (p['id'] ?? p['_id'] ?? '').toString().trim();
      final name = (p['name'] ?? 'Product').toString().trim();
      if (id.isEmpty || name.isEmpty) continue;

      final trackStock =
          p['trackStock'] != false && p['trackInventory'] != false;
      final stock = _toDouble(p['stockQuantity'] ?? p['quantity'] ?? 0);
      final minStock = _toDouble(p['minStock'] ?? p['minimumStock'] ?? 0);

      if (trackStock && minStock > 0 && stock <= minStock) {
        final isOut = stock <= 0;
        alerts.add(StockAlertItem(
          id: 'stock_alert_${companyId}_${id}_low',
          productId: id,
          productName: name,
          type: isOut ? 'out_of_stock' : 'low_stock',
          title: isOut ? 'Out of Stock: $name' : 'Low Stock Alert: $name',
          body: isOut
              ? 'Stock reached 0 (Minimum: ${_fmt(minStock)})'
              : 'Stock is ${_fmt(stock)} (Minimum: ${_fmt(minStock)})',
          detectedAt: now,
        ));
      }

      final rawExp = (p['expiryDate'] ?? '').toString().trim();
      if (rawExp.isNotEmpty) {
        final parsed = DateTime.tryParse(rawExp);
        if (parsed != null) {
          final expDay = DateTime(parsed.year, parsed.month, parsed.day);
          final diffDays = expDay.difference(today).inDays;
          if (diffDays <= 7) {
            final isExpired = diffDays <= 0;
            final typeKey = isExpired ? 'expired' : 'near_expiry';
            final dateStr =
                '${expDay.year}-${expDay.month.toString().padLeft(2, '0')}-${expDay.day.toString().padLeft(2, '0')}';
            alerts.add(StockAlertItem(
              id: 'stock_alert_${companyId}_${id}_$typeKey',
              productId: id,
              productName: name,
              type: typeKey,
              title: isExpired
                  ? 'Expired Product: $name'
                  : 'Expiring Soon: $name',
              body: isExpired
                  ? 'Expired on $dateStr'
                  : 'Expires in $diffDays day(s) on $dateStr',
              detectedAt: now,
            ));
          }
        }
      }
    }

    return alerts;
  }

  /// Checks local company products for minimum stock and expiry thresholds
  /// and fires OS notifications for any newly-triggered alerts.
  Future<void> checkAndNotify({bool fromBackground = false}) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;
    await initNotificationsOnly();

    final alerts = await getActiveAlerts();
    if (alerts.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final cooldownMs = const Duration(hours: 12).inMilliseconds;

    for (final a in alerts) {
      if (_shouldNotify(prefs, a.id, nowMs, cooldownMs)) {
        await _showNotification(
          id: a.id.hashCode & 0x7fffffff,
          title: a.title,
          body: a.body,
        );
        await prefs.setInt(a.id, nowMs);
      }
    }
  }

  bool _shouldNotify(
      SharedPreferences prefs, String key, int nowMs, int cooldownMs) {
    final last = prefs.getInt(key);
    if (last == null) return true;
    return (nowMs - last) >= cooldownMs;
  }

  Future<void> _showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_notificationsInitialized) return;
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );
    const details = NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
    );
    try {
      await _notifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (err) {
      debugPrint('[StockAlertService] show notification failed: $err');
    }
  }

  double _toDouble(dynamic v) {
    if (v is num) return v.toDouble();
    return double.tryParse('${v ?? ''}') ?? 0;
  }

  String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}
