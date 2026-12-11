import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'exit_guide.dart';
import 'route_planner.dart';
import 'seoul_subway.dart';

/// 빠른환승: 환승역에서 갈아타는 통로와 가장 가까운 칸-문.
///
/// 국토교통부 '철도역 빠른 환승 정보' 를 앱에 넣은 것.
/// `node tool/build_fast_transfers.js` 가 assets/fast_transfers.json 을 만든다.
class FastTransfers {
  FastTransfers._();

  /// [호선, 역, 방향, 갈아탈 호선, 갈아탄 뒤 다음 역, 칸-문]
  static List<List<String>> _rows = const <List<String>>[];
  static Future<void>? _loading;

  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      parse(await rootBundle.loadString('assets/fast_transfers.json'));
    } catch (_) {
      // 파일이 없거나 깨져도 경로 안내는 그대로 쓸 수 있다.
    }
  }

  @visibleForTesting
  static void parse(String source) {
    _rows = <List<String>>[
      for (final row in jsonDecode(source) as List<dynamic>)
        (row as List<dynamic>).cast<String>(),
    ];
  }

  /// [leg] 에서 내려 [next] 로 갈아탈 때 빠른 문. 자료가 없으면 빈 목록.
  static List<CarDoor> between(RideLeg leg, RideLeg next) {
    final station = ExitGuide.plain(leg.to);
    final rows = <List<String>>[
      for (final row in _rows)
        if (row[0] == leg.line.apiLineName &&
            row[1] == station &&
            row[3] == next.line.apiLineName &&
            _heading(leg, row[2]))
          row,
    ];
    // 갈아탄 뒤의 방향까지 맞는 것을 먼저, 없으면 그 호선으로 가는 통로 모두.
    final after = ExitGuide.plain(next.nextStation);
    final exact = rows.where((row) => row[4] == after);
    return <CarDoor>{
      for (final row in exact.isEmpty ? rows : exact) ?CarDoor.parse(row[5]),
    }.toList();
  }

  /// [leg] 의 열차가 자료에 적힌 방향으로 가는지.
  static bool _heading(RideLeg leg, String towards) {
    if (towards == '*') return true;
    final opposite = towards.startsWith('!');
    final name = opposite ? towards.substring(1) : towards;
    final same = _toward(leg, name);
    return same != null && same != opposite;
  }

  /// 내릴 역 바로 앞 역·다음 역이 [name] 쪽 열차와 같은지. 모르면 null.
  static bool? _toward(RideLeg leg, String name) {
    bool? result;
    for (final line in SeoulSubway.all) {
      if (line.apiLineName != leg.line.apiLineName) continue;
      final at = line.indexOf(leg.to);
      final end = line.stations.indexWhere((s) => ExitGuide.plain(s) == name);
      if (at < 0 || end < 0) continue;
      // 그 역이 종착이면 들어오는 방향은 하나뿐이다.
      if (at == end) return true;
      final n = line.stations.length;
      var forward = end > at;
      if (line.isLoop) forward = (end - at + n) % n <= n ~/ 2;
      String? beside(SubwayLine l, int i, bool ahead) {
        final size = l.stations.length;
        final j = i + (ahead ? 1 : -1);
        if (l.isLoop) return l.stations[(j + size) % size];
        return j < 0 || j >= size ? null : l.stations[j];
      }

      final mine = leg.line.indexOf(leg.to);
      final before = beside(leg.line, mine, !leg.forward);
      final ahead = beside(leg.line, mine, leg.forward);
      final theirBefore = beside(line, at, !forward);
      final theirAhead = beside(line, at, forward);
      if (before == theirBefore || (ahead != null && ahead == theirAhead)) {
        return true;
      }
      if (before == theirAhead || (ahead != null && ahead == theirBefore)) {
        result = false;
      }
    }
    return result;
  }
}
