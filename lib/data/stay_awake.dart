import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 여정 중에는 화면이 꺼져도 위치 확인이 멈추지 않게 한다 (안드로이드).
/// 화면을 켜 두는 것은 아니다. MainActivity.kt 가 실제로 처리한다.
class StayAwake {
  StayAwake._();

  static const MethodChannel _channel = MethodChannel('dochak/awake');

  static Future<void> hold() => _call('hold');
  static Future<void> release() => _call('release');

  static Future<void> _call(String method) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>(method);
    } catch (_) {
      // 못 잡아도 화면이 켜진 동안에는 그대로 동작한다.
    }
  }
}
