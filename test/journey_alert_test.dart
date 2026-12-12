import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subway/data/boarding_direction.dart';
import 'package:subway/data/route_planner.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/data/station_names.dart';
import 'package:subway/data/train_arrivals.dart';
import 'package:subway/main.dart';
import 'package:subway/screens/consumer_home.dart';

void main() {
  late List<MethodCall> calls;
  late DateTime clock;

  setUp(() {
    SeoulRealtimeService.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    calls = <MethodCall>[];
    clock = DateTime(2090, 12, 11, 9); // 예약 알람은 실제 시계보다 뒤여야 한다
    journeyNow = () => clock;
  });
  tearDown(() => journeyNow = DateTime.now);

  /// 안드로이드 알림 플러그인 흉내: 권한은 허용, 부른 것은 [calls] 에 남긴다.
  void fakeAndroid(WidgetTester tester) {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger = tester.binding.defaultBinaryMessenger;
    void handle(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      messenger.setMockMethodCallHandler(channel, handler);
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }

    handle('dexterous.com/flutter/local_notifications', (call) async {
      calls.add(call);
      return call.method == 'initialize' ? true : null;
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
    handle('dochak/awake', (call) async {
      calls.add(call);
      return null;
    });
  }

  List<String> titles() => <String>[
    for (final call in calls)
      if (call.method == 'show') '${(call.arguments as Map)['title']}',
  ];

  Future<void> start(
    WidgetTester tester,
    String destination, {
    String? train,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('station-search')),
      destination,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('station-$destination')));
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

  testWidgets('alerts go out while another app is in front', (tester) async {
    fakeAndroid(tester);
    await start(tester, '상계');
    expect(
      calls.map((c) => c.method),
      containsAll(<String>['startForegroundService', 'hold']),
    );
    // 다른 앱으로 나간다: 이때부터 화면은 다시 그려지지 않는다.
    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(tester.binding.framesEnabled, isFalse);
    calls.clear();
    // 열차 정보가 없어도 시간이 지나면 서울역 전과 도착을 알려준다.
    for (var i = 0; i < 30 * 4; i++) {
      clock = clock.add(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
    }
    expect(titles(), contains('다음 역(서울역)에서 4호선으로 갈아타세요'));
    expect(titles(), contains('서울역이에요. 4호선으로 갈아타세요'));
    // 하차 알림은 한 번씩만
    expect(titles().where((t) => t.contains('갈아타세요')).length, 2);
    // 떠 있는 알림은 새로 시작하지 않고 글자만 바꾼다.
    expect(titles(), contains(matches(r'^서울역까지 \d+분 · 3정거장$')));
    expect(
      calls.map((c) => c.method),
      isNot(contains('startForegroundService')),
    );
    for (final state in <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('여기서 갈아타요'), findsOneWidget);
    // 내리면 떠 있던 알림과 깨워 두기도 끝난다.
    calls.clear();
    await tester.tap(find.text('하차했어요'));
    await tester.pumpAndSettle();
    expect(
      calls.map((c) => c.method),
      containsAll(<String>['stopForegroundService', 'release']),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('without background alerts it waits until the app is open', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'alerts': false});
    fakeAndroid(tester);
    await start(tester, '상계');
    // 꺼 둔 채 출발하면 켜기를 권하고, 여정 화면에도 경고가 남는다.
    expect(find.text('백그라운드 알림이 꺼져 있어요'), findsOneWidget);
    await tester.tap(find.text('그냥 출발'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('background-off')), findsOneWidget);
    expect(
      calls.map((c) => c.method),
      isNot(contains('startForegroundService')),
    );
    for (final state in <AppLifecycleState>[
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    calls.clear();
    for (var i = 0; i < 30 * 4; i++) {
      clock = clock.add(const Duration(seconds: 15));
      await tester.pump(const Duration(seconds: 15));
    }
    expect(titles(), isEmpty);
    // 돌아오면 이미 도착했다는 것을 바로 보여준다.
    for (final state in <AppLifecycleState>[
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.text('여기서 갈아타요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('background alerts are easy to turn on and hard to lose', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'alerts': false});
    fakeAndroid(tester);
    await start(tester, '상계');
    await tester.tap(find.text('켜고 출발'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('background-off')), findsNothing);
    expect(calls.map((c) => c.method), contains('startForegroundService'));
    // 끌 때는 한 번 더 묻고, '계속 켜두기' 면 그대로다.
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    final row = find.text('백그라운드 알림 허용 (권장)');
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('계속 켜두기'));
    await tester.pumpAndSettle();
    final storage = await SharedPreferences.getInstance();
    expect(storage.getBool('alerts'), isTrue);
    await tester.tap(row);
    await tester.pumpAndSettle();
    await tester.tap(find.text('끄기'));
    await tester.pumpAndSettle();
    expect(storage.getBool('alerts'), isFalse);
    // 여정 중에 꺼졌으면 경고를 눌러 바로 다시 켠다.
    await tester.tap(find.text('승강장'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('background-off')));
    await tester.pumpAndSettle();
    expect(storage.getBool('alerts'), isTrue);
    expect(find.byKey(const Key('background-off')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a corrected position is not overrun by the estimate', (
    tester,
  ) async {
    fakeAndroid(tester);
    await start(tester, '상계');
    clock = clock.add(const Duration(minutes: 8));
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.text('시간으로 어림한 위치예요'), findsOneWidget);
    // 어림이 앞서갔으면 뒤로 고칠 수 있고, 거기서부터 다시 잰다.
    await tester.ensureVisible(find.text('현재 역 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('현재 역 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('station-영등포')));
    await tester.pumpAndSettle();
    expect(find.textContaining(' · 6정거장'), findsWidgets);
    clock = clock.add(const Duration(seconds: 15));
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(find.textContaining(' · 6정거장'), findsWidgets);
  });

  testWidgets('a train that has not come yet is shown as on its way', (
    tester,
  ) async {
    fakeAndroid(tester);
    TrainArrivals.fetch = (_) async => const <RealtimeArrival>[
      RealtimeArrival(
        lineName: '1001',
        directionLabel: '광운대행 - 영등포방면',
        destinationName: '광운대',
        message: '',
        secondsLeft: 240,
        trainNo: '1234',
      ),
    ];
    addTearDown(() => TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals);
    var station = '개봉'; // 신도림 3정거장 전
    var status = '1';
    livePositions = (_) async => <RealtimePosition>[
      RealtimePosition(
        trainNo: '1234',
        currentStationName: station,
        terminalStationName: '광운대',
        isUpDirection: true,
        statusLabel: '',
        statusCode: status,
        isDeparted: status == '2',
        recordedAt: clock,
      ),
    ];
    addTearDown(() => livePositions = SeoulRealtimeService.fetchPositions);
    Future<void> refresh() async {
      clock = clock.add(const Duration(minutes: 3));
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      await tester.pumpAndSettle();
    }

    await start(tester, '서울역', train: '광운대 방면');
    expect(find.text('신도림으로 오는 중 · 3정거장 전'), findsOneWidget);
    expect(find.text('오는 중'), findsOneWidget);
    expect(find.text('지금 신도림'), findsNothing);
    station = '구로';
    await refresh();
    expect(find.text('신도림으로 오는 중 · 1정거장 전'), findsOneWidget);
    status = '2';
    await refresh();
    expect(find.text('곧 신도림 도착'), findsOneWidget);
    station = '신도림';
    status = '1';
    await refresh();
    expect(find.text('지금 신도림'), findsOneWidget);
    expect(find.text('현재'), findsOneWidget);
    // 자다가 내릴 역을 지나치면 '여기서 내리면 돼요' 라고 하지 않는다.
    for (final passed in <String>['용산', '서울', '시청']) {
      station = passed;
      await refresh();
    }
    expect(find.text('서울역에서'), findsOneWidget);
    expect(find.text('내리셨나요?'), findsOneWidget);
    expect(find.text('열차는 지금 시청역이에요'), findsOneWidget);
    expect(find.text('여기서 내리면 돼요'), findsNothing);
    // 아직 타고 있으면 다음 역에서 내려 되돌아가는 길로 바뀐다.
    await tester.tap(find.text('아직 타고 있어요'));
    await tester.pumpAndSettle();
    expect(find.text('내리셨나요?'), findsNothing);
    expect(find.text('다음 역에서 갈아타요'), findsOneWidget);
    expect(find.text('종각'), findsOneWidget);
    await tester.ensureVisible(find.text('하차했어요'));
    await tester.tap(find.text('하차했어요'));
    await tester.pumpAndSettle();
    // 종각에서 반대 방향 1호선으로 이어진다.
    expect(find.text('이 열차 맞나요?'), findsOneWidget);
    expect(find.text('1호선 · 다음 역 시청'), findsOneWidget);
    expect(towardLabel('서울'), '서울로');
    expect(towardLabel('총신대입구(이수)'), '총신대입구(이수)로');
    expect(tester.takeException(), isNull);
  });

  testWidgets('lost and restored live data switches the guidance', (
    tester,
  ) async {
    fakeAndroid(tester);
    RealtimeArrival arrival(String code) => RealtimeArrival(
      lineName: code,
      directionLabel: '광운대행 - 영등포방면',
      destinationName: '광운대',
      message: '',
      secondsLeft: 60,
      trainNo: '1234',
    );
    TrainArrivals.fetch = (_) async => <RealtimeArrival>[arrival('1001')];
    addTearDown(() => TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals);
    var station = '신도림';
    var status = '1';
    var recorded = clock;
    Object? failure;
    var asked = 0;
    livePositions = (_) async {
      asked++;
      if (failure != null) throw failure;
      return <RealtimePosition>[
        RealtimePosition(
          trainNo: '1234',
          currentStationName: station,
          terminalStationName: '광운대',
          isUpDirection: true,
          statusLabel: '',
          statusCode: status,
          isDeparted: status == '2',
          recordedAt: recorded,
        ),
      ];
    };
    addTearDown(() => livePositions = SeoulRealtimeService.fetchPositions);

    Future<void> wait(int seconds) async {
      for (var i = 0; i < seconds ~/ 5; i++) {
        clock = clock.add(const Duration(seconds: 5));
        await tester.pump(const Duration(seconds: 5));
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    await start(tester, '서울역', train: '광운대 방면');
    expect(find.textContaining('실시간 갱신 중'), findsOneWidget);
    expect(find.text('지금 신도림'), findsOneWidget);

    // 역을 떠난 게 확인되면 두 역 사이로 보인다.
    status = '2';
    recorded = clock;
    await wait(150);
    expect(find.text('신도림 → 영등포 이동 중'), findsOneWidget);

    // 한 번 놓친 것으로는 바뀌지 않고, 이어서 실패하면 시간 기준이라고 알린다.
    failure = Exception('no network');
    await wait(10);
    await wait(15);
    expect(find.textContaining('인터넷이 끊겼어요'), findsWidgets);
    expect(find.textContaining('실시간 갱신 중'), findsNothing);
    await wait(240);
    expect(find.text('시간으로 어림한 위치예요'), findsNothing);
    expect(find.text('지금 신도림'), findsNothing); // 시간으로 앞서간다

    // 연결되면 실제 위치로 돌아온다 (어림이 앞서갔어도).
    failure = null;
    station = '영등포';
    status = '1';
    recorded = clock;
    await wait(15);
    expect(find.textContaining('실시간 갱신 중'), findsOneWidget);
    expect(find.text('지금 영등포'), findsOneWidget);
    // 역에 막 도착했으면 다음 역에 올 때까지는 거의 묻지 않는다.
    asked = 0;
    await wait(40);
    expect(asked, 0);
    expect(tester.takeException(), isNull);
  });

  test('server station names match the app', () {
    int at(SubwayLine line, String name) => StationNames.indexOn(line, name);
    expect(at(SeoulSubway.line1, '서울'), SeoulSubway.line1.indexOf('서울역'));
    expect(at(SeoulSubway.line4, '불암산'), SeoulSubway.line4.indexOf('당고개'));
    expect(at(SeoulSubway.line5, '천호(풍납토성)'), SeoulSubway.line5.indexOf('천호'));
    expect(at(SeoulSubway.line7, '총신대입구(이수)'), SeoulSubway.line7.indexOf('이수'));
    expect(at(SeoulSubway.line7, '춘의역'), SeoulSubway.line7.indexOf('춘의'));
    expect(at(SeoulSubway.line6, '응암(하선-종착)'), SeoulSubway.line6.indexOf('응암'));
    expect(at(SeoulSubway.line1, '강남'), -1);
    // 서로 다른 역이 같은 이름으로 뭉치지 않는다.
    for (final line in SeoulSubway.all) {
      for (final s in line.stations) {
        expect(line.stations[at(line, s)], s);
        final same = line.stations.where((o) => StationNames.same(o, s));
        expect(same.toSet(), <String>{s}, reason: '${line.name} $s');
      }
    }
    expect(StationNames.forServer('서울역', '1호선'), '서울');
    expect(StationNames.forServer('신촌', '2호선'), '신촌');
    expect(StationNames.forServer('신촌', '경의중앙선'), '신촌(경의중앙선)');
  });

  test('trains heading to 서울역 are found', () {
    final leg = RoutePlanner.find(
      apiLineName: '1호선',
      station: '남영',
      destination: '시청',
    ).single;
    final BoardingDirection direction = leg.direction;
    RealtimeArrival train(String label, String to) => RealtimeArrival(
      lineName: '1001',
      directionLabel: label,
      destinationName: to,
      message: '',
      secondsLeft: 120,
      trainNo: label,
    );
    final trains = TrainArrivals.forDirection(
      <RealtimeArrival>[train('광운대행 - 서울방면', '광운대'), train('인천행 - 용산방면', '인천')],
      direction,
      destination: '시청',
    );
    expect(trains.map((t) => t.terminal), <String>['광운대']);
  });
}
