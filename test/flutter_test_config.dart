import 'dart:async';

import 'package:subway/data/alarm.dart';
import 'package:subway/data/app_preferences.dart';

/// 테스트에서는 소리를 내지 않는다.
class SilentAlarm implements AlarmBackend {
  @override
  Future<AlarmResult> play(
    AlarmSound? sound,
    double volume, {
    required bool vibrate,
    required bool loop,
  }) async => AlarmResult.failed;

  @override
  Future<void> stop() async {}
}

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Alarm.backend = SilentAlarm();
  await testMain();
}
