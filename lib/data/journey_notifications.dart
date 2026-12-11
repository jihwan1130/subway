import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';

import 'app_preferences.dart';
import 'seoul_subway.dart';
import 'stay_awake.dart';

/// 앱 안 배너와 기기 알림이 함께 쓰는 문구.
/// [transferTo] 는 갈아탈 호선 + 조사 (예: '5호선으로'). 마지막 구간이면 null.
String journeyAlertTitle(
  String destination, {
  required bool arrived,
  required int stopsLeft,
  String? transferTo,
}) {
  if (transferTo != null) {
    if (arrived) return '${stationLabel(destination)}이에요. $transferTo 갈아타세요';
    if (stopsLeft <= 1) return '다음 역($destination)에서 $transferTo 갈아타세요';
    return '환승역($destination)까지 $stopsLeft정거장 남았어요';
  }
  if (arrived) return '${stationLabel(destination)}에 도착했어요';
  if (stopsLeft <= 1) return '다음 역($destination)에서 하차해야해요';
  return '${stationLabel(destination)}까지 $stopsLeft정거장 남았어요';
}

/// Delivery only: permission requests originate from explicit UI actions.
/// Polling is owned by the journey screen; on Android the ongoing notification
/// (a foreground service) keeps the app running while other apps are in front.
class JourneyNotifications {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  bool allowed = false;
  bool supported = false;
  String? lastError;

  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<void> initialize() async {
    supported = kIsWeb || _mobile;
    if (!supported) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_train'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
          web: WebInitializationSettings(),
        ),
      );
      _initialized = true;
      await refreshPermission();
    } catch (_) {
      supported = false;
    }
  }

  Future<void> refreshPermission() async {
    if (!_initialized) return;
    try {
      if (kIsWeb) {
        allowed =
            _plugin
                .resolvePlatformSpecificImplementation<
                  WebFlutterLocalNotificationsPlugin
                >()
                ?.permissionStatus ==
            WebNotificationPermission.granted;
      } else if (_mobile) {
        allowed = await Permission.notification.isGranted;
      }
    } catch (_) {
      allowed = false;
    }
  }

  Future<bool> requestPermission() async {
    if (!_initialized) return false;
    try {
      if (kIsWeb) {
        allowed =
            await _plugin
                .resolvePlatformSpecificImplementation<
                  WebFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission() ??
            false;
      } else if (_mobile) {
        allowed = (await Permission.notification.request()).isGranted;
      }
    } catch (_) {
      allowed = false;
    }
    return allowed;
  }

  Future<bool> openSettings() async {
    if (!_mobile) return false;
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  /// 여정 중 계속 떠 있는 알림의 번호 (1·2 는 하차 알림)
  static const int _ongoingId = 10;
  static const NotificationDetails _ongoingDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'journey',
      '여정 진행 중',
      channelDescription: '내릴 역까지 남은 정거장을 보여드려요',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
    ),
  );
  bool _ongoing = false;
  String? _ongoingText;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;

  /// '서울역까지 7정거장' 을 띄워 둔다. 이게 떠 있는 동안에는 다른 앱을 보거나
  /// 화면을 꺼도 안드로이드가 앱을 멈추지 않아 하차 알림이 제때 온다.
  Future<void> keepOngoing(String title, String body) async {
    if (!_initialized) return;
    final android = _android;
    if (android == null) return;
    final text = '$title|$body';
    if (_ongoing && text == _ongoingText) return;
    _ongoingText = text;
    try {
      if (_ongoing) {
        // 이미 떠 있으면 글자만 바꾼다 (뒤에서는 서비스를 새로 시작할 수 없다).
        await _plugin.show(
          id: _ongoingId,
          title: title,
          body: body,
          notificationDetails: _ongoingDetails,
        );
      } else {
        _ongoing = true;
        await android.startForegroundService(
          id: _ongoingId,
          title: title,
          body: body,
          notificationDetails: _ongoingDetails.android,
          startType: AndroidServiceStartType.startNotSticky,
          foregroundServiceTypes: <AndroidServiceForegroundType>{
            AndroidServiceForegroundType.foregroundServiceTypeDataSync,
          },
        );
        await StayAwake.hold();
      }
    } catch (_) {
      _ongoing = false;
    }
  }

  Future<void> stopOngoing() async {
    if (!_ongoing) return;
    _ongoing = false;
    _ongoingText = null;
    try {
      await _android?.stopForegroundService();
    } catch (_) {}
    await StayAwake.release();
  }

  Future<void> show(
    String destination,
    AppPreferences preferences, {
    bool arrived = false,
    int stopsLeft = 1,
    String? transferTo,
    bool alarmRinging = false,
  }) async {
    if (!preferences.alerts || !allowed || !_initialized) return;
    final sound = preferences.audible;
    final title = journeyAlertTitle(
      destination,
      arrived: arrived,
      stopsLeft: stopsLeft,
      transferTo: transferTo,
    );
    try {
      final logo = await rootBundle.load('assets/subway.png');
      await _plugin.show(
        id: arrived ? 2 : 1,
        title: title,
        body: '현재 역을 확인해주세요.',
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            // 알람이 따로 울리면 기기 알림은 소리·진동 없이 띄우기만 한다.
            alarmRinging
                ? 'alighting_silent'
                : 'alighting_${sound}_${preferences.vibration}',
            alarmRinging ? '하차 알림 (알람과 함께)' : '하차 알림',
            channelDescription: '도착역 한 정거장 전과 도착 시 알려드려요',
            importance: Importance.high,
            priority: Priority.high,
            playSound: sound && !alarmRinging,
            enableVibration: preferences.vibration && !alarmRinging,
            actions: <AndroidNotificationAction>[
              if (alarmRinging)
                // 앱을 앞으로 가져오고, 앱은 돌아오면 알람을 끈다.
                const AndroidNotificationAction(
                  'stop-alarm',
                  '알람 끄기',
                  showsUserInterface: true,
                  cancelNotification: true,
                ),
            ],
            largeIcon: ByteArrayAndroidBitmap(logo.buffer.asUint8List()),
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: sound && !alarmRinging,
          ),
          web: WebNotificationDetails(
            iconUrl: Uri.base.resolve('assets/assets/subway.png'),
            isSilent: !sound || alarmRinging,
          ),
        ),
      );
      lastError = null;
    } catch (_) {
      lastError = '기기 알림을 보내지 못했어요. 앱 화면에서 현재 역을 확인해주세요.';
    }
  }
}
