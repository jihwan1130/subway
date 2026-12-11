import 'package:flutter_test/flutter_test.dart';
import 'package:subway/data/route_planner.dart';
import 'package:subway/data/seoul_subway.dart';

void main() {
  List<String> route(String line, String from, String to) => RoutePlanner.find(
    apiLineName: line,
    station: from,
    destination: to,
  ).map((l) => '${l.line.apiLineName} ${l.label}').toList();

  test('direct rides stay on the chosen line and take the short way', () {
    expect(route('1호선', '신도림', '명학'), <String>['1호선 신도림 → 명학']);
    final gangnam = RoutePlanner.find(
      apiLineName: '2호선',
      station: '신도림',
      destination: '강남',
    ).single;
    expect(gangnam.nextStation, '대림');
    expect(gangnam.reversed!.nextStation, '문래');
    expect(gangnam.stops, lessThan(gangnam.reversed!.stops));
    // 다른 호선이 있어도 지금 호선으로 한 번에 가면 갈아타지 않는다
    expect(route('1호선', '신도림', '시청'), <String>['1호선 신도림 → 시청']);
    expect(route('1호선', '신도림', '신도림'), isEmpty);
  });

  test('stops between the ends follow the riding direction', () {
    List<String> between(String line, String from, String to) =>
        RoutePlanner.find(
          apiLineName: line,
          station: from,
          destination: to,
        ).first.between;
    expect(between('1호선', '신도림', '대방'), <String>['영등포', '신길']);
    expect(between('1호선', '대방', '신도림'), <String>['신길', '영등포']);
    // 순환선의 이음매(시청 → 충정로)를 넘어가도 이어진다
    expect(between('2호선', '충정로', '을지로입구'), <String>['시청']);
    expect(between('1호선', '신도림', '영등포'), isEmpty);
    for (final to in RoutePlanner.destinations) {
      for (final leg in RoutePlanner.best(station: '신도림', destination: to)) {
        expect(leg.between.length, leg.stops - 1, reason: to);
      }
    }
  });

  test('other lines are reached by transferring', () {
    expect(route('1호선', '신도림', '마포'), <String>['1호선 신도림 → 신길', '5호선 신길 → 마포']);
    // 몇 분 빠르다고 여러 번 갈아타지 않는다
    expect(route('5호선', '마포', '강남'), <String>[
      '5호선 마포 → 영등포구청',
      '2호선 영등포구청 → 강남',
    ]);
    // 같은 호선의 지선끼리도 갈아탄다
    expect(route('1호선', '인천', '명학'), <String>['1호선 인천 → 구로', '1호선 구로 → 명학']);
    // 호선마다 이름이 다른 환승역 (총신대입구 = 이수)
    expect(route('4호선', '동작', '남성'), <String>[
      '4호선 동작 → 총신대입구(이수)',
      '7호선 이수 → 남성',
    ]);
  });

  test('stations that only share a name are separate destinations', () {
    final all = RoutePlanner.destinations;
    expect(all, containsAll(<String>['신촌', '신촌(경의중앙선)', '양평']));
    expect(all.toSet().length, all.length);
    expect(all, List<String>.of(all)..sort());
    expect(all.where((s) => s.contains('이수')), <String>['총신대입구(이수)']);
    expect(route('2호선', '홍대입구', '신촌'), <String>['2호선 홍대입구 → 신촌']);
    expect(route('2호선', '홍대입구', '신촌(경의중앙선)').last, startsWith('경의중앙선'));
    expect(RoutePlanner.labelOf('이수', '7호선'), '총신대입구(이수)');
    expect(RoutePlanner.labelOf('신촌', '경의중앙선'), '신촌(경의중앙선)');
  });

  test('the best line is chosen among those at the station', () {
    String first(String from, String to) => RoutePlanner.best(
      station: from,
      destination: to,
    ).first.line.apiLineName;
    expect(first('신도림', '시청'), '1호선');
    expect(first('신도림', '강남'), '2호선');
    // 이름이 호선마다 다른 역에서도 그 호선의 이름으로 출발한다
    expect(
      RoutePlanner.best(station: '총신대입구(이수)', destination: '남성').single.label,
      '이수 → 남성',
    );
    expect(RoutePlanner.best(station: '마포', destination: '마포'), isEmpty);
  });

  test('a new destination keeps the train that is already running', () {
    // 1호선 신도림 → 서울역 방면, 신길(2정거장)까지 온 열차
    const riding = RideLeg(
      line: SeoulSubway.line1,
      from: '신도림',
      to: '서울역',
      forward: false,
    );
    List<String> to(String destination, {int lastStep = 30}) =>
        RoutePlanner.onboard(
          riding: riding,
          passed: 2,
          lastStep: lastStep,
          destination: destination,
        ).map((l) => '${l.line.apiLineName} ${l.label}').toList();
    // 이 열차가 서는 역이면 도착역만 바뀐다
    expect(to('종각'), <String>['1호선 신도림 → 종각']);
    // 다른 호선이면 앞으로 설 역에서 갈아탄다 (지나온 역에서는 내릴 수 없다)
    expect(to('상계').first, startsWith('1호선 신도림 → '));
    expect(to('상계').last, endsWith('→ 상계'));
    for (final name in RoutePlanner.destinations) {
      if (name == '신길') continue;
      final legs = RoutePlanner.onboard(
        riding: riding,
        passed: 2,
        lastStep: 30,
        destination: name,
      );
      expect(legs, isNotEmpty, reason: name);
      expect(legs.first.stops, greaterThan(2), reason: name);
      expect(legs.first.forward, isFalse, reason: name);
    }
    // 지나온 역은 다음 역에서 내려 반대로 탄다
    expect(to('영등포'), <String>['1호선 신도림 → 대방', '1호선 대방 → 영등포']);
    // 열차의 종착역을 넘어서는 타고 갈 수 없다 (서울역 종착 = 7정거장)
    expect(to('종각', lastStep: 7).length, 2);
  });

  test('every station is reachable with connected legs', () {
    for (final start in <(String, String)>[
      ('1호선', '신도림'),
      ('신분당선', '강남'),
      ('2호선', '용답'),
      ('6호선', '독바위'),
      ('공항철도', '운서'),
    ]) {
      for (final to in RoutePlanner.destinations) {
        if (RoutePlanner.keyOf(to) == RoutePlanner.keyOf(start.$2, start.$1)) {
          continue;
        }
        final legs = RoutePlanner.find(
          apiLineName: start.$1,
          station: start.$2,
          destination: to,
        );
        expect(legs, isNotEmpty, reason: '$start → $to');
        expect(legs.first.line.apiLineName, start.$1);
        expect(legs.first.from, start.$2);
        for (final leg in legs) {
          expect(leg.stops, greaterThan(0), reason: '$start → $to');
        }
        for (var i = 1; i < legs.length; i++) {
          String key(String s, SubwayLine l) =>
              RoutePlanner.keyOf(s, l.apiLineName);
          expect(
            key(legs[i].from, legs[i].line),
            key(legs[i - 1].to, legs[i - 1].line),
          );
        }
        expect(
          RoutePlanner.keyOf(legs.last.to, legs.last.line.apiLineName),
          RoutePlanner.keyOf(to),
        );
      }
    }
  });
}
