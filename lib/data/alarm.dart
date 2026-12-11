import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'app_preferences.dart';

/// 알람을 울려 본 결과
enum AlarmResult {
  /// 소리나 진동이 나가고 있다.
  playing,

  /// 휴대폰이 무음·진동 모드라 소리는 내지 않았다 (진동만).
  muted,

  failed,
}

/// 실제로 소리를 내는 곳. 테스트에서 바꿔 끼운다.
abstract class AlarmBackend {
  Future<AlarmResult> play(
    AlarmSound? sound,
    double volume, {
    required bool vibrate,
    required bool loop,
  });
  Future<void> stop();
}

/// 하차 알람. 10초 동안, 또는 '알람 계속 울리기' 를 켰으면 끌 때까지 반복해서 울린다.
///
/// 소리가 날지와 얼마나 클지는 휴대폰 설정(무음·진동 모드, 음량)을 따르고,
/// 앱은 진동을 맡는다. 기기 알림음은 한 번만 울리므로 따로 쓰지 않는다.
class Alarm {
  Alarm._();

  static AlarmBackend backend = _DeviceAlarm();

  /// '알람 계속 울리기' 를 켜지 않았으면 이만큼만 울리고 멈춘다.
  static const Duration limit = Duration(seconds: 10);
  static const Duration _previewLength = Duration(seconds: 4);

  /// 지금 하차 알람이 울리는 중인지 (들어보기는 제외)
  static final ValueNotifier<bool> ringing = ValueNotifier<bool>(false);
  static Timer? _timer;

  /// 설정대로 울린다. 소리도 진동도 꺼 두었거나 실패하면 false.
  static Future<bool> start(AppPreferences preferences) async {
    if (!preferences.audible && !preferences.vibration) return false;
    await stop();
    final result = await backend.play(
      preferences.audible ? preferences.alarmSound : null,
      preferences.alarmVolume,
      vibrate: preferences.vibration,
      loop: true,
    );
    // 휴대폰은 무음이고 앱 진동도 꺼 두었으면 울리는 것이 없다.
    if (result == AlarmResult.failed ||
        (result == AlarmResult.muted && !preferences.vibration)) {
      return false;
    }
    ringing.value = true;
    if (!preferences.alarmKeep) _timer = Timer(limit, stop);
    return true;
  }

  /// 설정에서 고를 때 한 번 들려준다.
  static Future<AlarmResult> preview(AlarmSound sound, double volume) async {
    await stop();
    final result = await backend.play(
      sound,
      volume,
      vibrate: false,
      loop: false,
    );
    _timer = Timer(_previewLength, stop);
    return result;
  }

  static Future<void> stop() async {
    _timer?.cancel();
    _timer = null;
    ringing.value = false;
    await backend.stop();
  }
}

class _DeviceAlarm implements AlarmBackend {
  _DeviceAlarm() {
    if (_android) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'unplugged') await _onUnplugged();
      });
    }
  }

  static const MethodChannel _channel = MethodChannel('dochak/alarm');
  AudioPlayer? _player;
  Timer? _buzz;
  Future<AlarmResult> Function()? _again;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// 울리는 중에 이어폰이 빠지면 소리가 그대로 스피커로 나가므로 바로 멈추고,
  /// 이어폰이 없는 상태로 다시 정한다.
  Future<void> _onUnplugged() async {
    final again = _again;
    if (again == null) return;
    await _player?.stop();
    await Future<void>.delayed(const Duration(milliseconds: 700));
    if (identical(again, _again)) await again();
  }

  @override
  Future<AlarmResult> play(
    AlarmSound? sound,
    double volume, {
    required bool vibrate,
    required bool loop,
  }) {
    Future<AlarmResult> ring() =>
        _ring(sound, volume, vibrate: vibrate, loop: loop);
    _again = ring;
    return ring();
  }

  Future<AlarmResult> _ring(
    AlarmSound? sound,
    double volume, {
    required bool vibrate,
    required bool loop,
  }) async {
    var result = AlarmResult.failed;
    try {
      // 안드로이드에서 소리가 나갈 곳은 셋 중 하나:
      // 'earphones' = 이어폰으로만 (무음 모드여도 남에게 들리지 않으므로 낸다),
      // 'speaker' = 스피커, 'none' = 무음·진동 모드
      String? route;
      if (_android) {
        try {
          route = await _channel.invokeMethod<String>('begin', <String, Object>{
            'vibrate': vibrate,
          });
          if (vibrate) result = AlarmResult.playing;
        } catch (error) {
          debugPrint('알람 진동 설정 실패: $error');
        }
      } else if (vibrate && !kIsWeb) {
        // 아이폰은 반복 진동이 없어 1초마다 한 번씩 울린다.
        _buzz = Timer.periodic(
          const Duration(seconds: 1),
          (_) => HapticFeedback.vibrate(),
        );
        unawaited(HapticFeedback.vibrate());
        result = AlarmResult.playing;
      }
      if (sound != null && route == 'none') return AlarmResult.muted;
      if (sound != null) {
        final player = _player ??= AudioPlayer();
        await player.setAudioContext(
          AudioContext(
            android: AudioContextAndroid(
              usageType: route == 'earphones'
                  ? AndroidUsageType.media
                  : AndroidUsageType.notificationRingtone,
              contentType: AndroidContentType.sonification,
              audioFocus: AndroidAudioFocus.gainTransient,
              stayAwake: true,
            ),
            // 아이폰의 무음 스위치를 따른다.
            iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
          ),
        );
        await player.setReleaseMode(loop ? ReleaseMode.loop : ReleaseMode.stop);
        await player.play(AssetSource(sound.asset), volume: volume);
        result = AlarmResult.playing;
      }
    } catch (error) {
      // 소리를 못 내면 기기 알림음이 대신 울린다.
      debugPrint('알람음 재생 실패: $error');
    }
    return result;
  }

  @override
  Future<void> stop() async {
    if (_again == null) return;
    _again = null;
    _buzz?.cancel();
    _buzz = null;
    try {
      await _player?.stop();
    } catch (_) {}
    if (!_android) return;
    try {
      await _channel.invokeMethod<void>('end');
    } catch (_) {}
  }
}
