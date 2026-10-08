import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../domain/entities/download.dart';

/// Keeps the app alive while downloads run (Android foreground service) and
/// reports progress/completion through notifications.
///
/// The foreground service notification doubles as the progress indicator
/// (updated via [FlutterForegroundTask.updateService]); completion and
/// failure toasts are posted with flutter_local_notifications once the
/// service has stopped.
abstract final class DownloadBackground {
  static const _serviceChannelId = 'downloads_service';
  static const _serviceChannelName = 'Download service';
  static const _resultChannelId = 'downloads_result';
  static const _resultChannelName = 'Download results';
  static const _serviceId = 4711;
  static const _resultNotificationId = 4712;

  /// Minimum interval between progress IPC calls to the foreground service.
  /// Progress emits arrive ~7×/sec per active download; without throttling
  /// the service notification channel would see dozens of updates a second.
  static const _minUpdateInterval = Duration(milliseconds: 900);

  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  static bool _notificationsInitialized = false;
  static bool _taskOptionsInitialized = false;
  static bool _serviceRunning = false;

  static DateTime _lastUpdateAt = DateTime.fromMillisecondsSinceEpoch(0);
  static String? _lastUpdateText;
  static String? _pendingText;
  static Timer? _trailingTimer;

  /// Initializes notification channels and requests the Android 13+
  /// notification permission. Safe to call multiple times.
  static Future<void> ensureInitialized() async {
    if (_notificationsInitialized) return;
    _notificationsInitialized = true;
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _notifications.initialize(settings: settings);
      await _notifications
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (e) {
      debugPrint('[DownloadBackground] init failed: $e');
    }
  }

  static bool _isActiveStatus(DownloadStatus status) =>
      status == DownloadStatus.pending ||
      status == DownloadStatus.downloading ||
      status == DownloadStatus.merging;

  /// Mirrors the current download state into the OS: runs the foreground
  /// service while any download is active and updates its notification.
  /// Progress updates are throttled; start/stop transitions always apply
  /// immediately.
  static Future<void> sync(List<DownloadItem> items) async {
    if (!Platform.isAndroid) return;
    final active = items.where((i) => _isActiveStatus(i.status)).toList();

    if (active.isEmpty) {
      _cancelPending();
      await _stopForegroundService();
      return;
    }

    final running = await _ensureForegroundService();
    if (!running) return;

    final total = active.fold<double>(0, (sum, i) => sum + i.progress);
    final percent = ((total / active.length) * 100).round();
    final merging = active.where((i) => i.status == DownloadStatus.merging);
    final downloading = active.where(
      (i) => i.status == DownloadStatus.downloading,
    );
    final queued = active.where((i) => i.status == DownloadStatus.pending);

    final parts = <String>[
      if (downloading.isNotEmpty) '${downloading.length} downloading',
      if (merging.isNotEmpty) '${merging.length} merging',
      if (queued.isNotEmpty) '${queued.length} queued',
    ];

    final text = 'Downloading $percent%';
    final body = 'SafiTube: ${parts.join(', ')} · ${active.length} item(s)';
    if (identical(text, _lastUpdateText) || text == _lastUpdateText) {
      return;
    }

    final since = DateTime.now().difference(_lastUpdateAt);
    if (since < _minUpdateInterval) {
      _pendingText = text;
      _pendingBody = body;
      _trailingTimer ??= Timer(_minUpdateInterval - since, _flushPending);
      return;
    }

    await _updateService(text, body);
  }

  static String? _pendingBody;

  static Future<void> _flushPending() async {
    _trailingTimer = null;
    final text = _pendingText;
    final body = _pendingBody;
    _pendingText = null;
    _pendingBody = null;
    if (text == null) return;
    await _updateService(text, body ?? '');
  }

  static void _cancelPending() {
    _trailingTimer?.cancel();
    _trailingTimer = null;
    _pendingText = null;
    _pendingBody = null;
  }

  static Future<void> _updateService(String title, String text) async {
    _lastUpdateAt = DateTime.now();
    _lastUpdateText = title;
    try {
      await FlutterForegroundTask.updateService(
        notificationTitle: title,
        notificationText: text,
      );
    } catch (e) {
      debugPrint('[DownloadBackground] updateService failed: $e');
    }
  }

  /// Posts a one-shot completion/failure notification. Only called when the
  /// app is in the background so the foreground notification stays clean.
  static Future<void> notifyResult({
    required String title,
    required String body,
    required bool success,
  }) async {
    if (!Platform.isAndroid) return;
    await ensureInitialized();
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          _resultChannelId,
          _resultChannelName,
          channelDescription: 'Download completion and failures',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
          category: AndroidNotificationCategory.status,
          autoCancel: true,
        ),
      );
      await _notifications.show(
        id: _resultNotificationId,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('[DownloadBackground] notify failed: $e');
    }
  }

  static Future<bool> _ensureForegroundService() async {
    if (_serviceRunning) return true;
    try {
      if (!_taskOptionsInitialized) {
        _taskOptionsInitialized = true;
        FlutterForegroundTask.init(
          androidNotificationOptions: AndroidNotificationOptions(
            channelId: _serviceChannelId,
            channelName: _serviceChannelName,
            channelDescription: 'Keeps SafiTube downloads running',
            channelImportance: NotificationChannelImportance.LOW,
            priority: NotificationPriority.LOW,
            onlyAlertOnce: true,
            showBadge: false,
          ),
          iosNotificationOptions: const IOSNotificationOptions(
            showNotification: false,
            playSound: false,
          ),
          foregroundTaskOptions: ForegroundTaskOptions(
            eventAction: ForegroundTaskEventAction.nothing(),
            allowWakeLock: true,
            autoRunOnBoot: false,
          ),
        );
      }
      final result = await FlutterForegroundTask.startService(
        serviceId: _serviceId,
        serviceTypes: [ForegroundServiceTypes.dataSync],
        notificationTitle: 'Downloading…',
        notificationText: 'SafiTube is downloading in the background',
      );
      _serviceRunning = result is ServiceRequestSuccess;
    } catch (e) {
      debugPrint('[DownloadBackground] startService failed: $e');
      _serviceRunning = false;
    }
    return _serviceRunning;
  }

  static Future<void> _stopForegroundService() async {
    if (!_serviceRunning) return;
    _serviceRunning = false;
    _lastUpdateText = null;
    try {
      await FlutterForegroundTask.stopService();
    } catch (e) {
      debugPrint('[DownloadBackground] stopService failed: $e');
    }
  }
}
