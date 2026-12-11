import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:subway/data/exit_guide.dart';
import 'package:subway/data/fast_transfer.dart';
import 'package:subway/data/route_planner.dart';
import 'package:subway/data/seoul_subway.dart';

void main() {
  final source = File('assets/fast_transfers.json').readAsStringSync();
  setUp(() => FastTransfers.parse(source));

  /// 첫 환승의 빠른 문
  List<String> first(String line, String from, String to) {
    final legs = RoutePlanner.find(
      apiLineName: line,
      station: from,
      destination: to,
    );
    expect(legs.length, greaterThan(1), reason: '$from → $to');
    return FastTransfers.between(legs[0], legs[1]).map((d) => '$d').toList();
  }

  test('fast transfer doors follow the travel direction', () {
    // 신도림 → 상계: 1호선 청량리 방면으로 서울역에 내려 4호선
    final legs = RoutePlanner.find(
      apiLineName: '1호선',
      station: '신도림',
      destination: '상계',
    );
    expect(legs.map((l) => l.label), <String>['신도림 → 서울역', '서울역 → 상계']);
    expect(first('1호선', '신도림', '상계'), <String>['10-4']);
    // 반대로 들어오면 반대쪽 끝
    expect(first('1호선', '종각', '숙대입구'), <String>['1-2']);
    // 신길: 인천 쪽에서 올라오면 9-1, 내려가면 2-4
    expect(first('1호선', '신도림', '마포'), <String>['9-1']);
    expect(first('1호선', '대방', '마포'), <String>['2-4']);
    // 갈아탄 뒤의 방향마다 문이 다른 역
    expect(first('3호선', '충무로', '왕십리'), isNotEmpty);
  });

  test('a station without a known direction gives nothing', () {
    const line1 = SeoulSubway.line1;
    const up = RideLeg(line: line1, from: '서울역', to: '시청', forward: false);
    const next = RideLeg(
      line: SeoulSubway.line2,
      from: '시청',
      to: '강남',
      forward: true,
    );
    expect(FastTransfers.between(up, next), isEmpty);
  });

  test('every row names stations and doors the app knows', () {
    final rows = (jsonDecode(source) as List<dynamic>).cast<List<dynamic>>();
    expect(rows.length, greaterThan(600));
    var known = 0;
    for (final row in rows) {
      expect(CarDoor.parse(row[5] as String), isNotNull, reason: '$row');
      expect(CarDoor.parse(row[5] as String)!.door, inInclusiveRange(1, 4));
      final stations = <String>{
        for (final l in SeoulSubway.all)
          if (l.apiLineName == row[0])
            for (final s in l.stations) ExitGuide.plain(s),
      };
      if (stations.contains(row[1])) known++;
    }
    expect(known / rows.length, greaterThan(0.9));
  });

  test('coverage over ordinary trips', () {
    var transfers = 0;
    var found = 0;
    for (final start in <(String, String)>[
      ('1호선', '신도림'),
      ('2호선', '강남'),
      ('4호선', '상계'),
      ('5호선', '마포'),
      ('7호선', '노원'),
      ('9호선', '가양'),
    ]) {
      for (final to in RoutePlanner.destinations) {
        final legs = RoutePlanner.find(
          apiLineName: start.$1,
          station: start.$2,
          destination: to,
        );
        for (var i = 0; i + 1 < legs.length; i++) {
          transfers++;
          final doors = FastTransfers.between(legs[i], legs[i + 1]);
          if (doors.isNotEmpty) found++;
          expect(doors.length, lessThanOrEqualTo(4), reason: legs[i].label);
        }
      }
    }
    // ignore: avoid_print
    print('환승 $found / $transfers');
    expect(found / transfers, greaterThan(0.6));
  });
}
