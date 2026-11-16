import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../utils/season_alerts.dart';

/// 폰 알림 보내는 곳 (테스트에서 가짜로 바꿔 끼움)
abstract interface class SeasonNotifier {
  /// 알림 권한 요청. 허용하면 true
  Future<bool> requestPermission();

  /// 예약된 알림을 모두 지우고 [alerts]로 다시 예약. 빈 목록이면 지우기만
  Future<void> replaceAll(List<SeasonAlert> alerts);

  /// 지금 바로 알림 하나 띄우기 (잘 뜨는지 확인용)
  Future<void> showNow(String title, String body);
}

/// 폰 자체 알림 (서버 없이 폰이 날짜에 맞춰 띄움).
/// flutter_local_notifications를 쓰는 코드는 이 파일에만 있음
class LocalSeasonNotifier implements SeasonNotifier {
  /// iOS는 예약 알림이 64개까지라 가까운 것부터 이만큼만 예약
  static const maxPending = 40;

  static const _testId = 9000;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'season_alerts',
      '제철 알림',
      channelDescription: '관심 식재료의 제철 시작과 끝을 알려 드려요',
    ),
    iOS: DarwinNotificationDetails(),
  );

  // 처음 쓸 때 만듦 (알림을 안 켜면 플러그인을 건드리지 않음)
  late final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // 권한은 "알림 켜기"를 눌렀을 때만 물어봄
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await _init();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        // Android 12 이하는 권한 창 없이 바로 허용이라 null이 올 수 있음
        return await android.requestNotificationsPermission() ?? true;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        return await ios.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }
      return false;
    } catch (error) {
      debugPrint('Failed to request notification permission: $error');
      return false;
    }
  }

  @override
  Future<void> replaceAll(List<SeasonAlert> alerts) async {
    try {
      await _init();
      await _plugin.cancelAll();
      // 제철은 한국 기준이라 한국 시간으로 예약
      final seoul = tz.getLocation('Asia/Seoul');
      final now = tz.TZDateTime.now(seoul);
      var id = 0;
      for (final alert in alerts) {
        if (id >= maxPending) break;
        final at = tz.TZDateTime(
          seoul,
          alert.at.year,
          alert.at.month,
          alert.at.day,
          alert.at.hour,
        );
        if (!at.isAfter(now)) continue;
        await _plugin.zonedSchedule(
          id: id++,
          title: alert.title,
          body: alert.body,
          scheduledDate: at,
          notificationDetails: _details,
          // 몇 분 늦어도 되는 알림이라 정확한 알람 권한 없이 예약
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (error) {
      debugPrint('Failed to schedule notifications: $error');
    }
  }

  @override
  Future<void> showNow(String title, String body) async {
    try {
      await _init();
      await _plugin.show(
        id: _testId,
        title: title,
        body: body,
        notificationDetails: _details,
      );
    } catch (error) {
      debugPrint('Failed to show notification: $error');
    }
  }
}
