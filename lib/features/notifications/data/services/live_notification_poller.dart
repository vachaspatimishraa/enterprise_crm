import 'dart:async';

import 'package:dio/dio.dart';

import 'notification_alert_service.dart';

/// Polls `/notifications?unreadOnly=true` when the app is active and fires
/// OS-level sound + vibration + heads-up popups for newly arrived alerts.
class LiveNotificationPoller {
  static LiveNotificationPoller? active;

  final Dio dio;
  Timer? _timer;
  final Set<String> _seenIds = {};
  DateTime? _lastPoll;
  bool _busy = false;

  LiveNotificationPoller({required this.dio});

  void start() {
    if (_timer != null) return;
    NotificationAlertService.instance.init();
    _lastPoll = DateTime.now().toUtc();
    _timer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => _checkOnce(),
    );
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _checkOnce() async {
    if (_busy) return;
    _busy = true;
    try {
      final res = await dio.get<List<dynamic>>(
        '/notifications',
        queryParameters: {
          'unreadOnly': 'true',
          if (_lastPoll != null) 'since': _lastPoll!.toIso8601String(),
        },
      );
      final items = (res.data ?? const []).whereType<Map<String, dynamic>>();
      for (final item in items) {
        final id = (item['id'] ?? '').toString();
        if (id.isEmpty || _seenIds.contains(id)) continue;
        _seenIds.add(id);
        await NotificationAlertService.instance.show(
          id: id.hashCode & 0x7fffffff,
          title: (item['title'] ?? 'TVE CRM Alert').toString(),
          body: (item['body'] ?? '').toString(),
        );
      }
      _lastPoll = DateTime.now().toUtc();
    } catch (_) {
      // Quietly retry on next interval (e.g. unauthenticated or offline).
    } finally {
      _busy = false;
    }
  }
}
