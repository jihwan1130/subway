import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'app_preferences.dart';

enum ReservedKind {
  /// 내리기 1~3정거장 전
  early,

  /// 내릴 역 도착
  arrival,
}

/// OS 에 맡겨 둘 알람 하나
class ReservedAlert {
  const ReservedAlert(this.kind, this.at, this.title);

  final ReservedKind kind;
  final DateTime at;
  final String title;
}

/// 하차 알람을 예상 시각에 맞춰 OS 에 미리 맡겨 둔다.
///
/// 앱이 살아 있으면 위치를 확인할 때마다 시각을 고치고, 앱이 직접 알리면 취소한다.
/// 앱이 멈추거나 (아이폰에서 다른 앱을 볼 때) 종료되면 마지막으로 맡긴 시각에
/// OS 가 울린다. 인터넷이 없어도 울린다.
class ReservedAlarms {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  /// ios/Runner/ReservedAlarm.swift: iOS 26 이상의 시스템 알람
  static const MethodChannel _alarmKit = MethodChannel('dochak/alarmkit');

  /// 이보다 적게 달라진 시각은 다시 맡기지 않는다.
  static const Duration _moved = Duration(seconds: 15);
  static const String _storeKey = 'reservedAlarm';

  /// 아이폰 알림음은 반복되지 않아서, 끌 때까지 울리는 설정이면 10초마다 또 보낸다.
  static const int _iosRepeats = 6;
  static const Duration _iosGap = Duration(seconds: 10);

  List<ReservedAlert> _placed = const <ReservedAlert>[];
  String? _style;
  Future<void> _queue = Future<void>.value();

  /// 안드로이드가 정확한 시각의 알람을 허용했는지. 아니면 몇 분 늦을 수 있다.
  bool exact = true;

  /// 여정 중에 앱이 꺼져서 남아 있는 알람
  ({String station, DateTime at})? leftover;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _ios => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static int _id(ReservedKind kind, int repeat) =>
      (kind == ReservedKind.early ? 20 : 30) + repeat;

  Future<void> refreshExact() async {
    if (!_android) return;
    try {
      exact =
          await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.canScheduleExactNotifications() ??
          true;
    } catch (_) {
      exact = false;
    }
  }

