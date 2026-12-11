import 'package:flutter_test/flutter_test.dart';
import 'package:subway/data/boarding_direction.dart';
import 'package:subway/data/express_stops.dart';
import 'package:subway/data/route_planner.dart';
import 'package:subway/data/seoul_realtime_service.dart';
import 'package:subway/data/seoul_subway.dart';
import 'package:subway/data/station_names.dart';
import 'package:subway/data/train_arrivals.dart';

RealtimeArrival arrival(
  String no,
  String terminal,
  String toward, {
  String kind = '일반',
}) => RealtimeArrival(
  lineName: '1001',
  directionLabel: '$terminal행 - $toward방면',
  destinationName: terminal,
  message: '신도림 도착',
  secondsLeft: 0,
  trainNo: no,
  trainKind: kind,
  arrivalCode: '1',
);

RealtimePosition position(
  String no,
  String at,
  String terminal, {
  String status = '1',
  bool up = false,
}) => RealtimePosition(
  trainNo: no,
  currentStationName: at,
  terminalStationName: terminal,
  isUpDirection: up,
  statusLabel: '',
  statusCode: status,
  isDeparted: status == '2',
);

void main() {
  BoardingDirection toward(String destination) => RoutePlanner.find(
    apiLineName: '1호선',
    station: '신도림',
    destination: destination,
  ).first.direction;

  tearDown(() {
    TrainArrivals.fetch = SeoulRealtimeService.fetchArrivals;
    TrainArrivals.fetchPositions = SeoulRealtimeService.fetchPositions;
  });

  Future<List<String>> load(String destination) async => <String>[
    for (final t in await TrainArrivals.load(
      toward(destination),
      destination: destination,
    ))
      '${t.trainNo} ${t.etaLabel}',
  ];

  test('trains that already went by are not offered', () async {
    // 도착정보는 모두 '신도림 도착' 이지만 실제로는 이미 떠난 열차가 있다.
    TrainArrivals.fetch = (_) async => <RealtimeArrival>[
      arrival('1167', '동인천', '구로'),
      arrival('0203', '인천', '구로'),
      arrival('0205', '인천', '구로'),
    ];
    TrainArrivals.fetchPositions = (_) async => <RealtimePosition>[
      position('1167', '개봉', '동인천'),
      position('0203', '구로', '인천'),
      position('0205', '신도림', '인천'),
    ];
    // 구로를 이미 지났거나 구로에 있는 열차로는 구로에 갈 수 없다.
    expect(await load('구로'), <String>['0205 지금 도착']);
    // 부평은 아직 남았으니, 방금 떠난 열차는 탄 사람이 고를 수 있게 남긴다.
    expect(await load('부평'), <String>['0203 방금 출발', '0205 지금 도착']);
  });

  test(
    'when every listed train has left, approaching ones are found',
    () async {
      TrainArrivals.fetch = (_) async => <RealtimeArrival>[
        arrival('0203', '인천', '구로'),
      ];
      TrainArrivals.fetchPositions = (_) async => <RealtimePosition>[
        position('0203', '개봉', '인천'),
        position('0207', '대방', '인천'),
      ];
      expect(await load('구로'), <String>['0207 약 6분 · 3정거장 전']);
    },
  );

  test('without positions the arrivals are used as they are', () async {
    TrainArrivals.fetch = (_) async => <RealtimeArrival>[
      arrival('0203', '인천', '구로'),
    ];
    TrainArrivals.fetchPositions = (_) async => throw Exception('down');
    expect(await load('구로'), <String>['0203 지금 도착']);
  });

  test('only trains that stop at the destination are offered', () async {
    TrainArrivals.fetch = (_) async => <RealtimeArrival>[
      arrival('0203', '인천', '구로'),
      arrival('1951', '신창', '구로', kind: '급행'),
      arrival('0697', '서동탄', '구로'),
    ];
    TrainArrivals.fetchPositions = (_) async => const <RealtimePosition>[];
    expect(await load('명학'), <String>['0697 지금 도착']);
    expect(await load('안양'), <String>['1951 지금 도착', '0697 지금 도착']);
    expect(await load('인천'), <String>['0203 지금 도착']);
  });

  test('express stop lists use real station names', () {
    for (final MapEntry(:key, :value) in ExpressStops.all.entries) {
      final lines = SeoulSubway.all.where((l) => l.apiLineName == key);
      for (final name in value) {
        // 갓 열려 앱에 없는 역은 걸러도 해가 없다.
        if (name == '학익') continue;
        expect(
          lines.any((l) => StationNames.indexOn(l, name) >= 0),
          isTrue,
          reason: '$key $name',
        );
      }
    }
    const line1 = SeoulSubway.line1;
    expect(ExpressStops.stopsAt(line1, '온수', '동인천'), isFalse);
    expect(ExpressStops.stopsAt(line1, '온수', '인천'), isTrue);
    expect(ExpressStops.stopsAt(line1, '개봉', '동인천'), isTrue);
  });

  test('branch trains are not mistaken for loop trains', () {
    final direction = RoutePlanner.find(
      apiLineName: '2호선',
      station: '문래',
      destination: '당산',
    ).first.direction;
    final trains = TrainArrivals.fromPositions(
      <RealtimePosition>[
        position('5001', '신도림', '까치산', up: direction.forward),
        position('2001', '신도림', '성수종착', up: direction.forward),
      ],
      direction,
      destination: '당산',
    );
    expect(trains.map((t) => t.trainNo), <String>['2001']);
  });
}
