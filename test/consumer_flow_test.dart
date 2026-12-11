import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:subway/data/app_preferences.dart';
import 'package:subway/data/boarding_direction.dart';
import 'package:subway/data/demo_trip.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/nearby_stations.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/data/station_coords.dart';
import 'package:subway/data/station_pick.dart';
import 'package:subway/data/station_search.dart';
import 'package:subway/data/train_arrivals.dart';
import 'package:subway/design/consumer_ui.dart';
import 'package:subway/design/tokens.dart';
import 'package:subway/main.dart';
import 'package:subway/screens/launch_screen.dart';
import 'package:subway/screens/transit_map.dart';

void main() {
  // 스플래시 문구는 실제 폰트 폭으로 재야 줄바꿈이 실제와 같다.
  setUpAll(() async {
    final jua = FontLoader('Jua')
      ..addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'));
    await jua.load();
  });

  setUp(() {
    SeoulRealtimeService.enabled = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> mount(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp(initialLine: SeoulSubway.line2));
    await tester.pumpAndSettle();
  }

  Future<void> pickDestination(WidgetTester tester, String station) async {
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), station);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('station-$station')));
    await tester.pumpAndSettle();
  }

  /// [id] 는 '신도림' (모든 호선) 이나 '신도림-2호선'
  Future<void> pickCurrent(WidgetTester tester, String id) async {
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('station-search')),
      id.split('-').first,
    );
    await tester.pumpAndSettle();
    final row = find.byKey(ValueKey('station-$id'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  /// 열차 확인 화면에 들어가 첫 열차의 다음 역을 보고 메인으로 돌아온다.
  Future<void> expectFirstRide(WidgetTester tester, String text) async {
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    expect(find.text(text), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
  }

  /// 현재 역 칸에 붙은 호선 배지
  List<String> boardingDots(WidgetTester tester) => tester
      .widgetList<LineDot>(
        find.descendant(
          of: find.byKey(const Key('choose-current-station')),
          matching: find.byType(LineDot),
        ),
      )
      .map((d) => d.badge)
      .toList();

  /// 도착역을 고르고 열차 확인 화면까지.
  Future<void> checkTrains(WidgetTester tester, String destination) async {
    await pickDestination(tester, destination);
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
  }

  Future<void> beginTrip(WidgetTester tester, String destination) async {
    await checkTrains(tester, destination);
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
  }

  /// 직접 확인 중일 때 현재 역을 [station] 으로 바꾼다.
  Future<void> moveTo(WidgetTester tester, String station) async {
    await tester.ensureVisible(find.text('현재 역 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('현재 역 수정'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), station);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('station-$station')));
    await tester.pumpAndSettle();
  }

  test('splash departure motion follows the mockup keyframes', () {
    DepartureMotion m(double t) => DepartureMotion.at(t);
    // 0~20% 정차
    expect(m(0).trainX, DepartureMotion.start);
    expect(m(0.2).trainX, DepartureMotion.start);
    // 가속: 처음엔 느리고 뒤로 갈수록 빠르다
    final early = m(0.35).trainX - m(0.30).trainX;
    final late = m(0.80).trainX - m(0.75).trainX;
    expect(late, greaterThan(early * 2));
    // 85% 이후 선로 밖
    expect(m(0.85).trainX, DepartureMotion.end);
    expect(m(1).trainX, DepartureMotion.end);
    // 잔광은 빠른 구간에만
    expect(m(0.3).trailOpacity, 0);
    expect(m(0.6).trailOpacity, 1);
    expect(m(0.7).trailOpacity, 1);
    expect(m(0.9).trailOpacity, 0);
    // 움직임 줄이기: 제자리에서 흐려지기만
    final r = DepartureMotion.at(1, reduceMotion: true);
    expect(r.trainX, DepartureMotion.start);
    expect(r.trailOpacity, 0);
    expect(r.trainOpacity, closeTo(0.5, 0.001));
  });

  for (final size in <Size>[
    const Size(320, 568),
    const Size(360, 640),
    const Size(390, 844),
    const Size(420, 560),
  ]) {
    testWidgets('splash text, logo and loading do not overlap at $size', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final motion = AnimationController(vsync: const TestVSync(), value: 0.5);
      addTearDown(motion.dispose);
      await tester.pumpWidget(MaterialApp(home: SplashView(progress: motion)));
      await tester.pump();
      final headline = tester.getRect(
        find.descendant(
          of: find.byKey(const Key('splash-headline')),
          matching: find.byType(Text),
        ),
      );
      final logo = tester.getRect(find.byKey(const Key('splash-logo')));
      final loading = tester.getRect(find.byKey(const Key('splash-loading')));
      expect(headline.bottom, lessThan(logo.top), reason: 'headline/logo');
      expect(logo.bottom, lessThan(loading.top), reason: 'logo/loading');
      expect(loading.bottom, lessThanOrEqualTo(size.height));
      // 보통 세로 화면에서는 시안대로 화면 폭의 49%
      if (size.height / size.width >= 1.75) {
        expect(logo.width, closeTo(size.width * 0.49, 0.5));
        expect(logo.center.dy, closeTo(size.height * 0.49, 0.5));
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('app start plays the departure and then opens home', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    expect(find.byKey(const Key('launch-splash')), findsOneWidget);
    expect(find.text('내릴 역은\n우리가 기억할게요.'), findsOneWidget);
    expect(find.text('하차 알림을 준비하고 있어요'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    // 아직 스플래시 (앱 시작을 더 늦추지 않음: 1.2초 + 전환)
    expect(find.byKey(const Key('launch-splash')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 650));
    // 전환 중간: 두 화면이 겹쳐 있고, 스플래시는 흐려지는 중
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byKey(const Key('launch-splash')), findsOneWidget);
    expect(find.byKey(const Key('launch-home')), findsOneWidget);
    final fade = tester.widget<FadeTransition>(
      find
          .ancestor(
            of: find.byKey(const Key('launch-splash')),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    expect(fade.opacity.value, inExclusiveRange(0.0, 1.0));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('launch-splash')), findsNothing);
    expect(find.text('지금 어디서 탔어요?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('first launch starts on line 1 by default', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp());
    await tester.pumpAndSettle();
    expect(find.text('이용 노선'), findsNothing);
    expect(boardingDots(tester), <String>['1', '2']);
    expect(
      find.descendant(
        of: find.byKey(const Key('choose-current-station')),
        matching: find.text('신도림'),
      ),
      findsOneWidget,
    );
    // 강조색도 1호선 파랑, 노선도도 1호선부터
    final button = tester
        .widget<FilledButton>(find.byType(FilledButton).first)
        .style!
        .backgroundColor!
        .resolve(<WidgetState>{})!;
    expect(
      button,
      AppTokens.forLine(SeoulSubway.line1.color, dark: false).brand,
    );
    await tester.tap(find.text('노선도'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('1호선 노선도'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  List<RealtimeArrival> sindorimArrivals() => const <RealtimeArrival>[
    RealtimeArrival(
      lineName: '1001',
      directionLabel: '신창행 - 구로방면',
      destinationName: '신창',
      message: '6분 후 (신길)',
      secondsLeft: 360,
      trainNo: '1601',
      trainKind: '급행',
    ),
    RealtimeArrival(
      lineName: '1001',
      directionLabel: '인천행 - 구로방면',
      destinationName: '인천',
      message: '2분 후 (영등포)',
      secondsLeft: 120,
      trainNo: '1201',
      trainKind: '일반',
    ),
    // 반대 방향, 다른 호선, 이 역에서 끝나는 열차는 빠져야 한다
    RealtimeArrival(
      lineName: '1001',
      directionLabel: '광운대행 - 영등포방면',
      destinationName: '광운대',
      message: '3분 후',
      secondsLeft: 180,
      trainNo: '1300',
    ),
    RealtimeArrival(
      lineName: '1002',
      directionLabel: '성수행 - 문래방면',
      destinationName: '성수',
      message: '1분 후',
      secondsLeft: 60,
      trainNo: '2200',
    ),
    RealtimeArrival(
      lineName: '1001',
      directionLabel: '신도림행 - 구로방면',
      destinationName: '신도림',
      message: '4분 후',
      secondsLeft: 240,
      trainNo: '1400',
    ),
  ];

  test('upcoming trains keep only this line and direction, soonest first', () {
    final direction = BoardingDirection.from(
      SeoulSubway.line1,
      '신도림',
    ).firstWhere((d) => d.nextStation == '구로');
    final trains = TrainArrivals.forDirection(sindorimArrivals(), direction);
    expect(trains.map((t) => t.terminal), <String>['인천', '신창']);
    expect(trains.first.etaLabel, '2분 후 도착');
    expect(trains.last.express, isTrue);
    expect(trains.last.etaLabel, '6분 후 도착');
    // 신창행은 경부선 계통으로 이어진다
    expect(
      TrainArrivals.lineFor(direction, '신창').id,
      SeoulSubway.line1GyeongbuBranch.id,
    );
    expect(TrainArrivals.lineFor(direction, '인천').id, SeoulSubway.line1.id);
  });

  test('at most 4 trains, only those arriving within 30 minutes', () {
    final direction = BoardingDirection.from(
      SeoulSubway.line1,
      '신도림',
    ).firstWhere((d) => d.nextStation == '구로');
    RealtimeArrival train(String no, int seconds, {String msg = ''}) =>
        RealtimeArrival(
          lineName: '1001',
          directionLabel: '인천행 - 구로방면',
          destinationName: '인천',
          message: msg,
          secondsLeft: seconds,
          trainNo: no,
        );
    // 30분 안에 5대 → 먼저 오는 4대만
    final five = TrainArrivals.forDirection(<RealtimeArrival>[
      train('a', 1500),
      train('b', 120),
      train('c', 600),
      train('d', 1000),
      train('e', 300),
      train('late', 1900), // 31분 뒤: 제외
    ], direction);
    expect(five.map((t) => t.trainNo), <String>['b', 'e', 'c', 'd']);
    // 30분 안에 2대 → 2대만
    final two = TrainArrivals.forDirection(<RealtimeArrival>[
      train('a', 240),
      train('b', 1700),
      train('late', 2400),
    ], direction);
    expect(two.map((t) => t.trainNo), <String>['a', 'b']);
    // '몇 번째 전역' 만 있으면 한 정거장 2분으로: 14정거장(28분) O, 16정거장(32분) X
    final byStops = TrainArrivals.forDirection(<RealtimeArrival>[
      train('near', 0, msg: '[14]번째 전역 (부평)'),
      train('far', 0, msg: '[16]번째 전역 (동암)'),
      train('unknown', 0, msg: '운행중'),
    ], direction);
    expect(byStops.map((t) => t.trainNo), <String>['near']);
  });

  test(
    'when arrivals fail, approaching trains come from live positions',
    () async {
      final direction = BoardingDirection.from(
        SeoulSubway.line1,
        '신도림',
      ).firstWhere((d) => d.nextStation == '구로');
      RealtimePosition at(
        String no,
        String station,
        String terminal, {
        bool up = false,
        bool departed = false,
        bool express = false,
      }) => RealtimePosition(
        trainNo: no,
        currentStationName: station,
        terminalStationName: terminal,
        isUpDirection: up,
        statusLabel: departed ? '출발' : '도착',
        isDeparted: departed,
        express: express,
      );
      TrainArrivals.fetch = (_) async =>
          throw const SeoulRealtimeException('timeout');
      TrainArrivals.fetchPositions = (_) async => <RealtimePosition>[
        at('a', '대방', '신창', express: true), // 3정거장 전, 경부선 계통
        at('b', '영등포', '인천'), // 1정거장 전
        at('c', '구로', '인천'), // 이미 지나감
        at('d', '영등포', '광운대', up: true), // 반대 방향
        at('e', '서울역', '병점종착'), // 6정거장 전 ('종착' 표기도 정리)
      ];
      addTearDown(() {
        TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals;
        TrainArrivals.fetchPositions = SeoulRealtimeService.fetchPositions;
      });
      final trains = await TrainArrivals.load(direction);
      expect(trains.map((t) => t.trainNo), <String>['b', 'a', 'e']);
      expect(trains.first.etaLabel, '약 2분 · 1정거장 전');
      expect(trains[1].terminal, '신창');
      expect(trains[1].express, isTrue);
      expect(trains[2].terminal, '병점');
      // 둘 다 실패하면 오류로 알린다
      TrainArrivals.fetchPositions = (_) async =>
          throw const SeoulRealtimeException('down');
      expect(() => TrainArrivals.load(direction), throwsA(anything));
    },
  );

  testWidgets('only trains that reach the destination can be picked', (
    tester,
  ) async {
    TrainArrivals.fetch = (_) async => sindorimArrivals();
    addTearDown(() => TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp()); // 1호선 신도림
    await tester.pumpAndSettle();
    await checkTrains(tester, '부평');
    expect(find.text('이 열차 맞나요?'), findsOneWidget);
    // 부평은 인천 쪽: 신창행은 구로에서 갈라지므로 보여주지 않는다
    expect(find.text('인천 방면'), findsOneWidget);
    expect(find.text('신창 방면'), findsNothing);
    expect(find.text('광운대 방면'), findsNothing);
    expect(find.text('성수 방면'), findsNothing);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    // 신창 급행은 명학에 서지 않고 안양에는 선다
    await checkTrains(tester, '명학');
    expect(find.text('신창 방면'), findsNothing);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    await checkTrains(tester, '안양');
    expect(find.text('신창 방면'), findsOneWidget);
    expect(find.text('인천 방면'), findsNothing);
    // 고르기 전에는 진행할 수 없다
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, '탈 열차를 골라주세요'),
    );
    expect(button.onPressed, isNull);
    await tester.tap(find.text('신창 방면'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    expect(find.text('안양역까지'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('entry is simple and all three tabs remain available', (
    tester,
  ) async {
    await mount(tester);
    expect(find.text('지금 어디서 탔어요?'), findsOneWidget);
    expect(find.text('탑승 시각'), findsNothing);
    expect(find.text('이미 이동 중이에요'), findsNothing);
    expect(find.text('승강장'), findsOneWidget);
    expect(find.text('노선도'), findsOneWidget);
    expect(find.text('설정'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the direction follows the destination', (tester) async {
    await mount(tester); // 2호선 신도림
    for (final (to, next) in <(String, String)>[
      ('당산', '문래'),
      ('강남', '대림'),
      ('양천구청', '도림천'),
    ]) {
      await pickDestination(tester, to);
      await expectFirstRide(tester, '2호선 · 다음 역 $next');
    }
    // 순환선에서는 반대로 도는 열차로 바꿀 수 있다.
    await checkTrains(tester, '강남');
    expect(find.text('2호선 · 다음 역 대림'), findsOneWidget);
    await tester.tap(find.text('반대 방향으로 탈래요'));
    await tester.pumpAndSettle();
    expect(find.text('2호선 · 다음 역 문래'), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    // 지선은 순환하지 않는다.
    await checkTrains(tester, '양천구청');
    expect(find.text('반대 방향으로 탈래요'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a transfer station is listed per line and as a whole', (
    tester,
  ) async {
    await mount(tester); // 2호선 신도림
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), 'sindorim');
    await tester.pumpAndSettle();
    double top(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('station-$id'))).dy;
    expect(top('신도림-1호선'), lessThan(top('신도림-2호선')));
    expect(top('신도림-2호선'), lessThan(top('신도림')));
    // 2호선 줄을 고르면 도착역이 1호선이 더 빨라도 2호선으로 간다.
    await tester.tap(find.byKey(const ValueKey('station-신도림-2호선')));
    await tester.pumpAndSettle();
    expect(boardingDots(tester), <String>['2']);
    await pickDestination(tester, '시청');
    await expectFirstRide(tester, '2호선 · 다음 역 문래');
    // 모두 묶은 줄을 고르면 더 빠른 1호선으로 안내한다.
    await pickCurrent(tester, '신도림');
    expect(boardingDots(tester), <String>['1', '2']);
    await expectFirstRide(tester, '1호선 · 다음 역 영등포');
    // 호선이 하나인 역은 한 줄뿐이다.
    await pickCurrent(tester, '마포');
    expect(boardingDots(tester), <String>['5']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('live trains decide which line arrives first', (tester) async {
    // 신도림 → 시청: 이동은 1호선이 빠르지만 열차는 2호선이 먼저 온다.
    var line1Seconds = 1200;
    RealtimeArrival train(String code, String to, String next, int seconds) =>
        RealtimeArrival(
          lineName: code,
          directionLabel: '$to행 - $next방면',
          destinationName: to,
          message: '',
          secondsLeft: seconds,
          trainNo: '$code$seconds',
        );
    TrainArrivals.fetch = (_) async => <RealtimeArrival>[
      train('1001', '광운대', '영등포', line1Seconds),
      train('1002', '성수', '문래', 120),
    ];
    addTearDown(() => TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals);
    await mount(tester);
    await checkTrains(tester, '시청');
    double top(String line) =>
        tester.getTopLeft(find.byKey(ValueKey('option-$line'))).dy;
    expect(top('2호선'), lessThan(top('1호선')));
    expect(find.text('가장 빨라요'), findsOneWidget);
    expect(find.text('열차 2분 뒤 · 환승 없음'), findsOneWidget);
    expect(find.text('열차 20분 뒤 · 환승 없음'), findsOneWidget);
    expect(find.text('2호선 · 다음 역 문래'), findsOneWidget);
    expect(find.text('성수 방면'), findsOneWidget);
    // 다른 호선도 눌러서 탈 수 있고, 다시 조회해도 유지된다.
    await tester.tap(find.byKey(const ValueKey('option-1호선')));
    await tester.pumpAndSettle();
    expect(find.text('1호선 · 다음 역 영등포'), findsOneWidget);
    expect(find.text('광운대 방면'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('upcoming-refresh')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('upcoming-refresh')));
    await tester.pumpAndSettle();
    expect(find.text('1호선 · 다음 역 영등포'), findsOneWidget);
    // 1호선 열차가 곧 오면 1호선이 먼저다.
    line1Seconds = 60;
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    expect(top('1호선'), lessThan(top('2호선')));
    expect(find.text('1호선 · 다음 역 영등포'), findsOneWidget);
    // 호선을 정했으면 견주지 않는다.
    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    await pickCurrent(tester, '신도림-2호선');
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('line-options')), findsNothing);
    expect(find.text('2호선 · 다음 역 문래'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stations with many lines fit on a small screen', (tester) async {
    await mount(tester, size: const Size(320, 640));
    await pickCurrent(tester, '동대문역사문화공원');
    expect(boardingDots(tester), <String>['2', '4', '5']);
    expect(tester.takeException(), isNull);
    await pickCurrent(tester, '공덕');
    expect(boardingDots(tester), <String>['5', '6', '경의', '공항']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the refresh arrow turns until the new trains arrive', (
    tester,
  ) async {
    Completer<void>? gate;
    TrainArrivals.fetch = (_) async {
      await gate?.future;
      return const <RealtimeArrival>[
        RealtimeArrival(
          lineName: '1002',
          directionLabel: '성수행 - 문래방면',
          destinationName: '성수',
          message: '',
          secondsLeft: 120,
          trainNo: '2200',
        ),
      ];
    };
    addTearDown(() => TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals);
    await mount(tester);
    await pickCurrent(tester, '신도림-2호선');
    await checkTrains(tester, '당산');
    await tester.tap(find.text('성수 방면'));
    await tester.pumpAndSettle();
    final button = find.byKey(const Key('upcoming-refresh'));
    double turns() => tester
        .widget<RotationTransition>(
          find.descendant(
            of: button,
            matching: find.byType(RotationTransition),
          ),
        )
        .turns
        .value;
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    gate = Completer<void>();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final first = turns();
    expect(first, greaterThan(0));
    // 한 바퀴가 넘어도 정보가 올 때까지 계속 돌고, 목록은 그대로 보인다.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 200));
    expect(turns(), inExclusiveRange(0, 1));
    expect(find.text('성수 방면'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(turns(), 1); // 제자리에서 멈춘다
    // 골라 둔 열차는 새로고침해도 유지된다.
    expect(find.text('탑승했어요'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('searching understands a line after the station name', () {
    List<String> ids(String q) => StationPick.search(StationPick.boarding, q)
        .map((p) => '${p.label} ${p.lines.map((l) => l.badge).join(',')}')
        .toList();
    expect(ids('sindorim').take(3), <String>['신도림 1', '신도림 2', '신도림 1,2']);
    expect(ids('sindorim 2').take(2), <String>['신도림 2', '신도림 1,2']);
    expect(ids('신도림 1,2'), <String>['신도림 1,2']);
    expect(ids('신도림2').first, '신도림 2');
    expect(ids('마포').first, '마포 5');
    // 숫자가 이름에 든 역은 이름으로 찾는다
    expect(ids('종로3').first, startsWith('종로3가'));
    // 즐겨찾기로 남겼다가 되살려도 같은 줄
    for (final pick in StationPick.boarding) {
      expect(StationPick.of(pick.favorite), pick, reason: pick.id);
    }
  });

  testWidgets('a trip to another line continues after the transfer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const DochakApp()); // 1호선 신도림
    await tester.pumpAndSettle();
    // 도착역을 고르기 전에는 버튼이 도착역 고르기로 이어진다.
    await tester.tap(find.text('도착역 고르기'));
    await tester.pumpAndSettle();
    expect(find.text('어느 역에서 내려요?'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await pickDestination(tester, '마포');
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    // 갈아타는 길은 열차 확인 화면에서 구간별로 보여준다.
    final map = find.byKey(const Key('route-map'));
    for (final text in <String>[
      '신도림',
      '1호선 영등포 방면 · 2정거장',
      '신길',
      '환승',
      '5호선 여의도 방면 · 3정거장',
      '마포',
    ]) {
      expect(
        find.descendant(of: map, matching: find.text(text)),
        findsOneWidget,
        reason: text,
      );
    }
    expect(find.text('이동 약 20분 · 환승 1번'), findsOneWidget);
    expect(find.text('1호선 · 다음 역 영등포'), findsOneWidget);
    await tester.ensureVisible(find.text('탑승했어요'));
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    expect(find.text('신길역까지'), findsOneWidget);
    // 갈아탄 뒤의 길도 같은 줄기에 이어진다.
    expect(find.text('5호선 여의도 방면 · 3정거장'), findsOneWidget);
    expect(find.text('환승'), findsOneWidget);

    await moveTo(tester, '신길');
    expect(find.text('환승역이에요'), findsOneWidget);
    expect(find.text('여기서 갈아타요'), findsOneWidget);
    final transfer = find.text('하차했어요');
    await tester.ensureVisible(transfer);
    await tester.pumpAndSettle();
    await tester.tap(transfer);
    await tester.pumpAndSettle();

    // 신길에서 5호선을 타고 다시 '탑승했어요'
    expect(find.text('이 열차 맞나요?'), findsOneWidget);
    expect(find.text('5호선 · 다음 역 여의도'), findsOneWidget);
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    expect(find.text('마포역까지'), findsOneWidget);
    await moveTo(tester, '마포');
    expect(find.text('여기서 내리면 돼요'), findsOneWidget);
    await tester.ensureVisible(find.text('하차했어요'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('하차했어요'));
    await tester.pumpAndSettle();

    // 최근 경로에는 구간이 아니라 전체가 한 세트로 남고, 다시 누르면 이어진다.
    expect(
      (await SharedPreferences.getInstance()).getStringList('recentRoutes'),
      <String>['1|1호선|신도림|마포|b'],
    );
    final row = find.byKey(const ValueKey('quick-신도림-마포'));
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('route-map')), findsOneWidget);
    expect(find.text('1호선 · 다음 역 영등포'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('getting off early still moves on from the planned station', (
    tester,
  ) async {
    await mount(tester);
    await pickCurrent(tester, '신도림-1호선');
    await beginTrip(tester, '마포');
    Future<void> getOff() async {
      await tester.ensureVisible(find.text('하차했어요'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('하차했어요'));
      await tester.pumpAndSettle();
    }

    // 아직 한 정거장 전(영등포)으로 보여도, 내렸다고 하면 신길에서 이어간다.
    await moveTo(tester, '영등포');
    expect(find.text('다음 역에서 갈아타요'), findsOneWidget);
    expect(find.text('신길 → 마포'), findsNothing);
    await getOff();
    expect(find.text('이 열차 맞나요?'), findsOneWidget);
    expect(find.text('5호선 · 다음 역 여의도'), findsOneWidget);
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    // 마지막 구간에서는 여정이 끝나고, 현재 역은 내린 역이 된다.
    await moveTo(tester, '여의나루');
    expect(find.text('다음 역에서 내려요'), findsOneWidget);
    await getOff();
    expect(find.text('지금 어디서 탔어요?'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('choose-current-station')),
        matching: find.text('마포'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden stops unfold and fold on every part of the route', (
    tester,
  ) async {
    await mount(tester);
    await pickCurrent(tester, '신도림-1호선');
    await checkTrains(tester, '상계');
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Finder text(String s) => find.text(s, skipOffstage: false);
    // 열차 확인 화면의 가는 경로
    expect(text('노량진'), findsNothing);
    await tap(find.text('1호선 영등포 방면 · 7정거장'));
    for (final s in <String>['영등포', '신길', '대방', '노량진', '용산', '남영']) {
      expect(text(s), findsOneWidget, reason: s);
    }
    await tap(find.text('1호선 영등포 방면 · 7정거장'));
    expect(text('노량진'), findsNothing);

    // 여정 화면: 앞으로 지날 역
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    await tap(find.text('5개 역'));
    expect(text('노량진'), findsOneWidget);
    // 열차가 움직여도 펼친 채로, 남은 역만 보인다.
    await moveTo(tester, '신길');
    expect(text('3개 역'), findsOneWidget);
    expect(text('노량진'), findsOneWidget);
    await tap(find.text('3개 역'));
    expect(text('노량진'), findsNothing);
    // 갈아탄 뒤의 구간도 같은 방식
    expect(text('혜화'), findsNothing);
    await tap(find.text('4호선 회현 방면 · 16정거장'));
    expect(text('혜화'), findsOneWidget);
    await tap(find.text('4호선 회현 방면 · 16정거장'));
    expect(text('혜화'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changing the destination keeps the current train', (
    tester,
  ) async {
    await mount(tester);
    await pickCurrent(tester, '신도림-1호선');
    await beginTrip(tester, '시청');
    await moveTo(tester, '영등포');
    Future<void> change(String station) async {
      final button = find.widgetWithText(OutlinedButton, '도착역 바꾸기');
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      await tester.tap(button);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('station-search')), station);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('station-$station')));
      await tester.pumpAndSettle();
    }

    // 같은 열차로 가는 역: 지나온 만큼은 그대로, 도착역만 바뀐다.
    await change('종각');
    expect(find.text('종각역까지'), findsOneWidget);
    expect(find.text('탑승'), findsOneWidget);
    expect(find.text('이 열차 맞나요?'), findsNothing);
    // 다른 호선의 역: 이 열차로 환승역까지 간 뒤 갈아탄다.
    await change('상계');
    expect(find.text('서울역까지'), findsOneWidget);
    expect(find.text('상계'), findsOneWidget);
    expect(find.textContaining('4호선으로 갈아타요'), findsWidgets);
    // 아래에는 빨간 글자 버튼 두 개만 있다.
    for (final label in <String>['도착역 바꾸기', '알림 종료']) {
      final button = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, label, skipOffstage: false),
      );
      expect(
        button.style!.foregroundColor!.resolve(<WidgetState>{}),
        dangerTextColor(AppTokens.light),
      );
    }
    expect(find.text('이 경로 즐겨찾기', skipOffstage: false), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('starring the destination puts it on top of both searches', (
    tester,
  ) async {
    await mount(tester);
    await pickDestination(tester, '강남');
    await tester.tap(find.byKey(const Key('favorite-destination')));
    await tester.pumpAndSettle();
    // 경로가 아니라 역이 저장된다.
    final storage = await SharedPreferences.getInstance();
    expect(storage.getStringList('favorites'), <String>['2호선·신분당선|강남']);
    expect(storage.getStringList('favoriteRoutes') ?? <String>[], isEmpty);
    expect(find.byKey(const ValueKey('quick-신도림-강남')), findsNothing);
    for (final key in <String>[
      'choose-current-station',
      'choose-destination',
    ]) {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('station-강남'));
      expect(
        tester.getTopLeft(row).dy,
        lessThan(
          tester.getTopLeft(find.byKey(const ValueKey('station-가능'))).dy,
        ),
        reason: key,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
    // 도착역 목록의 별로도 바로 빼고 넣을 수 있다.
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('station-강남')),
        matching: find.byType(FavoriteStar),
      ),
    );
    await tester.pumpAndSettle();
    expect(storage.getStringList('favorites'), isEmpty);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    // 현재 역을 도착역과 같게 바꾸면 도착역을 비운다.
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), '강남');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('station-강남')));
    await tester.pumpAndSettle();
    expect(find.text('어디서 내려요?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('setup opens the journey and survives tab changes', (
    tester,
  ) async {
    await mount(tester);
    await beginTrip(tester, '강남');
    expect(find.text('강남역까지'), findsOneWidget);
    // 남은 시간, 현재 위치, 내릴 문이 카드 하나에 들어 있다.
    final card = find.byKey(const Key('journey-map'));
    for (final inside in <Finder>[
      find.text('강남역까지'),
      find.text('현재'),
      find.text('하차'),
      find.byKey(const Key('exit-summary')),
      find.text('현재 역 수정'),
    ]) {
      expect(find.descendant(of: card, matching: inside), findsOneWidget);
    }
    // '탑승' 같은 오른쪽 글씨는 카드 안쪽 끝에 맞는다.
    expect(
      tester.getRect(find.text('탑승')).right,
      closeTo(tester.getRect(card).right - AppTokens.s16, 0.5),
    );
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(find.text('백그라운드 알림 허용 (권장)'), findsOneWidget);
    await tester.tap(find.widgetWithText(AppSwitchRow, '소리'));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getBool('sound'), isFalse);
    await tester.tap(find.text('승강장'));
    await tester.pumpAndSettle();
    expect(find.text('강남역까지'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('one-stop alert, arrival and completion form a usable journey', (
    tester,
  ) async {
    await mount(tester);
    await beginTrip(tester, '문래');
    // 한 정거장만 남으면 초록 바탕 하차 임박 화면으로 바뀐다.
    expect(find.text('한 정거장 전이에요'), findsOneWidget);
    // 큰 버튼은 '하차했어요' 하나뿐이다.
    expect(find.byType(FilledButton), findsOneWidget);
    expect(find.text('알림 종료'), findsNothing);
    expect(find.text('도착역 바꾸기'), findsNothing);
    expect(find.text('다음 역에서 내려요'), findsOneWidget);
    await tester.tap(find.text('현재 역 수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('문래').last);
    await tester.pumpAndSettle();
    expect(find.text('도착했어요'), findsOneWidget);
    expect(find.text('여기서 내리면 돼요'), findsOneWidget);
    await tester.ensureVisible(find.text('하차했어요'));
    await tester.tap(find.text('하차했어요'));
    await tester.pumpAndSettle();
    expect(find.text('지금 어디서 탔어요?'), findsOneWidget);
    expect(find.text('문래'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('favorite stations are saved and reused as shortcuts', (
    tester,
  ) async {
    await mount(tester);
    expect(find.text('빠른 출발'), findsOneWidget);
    // 현재 역(2호선 신도림)을 즐겨찾기에 넣는다.
    await pickCurrent(tester, '신도림-2호선');
    await tester.tap(find.byKey(const Key('favorite-boarding')));
    await tester.pumpAndSettle();
    // 역은 빠른 출발이 아니라 역 고르기 창 맨 위에 나온다.
    expect(find.textContaining('한 번 이용한 경로가 여기에 떠요'), findsOneWidget);
    // 역 선택 시트에서 강남도 ☆로 넣는다.
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), '강남');
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('station-강남-2호선')),
        matching: find.byType(FavoriteStar),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getStringList('favorites'),
      <String>['2호선|신도림', '2호선|강남'],
    );
    // 즐겨찾기한 역은 아래 역들과 같은 카드로 목록 맨 위에 나온다.
    double top(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('station-$id'))).dy;
    Future<void> tapFavorite(String id) async {
      await tester.tap(find.byKey(const Key('choose-current-station')));
      await tester.pumpAndSettle();
      expect(top('강남-2호선'), lessThan(top('신도림-2호선')));
      expect(top('신도림-2호선'), lessThan(top('가능')));
      await tester.tap(find.byKey(ValueKey('station-$id')));
      await tester.pumpAndSettle();
    }

    await tapFavorite('강남-2호선');
    expect(
      find.descendant(
        of: find.byKey(const Key('choose-current-station')),
        matching: find.text('강남'),
      ),
      findsOneWidget,
    );
    // 도착역을 고를 때도 즐겨찾기한 역이 바로가기로 뜬다 (현재 역은 빼고).
    await tapFavorite('신도림-2호선');
    expect(boardingDots(tester), <String>['2']);
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('station-신도림')), findsNothing);
    expect(top('강남'), lessThan(top('가능')));
    await tester.tap(find.byKey(const ValueKey('station-강남')));
    await tester.pumpAndSettle();
    await expectFirstRide(tester, '2호선 · 다음 역 대림');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved route starts with its destination already picked', (
    tester,
  ) async {
    await mount(tester);
    await pickDestination(tester, '강남');
    await tester.tap(find.text('열차 확인하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('알림 종료'),
      find.byType(ListView).first,
      const Offset(0, -150),
    );
    await tester.ensureVisible(find.text('알림 종료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('알림 종료'));
    await tester.pumpAndSettle();
    // 한 번 더 묻고, '아니요' 면 여정이 그대로 이어진다.
    expect(find.text('정말 종료하시겠습니까?'), findsOneWidget);
    await tester.tap(find.text('아니요'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('journey-map')), findsOneWidget);
    await tester.tap(find.text('알림 종료'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('네'));
    await tester.pumpAndSettle();
    final row = find.byKey(const ValueKey('quick-신도림-강남'));
    expect(row, findsOneWidget);
    // 이용한 경로의 별을 눌러 고정한다.
    final star = find.descendant(of: row, matching: find.byType(FavoriteStar));
    await tester.ensureVisible(star);
    await tester.pumpAndSettle();
    await tester.tap(star);
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.star_rounded)),
      findsOneWidget,
    );
    // 한 번 누르면 열차 확인으로 간다 (하차역은 이미 정해져 있다).
    await tester.ensureVisible(row);
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('이 열차 맞나요?'), findsOneWidget);
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    expect(find.text('강남역까지'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'quick list shows favorites first and fills up to five with recents',
    () async {
      final prefs = AppPreferences();
      await prefs.load();
      SavedRoute route(String to) => SavedRoute(
        lineId: '2',
        lineName: '2호선',
        boarding: '신도림',
        destination: to,
        forward: true,
      );
      // 즐겨찾기가 없으면 최근 경로 5개 (가장 최근이 위).
      for (final to in <String>['문래', '당산', '합정', '신촌', '시청', '강남']) {
        await prefs.addRecentRoute(route(to));
      }
      expect(prefs.quickTrips.map((q) => q.route.destination), <String>[
        '강남',
        '시청',
        '신촌',
        '합정',
        '당산',
      ]);
      expect(prefs.quickTrips.every((q) => !q.favorite), isTrue);
      // 즐겨찾기 경로 3개면 남은 2자리만 최근으로. 즐겨찾기한 역은 세지 않는다.
      await prefs.toggleFavoriteRoute(route('문래'));
      await prefs.toggleFavoriteRoute(route('강남'));
      await prefs.toggleFavoriteRoute(route('잠실'));
      await prefs.toggleFavorite('2호선', '사당');
      final quick = prefs.quickTrips;
      expect(quick.length, 5);
      expect(quick.where((q) => q.favorite).length, 3);
      expect(quick.last.favorite, isFalse);
      expect(quick[3].route.destination, '시청'); // 강남은 이미 즐겨찾기
      // 즐겨찾기가 5개를 넘으면 즐겨찾기만 5개.
      await prefs.toggleFavoriteRoute(route('합정'));
      await prefs.toggleFavoriteRoute(route('신촌'));
      expect(prefs.quickTrips.length, 5);
      expect(prefs.quickTrips.every((q) => q.favorite), isTrue);
      // 저장한 값은 다시 불러와도 그대로.
      final again = AppPreferences();
      await again.load();
      expect(again.favoriteRoutes.length, 5);
      expect(again.recentRoutes.first.destination, '강남');
      prefs.dispose();
      again.dispose();
    },
  );

  testWidgets('turning recents off clears them and stops recording', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'favoriteRoutes': <String>['2|2호선|신도림|강남|b'],
      'recentRoutes': <String>['2|2호선|신도림|시청|f'],
    });
    await mount(tester);
    expect(find.byKey(const ValueKey('quick-신도림-시청')), findsOneWidget);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('use-recents'));
    await tester.dragUntilVisible(
      toggle,
      find.byType(ListView),
      const Offset(0, -150),
    );
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    final storage = await SharedPreferences.getInstance();
    expect(storage.getStringList('recentRoutes'), isEmpty);
    expect(storage.getBool('useRecents'), isFalse);
    await tester.tap(find.text('승강장'));
    await tester.pumpAndSettle();
    // 즐겨찾기한 경로는 남는다.
    expect(find.byKey(const ValueKey('quick-신도림-시청')), findsNothing);
    expect(find.byKey(const ValueKey('quick-신도림-강남')), findsOneWidget);
    // 그 뒤로 이용한 경로도 남기지 않는다.
    await beginTrip(tester, '당산');
    expect(storage.getStringList('recentRoutes'), isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('recent routes are tinted by their line, favorites stay plain', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'favoriteRoutes': <String>['2|2호선|신도림|강남|b'],
      'favorites': <String>['2호선|사당'],
      'recentRoutes': <String>['2|2호선|신도림|시청|f', '3|3호선|교대|안국|b'],
    });
    await mount(tester);
    Color fillOf(String key) {
      final box = tester.widget<Container>(
        find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byKey(const Key('soft-panel-box')),
        ),
      );
      return (box.decoration! as BoxDecoration).color!;
    }

    Color tinted(Color line) =>
        Color.alphaBlend(line.withValues(alpha: 0.10), AppTokens.light.surface);
    // 즐겨찾기 = 흰 카드
    expect(fillOf('quick-신도림-강남'), AppTokens.light.surface);
    expect(find.text('사당'), findsNothing); // 역은 여기 나오지 않는다
    // 최근 = 그 경로 호선 색으로 옅게 (2호선 초록, 3호선 주황)
    expect(fillOf('quick-신도림-시청'), tinted(SeoulSubway.line2.color));
    expect(fillOf('quick-교대-안국'), tinted(SeoulSubway.line3.color));
    // 즐겨찾기는 채운 별, 최근은 빈 별. 줄 높이는 같다.
    Finder starIn(String key) => find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(FavoriteStar),
    );
    bool starOn(String key) => tester.widget<FavoriteStar>(starIn(key)).on;
    expect(starOn('quick-신도림-강남'), isTrue);
    expect(starOn('quick-신도림-시청'), isFalse);
    final heights = <double>{
      for (final key in <String>['quick-신도림-강남', 'quick-신도림-시청'])
        tester.getSize(find.byKey(ValueKey(key))).height,
    };
    expect(heights, hasLength(1));
    // 최근 경로의 빈 별을 누르면 바로 즐겨찾기(흰 카드 + 채운 별)가 된다.
    await tester.ensureVisible(starIn('quick-신도림-시청'));
    await tester.pumpAndSettle();
    await tester.tap(starIn('quick-신도림-시청'));
    await tester.pumpAndSettle();
    expect(starOn('quick-신도림-시청'), isTrue);
    expect(fillOf('quick-신도림-시청'), AppTokens.light.surface);
    expect(tester.takeException(), isNull);
  });

  testWidgets('current station row aligns its icons and lists ㄱㄴㄷ order', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'recentRoutes': <String>['2|2호선|신도림|시청|f'],
    });
    await mount(tester);
    final row = find.byKey(const Key('choose-current-station'));
    expect(
      find.descendant(of: row, matching: find.byIcon(Icons.search)),
      findsNothing,
    );
    final locate = tester.getCenter(find.byIcon(Icons.my_location));
    final star = tester.getCenter(find.byKey(const Key('favorite-boarding')));
    final quickStar = tester.getCenter(
      find.descendant(
        of: find.byKey(const ValueKey('quick-신도림-시청')),
        matching: find.byType(FavoriteStar),
      ),
    );
    expect(star.dy, locate.dy);
    expect(locate.dx, quickStar.dx);
    expect(
      tester.getCenter(find.byIcon(Icons.expand_more)).dx,
      closeTo(locate.dx, 1),
    );

    await tester.tap(row);
    await tester.pumpAndSettle();
    final sheet = find.byType(BottomSheet);
    final names = tester
        .widgetList<AppRow>(
          find.descendant(of: sheet, matching: find.byType(AppRow)),
        )
        .map((r) => r.title)
        .toList();
    expect(names.length, greaterThan(3));
    expect(names.first, '가능');
    expect(names, List<String>.of(names)..sort());
    expect(tester.takeException(), isNull);
  });

  testWidgets('both station sheets rise to the same height', (tester) async {
    await mount(tester);
    Future<Rect> sheetOf(String key) async {
      await tester.tap(find.byKey(Key(key)));
      await tester.pumpAndSettle();
      final rect = tester.getRect(find.byType(BottomSheet));
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      return rect;
    }

    final current = await sheetOf('choose-current-station');
    final destination = await sheetOf('choose-destination');
    expect(destination, current);
    expect(tester.takeException(), isNull);
  });

  for (final (width, scale) in <(double, double)>[
    (390, 1),
    (320, 1),
    (360, 1.3),
  ]) {
    testWidgets(
      'both sheet titles share one size below home at $width x$scale',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearAllTestValues);
        await mount(tester, size: Size(width, 844));
        // FittedBox 로 줄어든 뒤 실제로 그려진 크기
        final home = tester.getRect(find.text('지금 어디서 탔어요?'));
        expect(home.left, AppTokens.gutter - 2);
        expect(
          tester.getRect(find.text('현재 역과 도착역만 골라주세요')).left,
          AppTokens.gutter + 5,
        );
        final heights = <double>[];
        for (final (key, title) in <(String, String)>[
          ('choose-current-station', '지금 어느 역이에요?'),
          ('choose-destination', '어느 역에서 내려요?'),
        ]) {
          await tester.tap(find.byKey(Key(key)));
          await tester.pumpAndSettle();
          final sheet = tester.getRect(find.text(title));
          expect(tester.widget<Text>(find.text(title)).style!.fontSize, 29);
          heights.add(sheet.height);
          expect(sheet.left, AppTokens.gutter, reason: title);
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
        }
        expect(heights.first, lessThanOrEqualTo(home.height + 0.5));
        expect(tester.takeException(), isNull);
      },
    );
  }

  test('linesAt lists the lines a transfer station serves', () {
    List<String> at(String station, String line) =>
        SeoulSubway.linesAt(station, line).map((l) => l.badge).toList();
    expect(at('가산디지털단지', '1호선'), <String>['1', '7']);
    expect(at('가산디지털단지', '7호선'), <String>['1', '7']);
    expect(at('고속터미널', '3호선'), <String>['3', '7', '9']);
    // 지선은 본선과 하나
    expect(at('구로', '1호선'), <String>['1']);
    // 이름이 다른 같은 역
    expect(at('총신대입구(이수)', '4호선'), <String>['4', '7']);
    expect(at('이수', '7호선'), <String>['4', '7']);
    // 이름만 같은 다른 역
    expect(at('신촌', '2호선'), <String>['2']);
    expect(at('양평', '5호선'), <String>['5']);
  });

  test('maps do not join different stations that share a name', () {
    List<String> transfers(SubwayLine line, String station) =>
        LineDiagram.of(line).transfers[station]!.map((l) => l.badge).toList();
    expect(transfers(SeoulSubway.line2, '신촌'), isEmpty);
    expect(transfers(SeoulSubway.gyeonguiJungang, '신촌'), isEmpty);
    expect(transfers(SeoulSubway.line5, '양평'), isEmpty);
    expect(transfers(SeoulSubway.gyeonguiJungang, '양평'), isEmpty);
    expect(transfers(SeoulSubway.line4, '총신대입구(이수)'), <String>['7']);
    expect(transfers(SeoulSubway.line1, '가산디지털단지'), <String>['7']);
  });

  testWidgets('station sheet marks transfer stations with line dots', (
    tester,
  ) async {
    await mount(tester, size: const Size(320, 844)); // 2호선
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    Future<List<String>> dotsOf(String station) async {
      await tester.enterText(
        find.byKey(const Key('station-search')),
        station.split('-').first,
      );
      await tester.pumpAndSettle();
      final row = find.descendant(
        of: find.byKey(ValueKey('station-$station')),
        matching: find.byType(AppRow),
      );
      expect(row, findsOneWidget);
      expect(tester.getSize(row).height, 52);
      return tester
          .widgetList<LineDot>(
            find.descendant(of: row, matching: find.byType(LineDot)),
          )
          .map((d) => d.badge)
          .toList();
    }

    expect(await dotsOf('동대문역사문화공원'), <String>['2', '4', '5']);
    expect(await dotsOf('동대문역사문화공원-4호선'), <String>['4']);
    expect(await dotsOf('문래'), <String>['2']);
    // 다른 호선의 역도 바로 고를 수 있다.
    await tester.enterText(find.byKey(const Key('station-search')), '가산디지털단지');
    await tester.pumpAndSettle();
    expect(await dotsOf('가산디지털단지'), <String>['1', '7']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('favorite stars are yellow', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'favorites': <String>['1호선·2호선|신도림'],
    });
    await mount(tester);
    final on = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('favorite-boarding')),
        matching: find.byIcon(Icons.star_rounded),
      ),
    );
    expect(on.color, const Color(0xFFFFB300));
    expect(tester.takeException(), isNull);
  });

  testWidgets('users choose how many stops before arrival to be alerted', (
    tester,
  ) async {
    await mount(tester);
    // 알림 시점은 설정에서 고른다. 열차 확인 화면에는 열차 이야기만 있다.
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('alert-stops-3')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('alert-stops-3')));
    await tester.pumpAndSettle();
    expect((await SharedPreferences.getInstance()).getInt('alertStops'), 3);
    await tester.tap(find.text('승강장'));
    await tester.pumpAndSettle();
    await checkTrains(tester, '강남');
    expect(find.byKey(const Key('exit-summary')), findsNothing);
    expect(find.textContaining('알려드릴게요'), findsNothing);
    // 강남은 멀어서 아직 알림 화면이 아니다.
    await tester.tap(find.text('탑승했어요'));
    await tester.pumpAndSettle();
    expect(find.text('강남역까지'), findsOneWidget);
    // 3정거장 남은 역(방배)으로 옮기면 바로 하차 알림 화면이 뜬다.
    await moveTo(tester, '방배');
    expect(find.text('3정거장 남았어요'), findsOneWidget);
    expect(find.text('내릴 준비하세요'), findsOneWidget);
    // 설정에서도 같은 값이 보인다.
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(find.text('도착역 3정거장 전'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('line map pans, steps with arrows and returns to current', (
    tester,
  ) async {
    await mount(tester);
    await tester.tap(find.text('노선도'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('다음 역 문래'), findsOneWidget);
    expect(find.byKey(const Key('map-browsing')), findsNothing);
    expect(find.text('현재 위치'), findsOneWidget);
    // 옆으로 밀면 다른 역을 보는 중이 되고 복귀 버튼이 강조된다.
    await tester.drag(find.byKey(const Key('line-map')), const Offset(-400, 0));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('map-browsing')), findsOneWidget);
    expect(find.text('현재 위치로'), findsOneWidget);
    await tester.tap(find.byKey(const Key('map-recenter')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const Key('map-browsing')), findsNothing);
    // 화살표로 한 역씩 옮긴다 (신도림 → 문래 방면).
    await tester.tap(find.byKey(const Key('map-step-forward')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('문래 · 현재 역에서 1정거장 앞'), findsOneWidget);
    await tester.tap(find.byKey(const Key('map-step-back')));
    await tester.tap(find.byKey(const Key('map-step-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('1정거장 뒤'), findsOneWidget);
    // 순환선은 계속 갈 수 있다.
    for (var i = 0; i < 50; i++) {
      await tester.tap(find.byKey(const Key('map-step-forward')));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('map-recenter')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('현재 위치'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'junction chips pick the branch and the line sheet switches maps',
    (tester) async {
      await mount(tester);
      await tester.tap(find.text('노선도'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // 신도림은 갈림길: 본선(문래)과 신정지선(도림천) 중 고를 수 있다.
      expect(find.byKey(const Key('map-junction')), findsOneWidget);
      expect(find.text('문래 방면 · 본선'), findsOneWidget);
      expect(find.text('도림천 방면 · 신정지선'), findsOneWidget);
      expect(find.textContaining('대림 방면'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('junction-도림천')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('보고 있는 역 · 도림천'), findsOneWidget);
      // 지선을 따라 계속 간다.
      await tester.tap(find.byKey(const Key('map-step-forward')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('보고 있는 역 · 양천구청'), findsOneWidget);
      // 지선 끝(까치산)에서는 더 갈 수 없다.
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byKey(const Key('map-step-forward')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.textContaining('보고 있는 역 · 까치산'), findsOneWidget);
      final forward = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(const Key('map-step-forward')),
          matching: find.byType(IconButton),
        ),
      );
      expect(forward.onPressed, isNull);
      // 되돌아가면 신도림에서 본선으로 이어진다.
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const Key('map-step-back')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
      }
      expect(find.byKey(const Key('map-browsing')), findsOneWidget);
      // 다른 호선 노선도 보기 → 현재 위치로 돌아오기
      await tester.tap(find.byKey(const Key('map-choose-line')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(find.text('이용 중'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('line-3호선')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('3호선 노선도'), findsOneWidget);
      expect(find.text('현재 위치로'), findsOneWidget);
      await tester.tap(find.byKey(const Key('map-recenter')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('2호선 노선도'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('light theme is the default and dark can be chosen', (
    tester,
  ) async {
    await mount(tester);
    Color background() =>
        tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;
    expect(background(), AppTokens.light.bg);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    // 설정에는 라이트 | 다크 순서로 놓인다.
    expect(
      tester.getCenter(find.byKey(const Key('theme-light'))).dx,
      lessThan(tester.getCenter(find.byKey(const Key('theme-dark'))).dx),
    );
    await tester.tap(find.byKey(const Key('theme-dark')));
    await tester.pumpAndSettle();
    expect(background(), AppTokens.dark.bg);
    expect((await SharedPreferences.getInstance()).getBool('darkMode'), isTrue);
    expect(tester.takeException(), isNull);
  });

  test('every line color yields readable accent tokens', () {
    for (final line in SeoulSubway.all) {
      for (final dark in <bool>[true, false]) {
        final t = AppTokens.forLine(line.color, dark: dark);
        final label = '${line.name} dark=$dark';
        // 버튼 위 흰 글자
        expect(
          AppTokens.contrast(t.brand, t.onBrand),
          greaterThanOrEqualTo(3.0),
          reason: label,
        );
        // 바탕 위 강조 글자
        expect(
          AppTokens.contrast(t.brandStrong, t.surface),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
        // 옅은 강조 면 위 글자
        expect(
          AppTokens.contrast(t.inkOnTint, t.brandSoft),
          greaterThanOrEqualTo(4.5),
          reason: label,
        );
      }
    }
    // 2호선은 기존 초록 팔레트 그대로.
    expect(
      identical(
        AppTokens.forLine(SeoulSubway.line2.color, dark: true),
        AppTokens.dark,
      ),
      isTrue,
    );
    expect(
      identical(
        AppTokens.forLine(SeoulSubway.line2.color, dark: false),
        AppTokens.light,
      ),
      isTrue,
    );
  });

  testWidgets('choosing a line recolors the app accent', (tester) async {
    await mount(tester);
    Color button() => tester
        .widget<FilledButton>(find.byType(FilledButton).first)
        .style!
        .backgroundColor!
        .resolve(<WidgetState>{})!;
    expect(button(), AppTokens.light.brand);
    // 호선마다 그 호선만 서는 역으로 옮겨 보고, 마지막에 2호선으로 돌아온다.
    final names = <String>{for (final l in SeoulSubway.all) l.apiLineName};
    for (final name in <String>[...names, '2호선']) {
      final line = SeoulSubway.all.firstWhere((l) => l.apiLineName == name);
      final only = line.stations.firstWhere(
        (s) => SeoulSubway.linesAt(s, name).length == 1 && !s.contains('('),
      );
      await pickCurrent(tester, only);
      expect(
        button(),
        AppTokens.forLine(line.color, dark: false).brand,
        reason: '$name $only',
      );
    }
    expect(button(), AppTokens.light.brand);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening the map at a junction stays centered on the station', (
    tester,
  ) async {
    await mount(tester); // 2호선 신도림 (갈림길: 칩 줄이 생기며 지도 칸이 줄어든다)
    await tester.tap(find.text('노선도'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const Key('map-junction')), findsOneWidget);
    expect(find.byKey(const Key('map-browsing')), findsNothing);
    expect(find.text('현재 위치'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('320px screens keep setup, search and settings usable', (
    tester,
  ) async {
    await mount(tester, size: const Size(320, 640));
    await beginTrip(tester, '강남');
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('branch lines: junction directions and through-running routes', () {
    List<String> nexts(SubwayLine line, String station) =>
        BoardingDirection.from(
          line,
          station,
        ).map((d) => d.nextStation).toList();
    // 1호선 병점: 세류·세마 + 서동탄 지선
    expect(
      nexts(SeoulSubway.line1, '병점'),
      containsAll(<String>['세류', '세마', '서동탄']),
    );
    // 1호선 금천구청: 광명 셔틀
    expect(nexts(SeoulSubway.line1, '금천구청'), contains('광명'));
    // 5호선 강동: 길동(하남 방면) + 둔촌동(마천 방면)
    expect(nexts(SeoulSubway.line5, '강동'), containsAll(<String>['길동', '둔촌동']));
    // 6호선 응암: 새절 + 응암순환은 역촌 쪽 한 방향만 (구산 쪽 X)
    final eungam = nexts(SeoulSubway.line6, '응암');
    expect(eungam, containsAll(<String>['새절', '역촌']));
    expect(eungam, isNot(contains('구산')));
    // 경의중앙선 가좌: 홍대입구(용산 방면) + 신촌(서울역 방면), 본선 순서 바로잡음
    expect(
      nexts(SeoulSubway.gyeonguiJungang, '가좌'),
      containsAll(<String>['홍대입구', '신촌']),
    );
    final gj = SeoulSubway.gyeonguiJungang.stations;
    expect(gj.indexOf('효창공원앞'), gj.indexOf('공덕') + 1);
    expect(gj.contains('서울역'), isFalse);
    // 경춘선 상봉: 광운대 지선
    expect(nexts(SeoulSubway.gyeongchun, '상봉'), contains('광운대'));
    // 직통 지선: 신도림에서 서동탄행, 공덕에서 마천행 → 그 계통으로
    BoardingDirection dir(SubwayLine l, String at, String next) =>
        BoardingDirection.from(l, at).firstWhere((d) => d.nextStation == next);
    expect(
      TrainArrivals.lineFor(dir(SeoulSubway.line1, '신도림', '구로'), '서동탄').id,
      SeoulSubway.line1SeodongtanBranch.id,
    );
    expect(
      TrainArrivals.lineFor(dir(SeoulSubway.line5, '공덕', '애오개'), '마천').id,
      SeoulSubway.line5MacheonBranch.id,
    );
    expect(SeoulSubway.line5MacheonBranch.stations.first, '방화');
    expect(SeoulSubway.line5MacheonBranch.stations.last, '마천');
  });

  test('direction deduplication and route boundaries', () {
    final directions = BoardingDirection.from(SeoulSubway.line2, '신도림');
    expect(directions.map((d) => d.nextStation), <String>['문래', '대림', '도림천']);
    expect(directions.last.line, SeoulSubway.line2SinjeongBranch);
    expect(BoardingDirection.from(SeoulSubway.line9, '개화').length, 1);
    expect(BoardingDirection.stationsFor(SeoulSubway.line2), contains('도림천'));
  });

  test(
    'live progress handles loop boundaries and ignores stale regressions',
    () {
      final trip = TripState()
        ..prepareBoarding(
          line: SeoulSubway.line2,
          station: '충정로',
          forward: true,
        );
      trip.startTrackingTrain(
        trainNo: '2001',
        currentIndex: trip.boardingIndex,
        movingForward: true,
        preserveBoarding: true,
      );
      trip.updateTrackedPosition(SeoulSubway.line2.indexOf('시청'));
      expect(trip.progress, 1);
      trip.updateTrackedPosition(SeoulSubway.line2.indexOf('충정로'));
      expect(trip.progress, 1);
      trip.updateTrackedPosition(SeoulSubway.line2.indexOf('아현'));
      expect(trip.progress, 1);
      trip.dispose();
    },
  );

  test('every line gets a sign-style diagram with all of its stations', () {
    for (final line in SeoulSubway.all) {
      final diagram = LineDiagram.of(line);
      for (final station in line.stations) {
        expect(
          diagram.positions[station],
          isNotNull,
          reason: '${line.name} $station',
        );
      }
      // 같은 자리에 겹친 역이 없다.
      final points = diagram.positions.values.toList();
      for (var i = 0; i < points.length; i++) {
        for (var j = i + 1; j < points.length; j++) {
          expect(
            (points[i] - points[j]).distance,
            greaterThan(20),
            reason: '${line.name} overlap',
          );
        }
      }
    }
    // 2호선은 합정이 맨 왼쪽 위인 네모 순환선이고, 성수·신정 지선이 붙는다.
    final two = LineDiagram.of(SeoulSubway.line2);
    final hapjeong = two.positions['합정']!;
    expect(two.positions['성수']!.dy, hapjeong.dy);
    expect(two.positions['성수']!.dx, greaterThan(hapjeong.dx));
    expect(two.positions['잠실']!.dy, greaterThan(hapjeong.dy));
    expect(two.positions['용답']!.dy, lessThan(hapjeong.dy));
    expect(two.positions['까치산']!.dy, greaterThan(two.positions['잠실']!.dy));
    expect(LineDiagram.of(SeoulSubway.line1).positions['신창(순천향대)'], isNotNull);
  });

  test('station search understands chosung, partial hangul and english', () {
    bool m(String name, String q) => StationSearch.matches(name, q);
    // 초성
    expect(m('신길', 'ㅅㄱ'), isTrue);
    expect(m('신도림', 'ㅅㄷㄹ'), isTrue);
    expect(m('신길', 'ㄱㄴ'), isFalse);
    // 초성 + 글자 섞어서, 조합 중인 글자
    expect(m('신길', '신ㄱ'), isTrue);
    expect(m('강남', '강ㄴ'), isTrue);
    expect(m('강남', '가'), isTrue);
    expect(m('시청', '신'), isFalse);
    // 영어: 표기법대로, 대소문자 무시, 철자가 조금 달라도
    expect(StationSearch.romanize('신길'), 'singil');
    expect(StationSearch.romanize('을지로입구'), 'euljiroipgu');
    expect(m('신길', 'singil'), isTrue);
    expect(m('신길', 'Sinjil'), isTrue);
    expect(m('강남', 'gangnam'), isTrue);
    expect(m('잠실', 'jamsil'), isTrue);
    expect(m('여의도', 'yoido'), isTrue);
    expect(m('신도림', 'sindorim'), isTrue);
    expect(m('신길', 'gangnam'), isFalse);
    // 목록 거르기: 조합 중이라 결과가 없으면 앞 글자 기준
    final names = <String>['강남', '강변', '교대'];
    expect(StationSearch.filter(names, 'ㄱㄴ', (s) => s), <String>['강남']);
    expect(StationSearch.filter(names, '강ㅂ', (s) => s), <String>['강변']);
    expect(StationSearch.filter(names, '강뵤', (s) => s), <String>['강남', '강변']);
  });

  testWidgets('search fields accept chosung and english', (tester) async {
    await mount(tester);
    await tester.tap(find.byKey(const Key('choose-current-station')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), 'ㅅㄱ');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('station-강변')), findsNothing);
    expect(find.byKey(const ValueKey('station-사당')), findsNothing);
    await tester.enterText(find.byKey(const Key('station-search')), 'gangnam');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('station-강남-2호선')), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    // 도착역은 모든 호선에서 찾는다.
    await tester.tap(find.byKey(const Key('choose-destination')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('station-search')), 'ㅅㄱ');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('station-가산디지털단지')), findsNothing);
    // 이름이 딱 맞는 역이 맨 위에 온다 (부천시청보다 시청 먼저).
    await tester.enterText(find.byKey(const Key('station-search')), '시청');
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('station-시청'))).dy,
      lessThan(
        tester.getTopLeft(find.byKey(const ValueKey('station-부천시청'))).dy,
      ),
    );
    await tester.enterText(find.byKey(const Key('station-search')), 'sicheong');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('station-시청')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every station has coordinates and nearby search ranks by distance', () {
    for (final line in SeoulSubway.all) {
      for (final name in line.stations) {
        expect(
          stationCoords['${line.id}|$name'],
          isNotNull,
          reason: '${line.name} $name',
        );
      }
    }
    // 강남역 바로 앞: 2호선 강남, 신분당선 강남이 맨 위
    final gangnam = NearbyStations.around(37.4980, 127.0277);
    expect(gangnam.first.name, '강남');
    expect(gangnam.first.meters, lessThan(100));
    expect(
      gangnam.where((s) => s.name == '강남').map((s) => s.line.apiLineName),
      containsAll(<String>['2호선', '신분당선']),
    );
    // 같은 역이 지선 때문에 두 번 나오지 않는다 (1호선 본선/경부선의 신도림)
    final sindorim = NearbyStations.around(37.5089, 126.8912);
    expect(
      sindorim.where((s) => s.name == '신도림' && s.line.apiLineName == '1호선'),
      hasLength(1),
    );
    // 5호선 양평과 경의중앙선 양평은 다른 곳
    final a = stationCoords['5|양평']!;
    final b = stationCoords['gyeongui-jungang|양평']!;
    expect(
      NearbyStations.distanceMeters(a.$1, a.$2, b.$1, b.$2),
      greaterThan(30000),
    );
    // 서울에서 멀리 떨어진 곳: 가까운 역 몇 개는 보여준다
    expect(NearbyStations.around(35.1796, 129.0756), isNotEmpty);
  });

  testWidgets('location button lists nearby stations and applies the pick', (
    tester,
  ) async {
    DeviceLocation.locate = () async =>
        const LocateResult.found(37.5133, 127.1001); // 잠실
    addTearDown(
      () =>
          DeviceLocation.locate = () async =>
              const LocateResult.failed(LocateFailure.unavailable),
    );
    await mount(tester);
    await tester.tap(find.byKey(const Key('locate-station')));
    await tester.pumpAndSettle();
    expect(find.text('가까운 역'), findsOneWidget);
    final row = find.byKey(const ValueKey('nearby-8호선-잠실'));
    expect(row, findsOneWidget);
    expect(find.byKey(const ValueKey('nearby-2호선-잠실')), findsOneWidget);
    await tester.tap(row);
    await tester.pumpAndSettle();
    // 고른 호선의 그 역으로 바로 바뀐다
    expect(
      find.descendant(
        of: find.byKey(const Key('choose-current-station')),
        matching: find.text('잠실'),
      ),
      findsOneWidget,
    );
    expect(boardingDots(tester), <String>['8']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('location permission denied shows a retry message', (
    tester,
  ) async {
    DeviceLocation.locate = () async =>
        const LocateResult.failed(LocateFailure.deniedForever);
    addTearDown(
      () =>
          DeviceLocation.locate = () async =>
              const LocateResult.failed(LocateFailure.unavailable),
    );
    await mount(tester);
    await tester.tap(find.byKey(const Key('locate-station')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('nearby-failure')), findsOneWidget);
    expect(find.text('설정 열기'), findsOneWidget);
    expect(find.text('다시 찾기'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test(
    'notification preferences persist after a new controller loads',
    () async {
      final first = AppPreferences();
      await first.load();
      await first.setValue('alerts', false);
      await first.setValue('sound', false);
      final second = AppPreferences();
      await second.load();
      expect(second.alerts, isFalse);
      expect(second.sound, isFalse);
      expect(second.vibration, isTrue);
      await first.setAlertStops(9);
      await first.toggleFavorite('2호선', '강남');
      final third = AppPreferences();
      await third.load();
      expect(third.alertStops, AppPreferences.maxAlertStops);
      expect(third.isFavorite('2호선', '강남'), isTrue);
      third.dispose();
      first.dispose();
      second.dispose();
    },
  );
}