  /// 안드로이드 설정의 '알람 및 리마인더' 화면을 연다.
  Future<void> requestExact() async {
    if (!_android) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestExactAlarmsPermission();
    } catch (_) {}
    await refreshExact();
  }

  /// 앱을 새로 켰을 때: 지난 여정의 알람이 남아 있으면 [leftover] 로 알려준다.
  Future<void> restore(DateTime now) async {
    try {
      final storage = await SharedPreferences.getInstance();
      final parts = storage.getString(_storeKey)?.split('|');
      final millis = parts?.length == 2 ? int.tryParse(parts![1]) : null;
      if (millis == null || _placed.isNotEmpty) return;
      final at = DateTime.fromMillisecondsSinceEpoch(millis);
      if (at.isAfter(now)) {
        leftover = (station: parts!.first, at: at);
      } else {
        await cancel(force: true);
      }
    } catch (_) {}
  }

  /// [now] 까지 이미 울렸을 알람
  Set<ReservedKind> firedBy(DateTime now) => <ReservedKind>{
    for (final alert in _placed)
      if (!alert.at.isAfter(now)) alert.kind,
  };

  /// [alerts] 대로 맡긴다. 전과 거의 같으면 아무것도 하지 않는다.
  Future<void> place(
    List<ReservedAlert> alerts,
    AppPreferences preferences, {
    required String station,
  }) {
    if (!_android && !_ios) return Future<void>.value();
    if (alerts.isEmpty) return cancel();
    final style = <Object>[
      preferences.audible,
      preferences.vibration,
      preferences.alarmKeep,
      preferences.alarmSound.name,
      exact,
    ].join('|');
    if (style == _style && _same(alerts)) return _queue;
    _style = style;
    _placed = alerts;
    leftover = null;
    return _enqueue(() async {
      // 기다리는 사이에 더 새로운 것이 들어왔으면 그것만 맡긴다.
      if (!identical(_placed, alerts)) return;
      await _clear();
      for (final alert in alerts) {
        await _schedule(alert, preferences);
      }
      final storage = await SharedPreferences.getInstance();
      await storage.setString(
        _storeKey,
        '$station|${alerts.last.at.millisecondsSinceEpoch}',
      );
    });
  }

  /// 맡긴 알람을 모두 거둔다. [force] 면 지난번 실행 때 맡긴 것도 거둔다.
  Future<void> cancel({bool force = false}) {
    if (!_android && !_ios) return Future<void>.value();
    if (_placed.isEmpty && !force) return _queue;
    _placed = const <ReservedAlert>[];
    _style = null;
    leftover = null;
    return _enqueue(() async {
      if (_placed.isNotEmpty) return;
      await _clear();
      final storage = await SharedPreferences.getInstance();
      await storage.remove(_storeKey);
    });
  }

  bool _same(List<ReservedAlert> next) {
    if (next.length != _placed.length) return false;
    for (var i = 0; i < next.length; i++) {
      final a = next[i];
      final b = _placed[i];
      if (a.kind != b.kind ||
          a.title != b.title ||
          a.at.difference(b.at).abs() >= _moved) {
        return false;
      }
    }
    return true;
  }

  /// 맡기기와 거두기가 뒤섞이지 않게 하나씩 한다.
  Future<void> _enqueue(Future<void> Function() job) =>
      _queue = _queue.then((_) async {
        try {
          await job();
        } catch (error) {
          debugPrint('예약 알람 실패: $error');
          // 다음 확인 때 다시 맡긴다. 권한이 방금 꺼졌을 수도 있다.
          _style = null;
          await refreshExact();
        }
      });

  Future<void> _clear() async {
    for (final kind in ReservedKind.values) {
      for (var i = 0; i < (_ios ? _iosRepeats : 1); i++) {
        await _plugin.cancel(id: _id(kind, i));
      }
      if (_ios) {
        try {
          await _alarmKit.invokeMethod<void>('cancel', kind.name);
        } catch (_) {}
      }
    }
  }

  Future<void> _schedule(ReservedAlert alert, AppPreferences prefs) async {
    final file = 'alarm_${prefs.alarmSound.name}';
    final keep = prefs.alarmKeep;
    // 아이폰 시스템 알람은 무음 모드에서도 끌 때까지 울린다. '알람 계속 울리기' 를
    // 켠 사람에게만 쓰고, 안 되면 (iOS 25 이하, 권한 거절) 알림으로 대신한다.
    if (_ios && keep && prefs.audible) {
      try {
        final ok = await _alarmKit.invokeMethod<bool>(
          'schedule',
          <String, Object>{
            'kind': alert.kind.name,
            'at': alert.at.millisecondsSinceEpoch,
            'title': alert.title,
            'sound': '$file.wav',
          },
        );
        if (ok == true) return;
      } catch (_) {}
    }
    final times = _ios && keep ? _iosRepeats : 1;
    for (var i = 0; i < times; i++) {
      await _plugin.zonedSchedule(
        id: _id(alert.kind, i),
        title: alert.title,
        body: '예상 시간으로 알려드려요. 현재 역을 확인해주세요.',
        scheduledDate: tz.TZDateTime.from(alert.at.add(_iosGap * i), tz.UTC),
        notificationDetails: _details(prefs, file),
        androidScheduleMode: exact
            ? AndroidScheduleMode.alarmClock
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  static NotificationDetails _details(
    AppPreferences prefs,
    String file,
  ) => NotificationDetails(
    android: AndroidNotificationDetails(
      // 채널의 소리와 진동은 만든 뒤에 바꿀 수 없어 조합마다 따로 둔다.
      'reserved_${prefs.audible ? file : 'mute'}_${prefs.vibration}',
      '예약 하차 알람 (${prefs.audible ? prefs.alarmSound.label : '소리 없음'}'
          '${prefs.vibration ? '' : ', 진동 없음'})',
      channelDescription: '앱이 꺼져도 예상 도착 시각에 알려드려요',
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
      playSound: prefs.audible,
      sound: prefs.audible ? RawResourceAndroidNotificationSound(file) : null,
      // 앱이 직접 울릴 때와 같이 휴대폰의 무음·진동 모드를 따른다.
      audioAttributesUsage: AudioAttributesUsage.notificationRingtone,
      enableVibration: prefs.vibration,
      vibrationPattern: prefs.vibration
          ? Int64List.fromList(<int>[
              0,
              for (var i = 0; i < 4; i++) ...<int>[600, 300, 600, 900],
            ])
          : null,
      // FLAG_INSISTENT: 알림을 확인할 때까지 소리와 진동을 되풀이한다.
      additionalFlags: prefs.alarmKeep ? Int32List.fromList(<int>[4]) : null,
      actions: const <AndroidNotificationAction>[
        AndroidNotificationAction(
          'stop-alarm',
          '알람 끄기',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentSound: prefs.audible,
      sound: prefs.audible ? '$file.wav' : null,
      interruptionLevel: InterruptionLevel.timeSensitive,
    ),
  );
}
