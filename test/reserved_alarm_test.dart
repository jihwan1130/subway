import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/train_arrivals.dart';
import 'package:subway/main.dart';
import 'package:subway/screens/consumer_home.dart';

void main() {
  late List<MethodCall> calls;
  late DateTime clock;
  late bool exact;
  late bool alarmKit;

  /// OS 에 지금 맡겨져 있는 알람: 번호 → 시각(UTC)
  late Map<int, DateTime> pending;
  late Map<String, DateTime> system;

  setUp(() {
    SeoulRealtimeService.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    calls = <MethodCall>[];
    pending = <int, DateTime>{};
    system = <String, DateTime>{};
    exact = true;
    alarmKit = false;
    // 플러그인은 실제 시계로 지난 시각을 거르므로 먼 미래를 쓴다.
    clock = DateTime(2090, 12, 11, 9);
    journeyNow = () => clock;
  });
  tearDown(() => journeyNow = DateTime.now);

  void fake(WidgetTester tester) {
    defaultTargetPlatform == TargetPlatform.iOS
        ? IOSFlutterLocalNotificationsPlugin.registerWith()
        : AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger = tester.binding.defaultBinaryMessenger;
    void handle(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, handler);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    handle('dexterous.com/flutter/local_notifications', (call) async {
      calls.add(call);
      final args = call.arguments;
      switch (call.method) {
        case 'initialize':
          return true;
        case 'canScheduleExactNotifications':
          return exact;
        case 'requestExactAlarmsPermission':
          return exact = true;
        case 'zonedSchedule':
          pending[(args as Map)['id'] as int] = DateTime.parse(
            '${args['scheduledDateTime']}Z',
          );
        case 'cancel':
          pending.remove(args is Map ? args['id'] : args);
      }
      return null;
    });
    handle('dochak/alarmkit', (call) async {
      calls.add(call);
      if (call.method == 'cancel') {
        system.remove(call.arguments);
        return null;
      }
      if (!alarmKit) return false;
      final args = call.arguments as Map;
      system[args['kind'] as String] = DateTime.fromMillisecondsSinceEpoch(
        args['at'] as int,
      );
      return true;
    });
    handle('flutter.baseflow.com/permissions/methods', (call) async {
      if (call.method == 'checkPermissionStatus') return 1;
      if (call.method == 'requestPermissions') {
        return <int, int>{
          for (final p in (call.arguments as List).cast<int>()) p: 1,
        };
      }
      return null;
    });
    handle('dochak/awake', (_) async => null);
  }

  Future<void> start(WidgetTester tester, {String? train}) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), '서울역');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('station-서울역')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    if (train != null) {
      await tester.ensureVisible(find.text(train));
      await tester.pumpAndSettle();
      await tester.tap(find.text(train));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds ~/ 5; i++) {
      clock = clock.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
    }
  }

  void leave(WidgetTester tester) {
    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  Future<void> comeBack(WidgetTester tester) async {
    for (final state in <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  int count(String method) => calls.where((c) => c.method == method).length;

  void live(List<RealtimePosition> Function() positions) {
    TrainArrivals.fetch = (_) async => const <RealtimeArrival>[
      RealtimeArrival(
        lineName: '1001',
        directionLabel: '광운대행 - 영등포방면',
        destinationName: '광운대',
        message: '',
        secondsLeft: 60,
        trainNo: '1234',
      ),
    ];
    livePositions = (_) async => positions();
    addTearDown(() {
      TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals;
      livePositions = SeoulRealtimeService.fetchPositions;
    });
  }

  RealtimePosition at(String station, DateTime recorded) => RealtimePosition(
    trainNo: '1234',
    currentStationName: station,
    terminalStationName: '광운대',
    isUpDirection: true,
    statusLabel: '',
    isDeparted: false,
    recordedAt: recorded,
  );

  const android = TargetPlatformVariant(<TargetPlatform>{
    TargetPlatform.android,
  });
  const ios = TargetPlatformVariant(<TargetPlatform>{TargetPlatform.iOS});

  testWidgets('both alarms are left with the system and taken back', (
    tester,
  ) async {
    fake(tester);
    await start(tester);
    expect(pending.keys, unorderedEquals(<int>[20, 30]));
    expect(pending[20]!.isBefore(pending[30]!), isTrue);
    expect(pending[20]!.isAfter(clock.toUtc()), isTrue);
    final details =
        (calls.lastWhere((c) => c.method == 'zonedSchedule').arguments
                as Map)['platformSpecifics']
            as Map;
    expect(details['sound'], 'alarm_digital');
    // 시각이 그대로면 다시 맡기지 않는다.
    final before = count('zonedSchedule');
    await wait(tester, 60);
    expect(count('zonedSchedule'), before);
    // 앱이 살아 있으면 맡긴 시각이 되기 전에 앱이 알리고 거둔다.
    final arrival = pending[30]!;
    while (clock.toUtc().isBefore(arrival)) {
      await wait(tester, 5);
      for (final due in pending.values) {
        expect(due.isAfter(clock.toUtc()), isTrue);
      }
    }
    expect(pending, isEmpty);
    expect(tester.takeException(), isNull);
  }, variant: android);

  testWidgets('a late train keeps pushing the alarm back', (tester) async {
    fake(tester);
    final recorded = clock;
    live(() => <RealtimePosition>[at('신도림', recorded)]);
    await start(tester, train: '광운대 방면');
    final first = pending[30]!;
    for (var i = 0; i < 80; i++) {
      await wait(tester, 5);
      for (final due in pending.values) {
        expect(due.difference(clock.toUtc()).inSeconds, greaterThan(5));
      }
    }
    expect(pending[30]!.isAfter(first), isTrue);
  }, variant: android);

  testWidgets('a frozen position falls back to time and still alerts', (
    tester,
  ) async {
    fake(tester);
    var station = '신도림';
    var recorded = clock;
    live(() => <RealtimePosition>[at(station, recorded)]);
    await start(tester, train: '광운대 방면');
    await wait(tester, 120);
    station = '영등포';
    recorded = clock;
    await wait(tester, 30);
    expect(find.textContaining('실시간 갱신 중'), findsOneWidget);
    // 서버는 계속 답하지만 위치가 바뀌지 않는다.
    await wait(tester, 400);
    expect(find.textContaining('열차 위치가 멈춰 있어요'), findsWidgets);
    await wait(tester, 1200);
    expect(
      calls.where((c) => c.method == 'show').map((c) {
        return (c.arguments as Map)['title'];
      }),
      contains('서울역에 도착했어요'),
    );
    // 위치가 다시 움직이면 실시간으로 돌아온다.
    station = '용산';
    recorded = clock;
    await wait(tester, 30);
    expect(find.textContaining('열차 위치가 멈춰 있어요 ·'), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: android);

  testWidgets('without exact alarms it warns and can be allowed', (
    tester,
  ) async {
    exact = false;
    fake(tester);
    await start(tester);
    expect(pending, isNotEmpty); // 늦더라도 맡기기는 한다
    await tester.tap(find.byKey(const Key('exact-off')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('exact-off')), findsNothing);
    final last = calls.lastWhere((c) => c.method == 'zonedSchedule');
    expect('${last.arguments}', contains('alarmClock'));
  }, variant: android);

  testWidgets('an alarm left by a killed app can be turned off', (
    tester,
  ) async {
    final at = clock.add(const Duration(minutes: 5));
    SharedPreferences.setMockInitialValues(<String, Object>{
      'reservedAlarm': '서울역|${at.millisecondsSinceEpoch}',
    });
    fake(tester);
    pending[30] = at.toUtc();
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    expect(pending, isNotEmpty); // 앱을 켰다고 사라지지 않는다
    expect(find.text('서울역 하차 알람이 09:05에 울려요'), findsOneWidget);
    await tester.tap(find.byKey(const Key('leftover-alarm')));
    await tester.pumpAndSettle();
    expect(pending, isEmpty);
    expect(find.byKey(const Key('leftover-alarm')), findsNothing);
  }, variant: android);

  testWidgets('iPhone: leaving the app hands over the exact time', (
    tester,
  ) async {
    fake(tester);
    await start(tester);
    final inApp = pending[30]!;
    leave(tester);
    await tester.pump();
    await tester.pump();
    // 나가 있으면 이 알람뿐이라 늦추지 않는다.
    expect(inApp.difference(pending[30]!).inSeconds, 20);
    // 앱이 멈춘 사이 도착 시각이 지나고, OS 가 이미 울렸다.
    clock = clock.add(const Duration(hours: 1));
    calls.clear();
    await comeBack(tester);
    expect(count('show'), 0); // 또 울리지 않는다
    expect(find.text('여기서 내리면 돼요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  }, variant: ios);

  testWidgets('iPhone: a timer that wakes first does not ring again', (
    tester,
  ) async {
    fake(tester);
    await start(tester);
    leave(tester);
    await tester.pump();
    clock = clock.add(const Duration(hours: 1));
    calls.clear();
    await tester.pump(const Duration(seconds: 5)); // 복귀 신호보다 먼저
    await comeBack(tester);
    expect(count('show'), 0);
    expect(find.text('여기서 내리면 돼요'), findsOneWidget);
  }, variant: ios);

  testWidgets('iPhone: keep ringing uses the system alarm or repeats', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'alarmKeep': true});
    fake(tester);
    await start(tester);
    // iOS 25 이하: 10초 간격으로 여러 번
    expect(pending.keys, containsAll(<int>[30, 31, 35]));
    expect(pending[31]!.difference(pending[30]!).inSeconds, 10);
    expect(system, isEmpty);
  }, variant: ios);

  testWidgets('iPhone: iOS 26 alarms replace the notifications', (
    tester,
  ) async {
    alarmKit = true;
    SharedPreferences.setMockInitialValues(<String, Object>{'alarmKeep': true});
    fake(tester);
    await start(tester);
    expect(system.keys, unorderedEquals(<String>['early', 'arrival']));
    expect(pending, isEmpty);
  }, variant: ios);
}
