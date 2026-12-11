import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subway/data/alarm.dart';
import 'package:subway/data/app_preferences.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/main.dart';

class FakeAlarm implements AlarmBackend {
  final List<String> log = <String>[];

  /// 휴대폰이 무음·진동 모드인 척
  bool muted = false;

  @override
  Future<AlarmResult> play(
    AlarmSound? sound,
    double volume, {
    required bool vibrate,
    required bool loop,
  }) async {
    log.add('${sound?.name} ${volume.toStringAsFixed(1)} $vibrate $loop');
    return muted ? AlarmResult.muted : AlarmResult.playing;
  }

  @override
  Future<void> stop() async => log.add('stop');
}

void main() {
  late FakeAlarm alarm;

  setUp(() {
    SeoulRealtimeService.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{
      'alarmSound': 'buzzer',
      'alarmVolume': 0.5,
      'alertStops': 5, // 예전 버전에서 고른 값
    });
    final before = Alarm.backend;
    Alarm.backend = alarm = FakeAlarm();
    addTearDown(() => Alarm.backend = before);
  });

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('the alarm keeps ringing until it is stopped', (tester) async {
    await mount(tester);
    await tap(tester, find.byKey(const Key('choose-destination')));
    await tester.enterText(find.byKey(const Key('station-search')), '대방');
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const ValueKey('station-대방')));
    await tap(tester, find.text('열차 확인하기'));
    await tap(tester, find.text('탑승했어요'));
    // 신도림 → 대방은 3정거장. 예전의 5는 3정거장 전으로 맞춰져 바로 울린다.
    expect(alarm.log.last, 'buzzer 0.5 true true');
    expect(Alarm.ringing.value, isTrue);
    // 다른 탭에 있어도 끌 수 있다.
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('stop-alarm')));
    await tester.pumpAndSettle();
    expect(alarm.log.last, 'stop');
    expect(find.byKey(const Key('stop-alarm')), findsNothing);
    // 도착하면 다시 울리고, '하차했어요' 를 누르면 멈춘다.
    await tester.tap(find.text('승강장'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('현재 역 수정'));
    await tap(tester, find.byKey(const ValueKey('station-대방')));
    expect(alarm.log.last, 'buzzer 0.5 true true');
    await tap(tester, find.text('하차했어요'));
    expect(Alarm.ringing.value, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an ignored alarm stops after ten seconds unless kept on', (
    tester,
  ) async {
    final prefs = AppPreferences();
    await Alarm.start(prefs);
    expect(Alarm.ringing.value, isTrue);
    await tester.pump(const Duration(seconds: 9));
    expect(Alarm.ringing.value, isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(Alarm.ringing.value, isFalse);
    // '알람 계속 울리기' 를 켜면 끌 때까지 울린다.
    prefs.alarmKeep = true;
    await Alarm.start(prefs);
    await tester.pump(const Duration(minutes: 10));
    expect(Alarm.ringing.value, isTrue);
    await Alarm.stop();
    expect(Alarm.ringing.value, isFalse);
    // 소리를 꺼도 진동은 울리고, 둘 다 끄면 울리지 않는다.
    prefs.sound = false;
    alarm.log.clear();
    await Alarm.start(prefs);
    expect(alarm.log.last, 'null 0.8 true true');
    // 크기가 0 이어도 마찬가지로 진동만 울린다.
    prefs
      ..sound = true
      ..alarmVolume = 0;
    await Alarm.start(prefs);
    expect(alarm.log.last, 'null 0.0 true true');
    prefs.vibration = false;
    expect(await Alarm.start(prefs), isFalse);
    await Alarm.stop();
    prefs.dispose();
  });

  testWidgets('a muted phone still counts as ringing', (tester) async {
    final prefs = AppPreferences();
    alarm.muted = true;
    expect(await Alarm.start(prefs), isTrue); // 진동이 울리고 있다
    expect(Alarm.ringing.value, isTrue);
    await Alarm.stop();
  });

  testWidgets('settings offer three timings, sounds and a volume', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    for (final n in <int>[1, 2, 3]) {
      expect(find.byKey(ValueKey('alert-stops-$n')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('alert-stops-4')), findsNothing);
    // 고르면 바로 들려주고 저장한다.
    alarm.log.clear();
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('alarm-watch')),
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tap(tester, find.byKey(const ValueKey('alarm-watch')));
    expect(alarm.log, contains('watch 0.5 false false'));
    expect(Alarm.ringing.value, isFalse); // 들어보기는 알람이 아니다
    // 휴대폰이 무음이면 미리듣기가 왜 안 들리는지 알려준다.
    alarm.muted = true;
    await tap(tester, find.byKey(const ValueKey('alarm-digital')));
    expect(find.textContaining('무음·진동 모드예요'), findsOneWidget);
    alarm.muted = false;
    await tap(tester, find.byKey(const ValueKey('alarm-watch')));
    final keep = find.byKey(const Key('alarm-keep'));
    await tester.dragUntilVisible(
      keep,
      find.byType(ListView),
      const Offset(0, -150),
    );
    expect(find.text('사용자가 직접 알람을 해제해야 꺼져요.'), findsOneWidget);
    await tap(tester, keep);
    final slider = find.byKey(const Key('alarm-volume'));
    await tester.dragUntilVisible(
      slider,
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    await tester.drag(slider, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(find.text('100%'), findsOneWidget);
    expect(alarm.log, contains('watch 1.0 false false'));
    final storage = await SharedPreferences.getInstance();
    // 0 까지 내릴 수 있고, 그래도 '소리' 는 켜진 채로 남는다.
    alarm.log.clear();
    await tester.drag(slider, const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(alarm.log.where((l) => l != 'stop'), isEmpty);
    expect(storage.getDouble('alarmVolume'), 0);
    expect(storage.getBool('sound') ?? true, isTrue);
    await tester.drag(slider, const Offset(600, 0));
    await tester.pumpAndSettle();
    expect(storage.getString('alarmSound'), 'watch');
    expect(storage.getDouble('alarmVolume'), 1.0);
    expect(storage.getBool('alarmKeep'), isTrue);
    expect(find.text('즐겨찾기', skipOffstage: false), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(tester.takeException(), isNull);
  });

  test('every alarm sound has a file', () {
    for (final sound in AlarmSound.values) {
      expect(File('assets/${sound.asset}').lengthSync(), greaterThan(100000));
    }
  });
}
